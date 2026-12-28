# Live Finance and Accounting Tenant-Isolation Review

**Review date:** 2026-12-28  
**Scope:** Read-only inspection of live PostgreSQL routine definitions, routine execute privileges, finance table columns and relevant trigger side effects in project `ffpxqqwtxfffmvmacweo`.  
**Status:** Findings for design and migration planning only. No routines invoked; no financial rows or transaction contents read; no production changes made.

## 1. Executive finding

The existing finance implementation has meaningful single-school controls: authenticated staff-role checks, fee/student consistency checks, row locking, queue claim locking, accounting validation, audit triggers, and protected reversal/posted records. These controls must be retained.

However, the reviewed routines and finance tables do not yet enforce school membership or same-school relationships. The current authorisation primitive is global `has_staff_role(...)`, and the inspected finance tables have no `school_id`/tenant key. A signed-in finance user can therefore be authorised in the current ABLA context, but the database cannot distinguish that user's authority at one school from authority at another.

**Release consequence:** finance must remain single-school until school ownership is propagated through source records, queue events, journals, chart of accounts, accounting periods, payer/guardian links, routines, triggers, and every caller.

## 2. Routine execute privileges and access model

The following 11 inspected RPCs are executable by `authenticated`, not executable by `anon`, and executable by `service_role`:

| Routine | Authenticated | Anon | Key current control / tenant gap |
|---|---:|---:|---|
| `create_abla_invoice` | Yes | No | Requires signed-in staff and global proprietor/admin/finance role; validates selected charges belong to one pupil/year/term and locks selected charges; no school scope. |
| `create_fee_charge_batch` | Yes | No | Requires signed-in staff and global finance-capable role; validates target pupil selection; no school scope. |
| `parent_portal_my_invoices` | Yes | No | Filters through `guardian_accounts.user_id = auth.uid()` and `student_guardians`; useful identity relationship check, but no school boundary. |
| `post_journal_entry` | Yes | No | Requires global proprietor/admin/finance role and locks journal record; no school membership check. |
| `process_accounting_fee_charges` | Yes | No | Requires signed-in global finance-capable staff; claims queue rows using `FOR UPDATE SKIP LOCKED`; no school key. |
| `process_accounting_payment_receipts` | Yes | No | Same global role pattern and queue locking; no school key. |
| `process_accounting_payment_allocations` | Yes | No | Same global role pattern and queue locking; no school key. |
| `process_accounting_school_expenses` | Yes | No | Same global role pattern and queue locking; no school key. |
| `process_payment_correction` | Yes | No | Signed-in global finance-capable staff; locks and validates payment/allocation corrections; no school scope. |
| `recover_stale_accounting_events` | Yes | No | Signed-in global finance-capable staff; queue recovery/locking; no school key. |
| `reverse_posted_journal` | Yes | No | Signed-in global finance-capable staff; validates and locks reversal workflow; no school scope. |

The routines inspected use `SECURITY DEFINER` with an explicitly empty `search_path`. Preserve this hardening. Do not respond to the tenant warning by blanket revoking authenticated execution: these are intentional application workflows with internal role checks. Instead, migrate each routine to an explicit school-membership/capability check and same-school row validation, then retest its grants.

The accounting event trigger function `capture_accounting_event()` is also SECURITY DEFINER with empty search path. It is a trigger routine, not evidence of an unauthenticated RPC path. It creates queue events from supported source-table inserts and must receive trusted school attribution from the validated source record.

## 3. Positive controls that must survive

- Invoice creation rejects empty or duplicate charge selections, locks selected charges, requires all charges to belong to the same pupil and academic year/term, and rejects already-invoiced charges.
- Fee batch creation validates charge category, amount, charging method, pupil selection and staff authorisation; it also has a test/demo/sample charge safeguard.
- Payment and allocation correction paths use row locking and validation routines; reversal constraints prevent reversing beyond available unallocated value.
- Accounting workers claim work with `FOR UPDATE SKIP LOCKED`, track attempts/status/locks, and create journal entries through controlled routines.
- Journal posting/reversal workflows validate accounting periods and preserve reversal history.
- Financial audit and protection triggers preserve the audit trail and prevent direct mutation/deletion of protected posted records.
- Tuition recognition snapshots and ledger entries are guarded for immutability and validated against the source snapshot.

These controls are business-critical. Tenant migration must extend their invariants, not replace them with simpler CRUD.

## 4. Confirmed tenant gaps

### 4.1 Source finance records

The inspected structures show no school key on:
- `fee_charge_batches` and `fee_charges`;
- `invoices` and `invoice_items`;
- `payments`, `payment_allocations`, `payment_reversals` and allocation reversals;
- `chart_of_accounts`, `school_expenses`;
- `accounting_years`, `accounting_periods`;
- `journal_entries`, `journal_lines`;
- `tuition_income_recognition_snapshots` and `tuition_income_recognition_ledger`.

These tables must be migrated as linked domains. A `school_id` on invoices alone is insufficient if invoice items can point to another school's fee charge, or if a payment allocation can link a payment and charge from different schools.

### 4.2 Accounting event queue

The live `accounting_event_queue` stores source schema/table/record ID, event type, full JSONB event snapshot, status, retry/lock fields, journal entry ID and timestamps. It has no school identifier.

The capture trigger currently serialises the inserted source row into `event_data`. The worker routines claim events with row locks and record `locked_by = auth.uid()`. For multi-school operation:
1. Add an immutable `school_id` to each queued event, derived from the validated source row inside the database.
2. Ensure the source row and queue row share a composite same-school reference.
3. Filter every worker claim, retry, recovery and journal-generation operation by the event's school and the caller's active school membership/capability.
4. Revalidate the source record's school when processing; do not trust school attribution copied from caller JSON.
5. Preserve idempotency keys, retry counters, `SKIP LOCKED` concurrency behaviour and source-event uniqueness.
6. Ensure the generated journal entry, accounting year/period and all journal lines use the same school.

### 4.3 Chart of accounts and accounting periods

The current chart-of-accounts structure has global account codes and system-account flags. Expense validation looks up active posting accounts globally by account ID and code. Accounting-year creation checks for an existing current year/period globally. In a multi-school platform:
- account codes and account hierarchies must be school-scoped or explicitly versioned platform templates copied into a school's ledger;
- expense and deposit accounts must belong to the same school as the expense/payment;
- accounting-year and current-period uniqueness must be per school;
- journal header, accounting year, period, lines and account references must be constrained to one school.

### 4.4 Guardian invoices and payment attribution

The parent invoice RPC does correctly identify the signed-in guardian through `guardian_accounts.user_id` and the pupil relationship through `student_guardians`. But neither relationship is school-scoped today. The tenant version must require the active guardian profile and pupil to belong to the same school, and the invoice/payment/charge must belong to that school. A shared parent Auth identity across schools must not silently aggregate invoices from every school.

## 5. Required routine migration order

1. **School anchors first:** organisation, school, school memberships, staff capabilities and guardian school profiles.
2. **Academic/pupil anchors:** students, academic terms, calendar and school-scoped fee charge batch targets.
3. **Fee source records:** fee batches, charges, adjustments; composite same-school pupil and term relationships.
4. **Invoice records:** invoice headers/items and same-school charge constraints.
5. **Payments:** payer/guardian, receipt, deposit account, allocations and reversals; ensure all referenced charges and pupils match the payment school.
6. **Ledger foundations:** chart of accounts, accounting years/periods, journal entries/lines, bank reconciliation and expenses.
7. **Event queue:** immutable school attribution and source-row revalidation; then migrate all accounting event processors and stale-event recovery.
8. **Tuition recognition:** school-scoped calendar confirmations, charges, terms, snapshots, ledger and journal linkage.
9. **Routines and triggers:** update one by one, retaining empty search paths, role/capability checks, locking, idempotency, audit and immutability.
10. **Callers:** migrate finance pages, parent portal, Edge Functions, scheduled jobs and any queue worker entry points.

## 6. Mandatory two-school finance tests

Use synthetic data only. Test at least:
- School A finance user cannot create an invoice from School B pupil/charges, even when valid UUIDs are supplied.
- A fee batch cannot target a pupil from another school or a class label that happens to match.
- An invoice item cannot link an invoice from School A to a charge from School B.
- A guardian linked to children in two schools sees only invoices for the active school; explicit school switching revalidates access.
- A payment from School A cannot be allocated to a School B charge, and a School B guardian cannot be used as payer without a same-school relationship.
- Reversal and correction RPCs cannot reverse or correct another school's payment/allocation.
- Expense and deposit accounts must belong to the expense's school.
- Accounting year/period, journal header, lines and chart-of-account references cannot cross schools.
- A School A worker cannot claim, retry, recover or process School B queue events.
- A forged `event_data.school_id` cannot override the source record's authoritative school.
- Parallel queue workers preserve `SKIP LOCKED`, exactly-once journal generation and idempotency across schools.
- Tuition recognition cannot join a School A charge to a School B term, calendar day, confirmation or journal.
- Audit history remains complete and attributed to the correct school after role changes, staff suspension and reversals.
- Existing ABLA balances, invoice totals, receipt totals, allocations, reversals, journal debits/credits and tuition recognition totals reconcile exactly after a synthetic rehearsal.

## 7. Explicit limitations

This is a focused review of the named routines, grants and table structures, not a complete line-by-line audit of every finance routine, view, trigger, worker, frontend caller or scheduled task. In particular, the full finance domain includes additional adjustment, bank reconciliation, journal validation, account mapping and tuition recognition routines that still require caller-by-caller and dependency-by-dependency review.

No function was invoked. No payment, invoice, pupil, guardian or journal row contents were read. No production schema or data was changed.

**Current release decision:** retain single-school operation. Do not enable a second school until the finance migration and negative two-school suite pass in a disposable environment.
