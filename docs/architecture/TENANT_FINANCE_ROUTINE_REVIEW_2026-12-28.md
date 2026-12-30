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


## 8. Follow-on review: adjustments, reconciliation, periods, journals and tuition recognition

**Follow-on review date:** 2026-12-28. This extends the focused first pass; it does not claim a complete finance-domain audit.

### 8.1 Fee-charge adjustments

- `record_fee_charge_adjustment(p_charge_id, p_amount, p_reason)` is SECURITY DEFINER with empty `search_path`; authenticated execution is allowed, anon execution is denied.
- It requires an authenticated caller and global proprietor/administrator role, rejects zero adjustments and short reasons, and locks the target fee charge before inserting the adjustment with `authorised_by = auth.uid()`.
- The adjustment table has a foreign key to `fee_charges`, non-zero amount and minimum reason length checks.
- Tenant gap: the RPC authorises globally and does not validate an active school membership or a same-school charge. The adjustment has no school key of its own; its school must be derived from and constrained to the charge. Preserve the row lock and immutable/audited adjustment history.

### 8.2 Bank statement import and reconciliation

The live bank structures inspected are `bank_statement_imports`, `bank_statement_transactions` and `bank_reconciliation_matches`, with related reconciliation summary/activity/unmatched-cashbook views. The table structures have no `school_id` or tenant key.

Positive controls observed in constraints:
- a statement import references a chart-of-accounts account and has unique `(account_id, statement_reference)`;
- statement transaction lines are unique per import and enforce positive line numbers, non-empty descriptions and exactly one positive debit/credit side;
- a reconciliation match references one statement transaction and one journal line, with unique constraints on each side to prevent duplicate matching;
- currency is currently constrained to GHS.

Tenant gaps and required migration:
- the statement import account must be owned by the same school as the import; the transaction must belong to that school's import; the match must connect a statement transaction and journal line from the same school and the same account.
- The current foreign keys use single IDs, not composite school-aware keys. Add composite same-school references before activating more than one school.
- Account-scoped statement-reference uniqueness must remain, but account ownership and school-scoped account codes must be explicit.
- Preserve one-to-one match uniqueness and reconciliation balance checks. Include imported statement source-file hashes, unmatched cashbook lines, match history and reconciliation status in the synthetic two-school tests.

The routine catalogue contains `validate_bank_reconciliation_match()` as a SECURITY DEFINER trigger function with an empty search path; it is not an authenticated RPC (anon and authenticated execute privileges are false). The function body must be included in the final trigger-by-trigger migration review. This follow-on did not invoke reconciliation routines or inspect imported statement contents.

### 8.3 Accounting years and periods

- `create_accounting_year_with_monthly_periods(...)` is SECURITY DEFINER with empty `search_path`, authenticated-only (not anon), and requires an authenticated global proprietor/administrator role.
- It validates dates and year labels, checks for an existing current year/period, creates the year and monthly periods, and marks the covering year/period current based on the database date.
- The checks for existing current years/periods are global, not school-scoped. Current uniqueness and overlap controls must become per-school.
- Live constraints include unique year code and period code, non-overlapping date ranges, valid date spans, valid status and current-only-when-open checks. Periods reference years and academic terms by single IDs. These must be extended to same-school composite relationships while preserving date and overlap invariants.
- The year/period records contain creator/closer/locker Auth user IDs but no school ownership. Closing/locking authority and current-period selection therefore need membership-aware, school-specific capability checks.

### 8.4 Journal posting, validation and reversal

- `post_journal_entry(uuid)` is SECURITY DEFINER with empty `search_path`, authenticated-executable and anon-denied. It requires a global proprietor/administrator/finance role, locks the journal header and permits posting only from draft state; the existing validation trigger is relied on for journal correctness.
- `reverse_posted_journal(...)` is SECURITY DEFINER with empty `search_path`, authenticated-executable and anon-denied. The reversal path validates the original journal and target period and must retain the original posted journal rather than mutate history.
- Trigger routines `validate_journal_entry()`, `validate_journal_line()` and `validate_journal_reversal_target()` are SECURITY DEFINER with empty `search_path`, and are not exposed as authenticated RPCs.
- Journal headers currently reference accounting year, period and reversal target by single IDs. Journal lines reference a header and chart account by single IDs. Existing constraints enforce unique journal numbers, unique line numbers per journal, valid draft/posted metadata, complete source metadata and valid reversal metadata.
- Tenant gap: no header, line, period, year or account has a school key. A journal from one school could not be proven by these single-ID constraints to use a same-school period/year/accounts or reversal target. Add composite same-school constraints and enforce the same school inside every posting/reversal/validation routine. Journal number uniqueness must become school-scoped.
- Preserve draft-only posting, row locks, balanced-entry validation, immutable posted records, reversal lineage and audit events.

### 8.5 Tuition-recognition pipeline

- `create_tuition_recognition_snapshots()` is a SECURITY DEFINER trigger routine with empty `search_path`; it runs on approved teaching-confirmation transitions and requires the reviewer to match `auth.uid()` with a global proprietor/administrator role. It joins calendar days, terms, tuition charges, outstanding details and fee adjustments.
- `process_tuition_income_recognition_snapshot(uuid)` and `process_tuition_income_recognition_batch(integer)` are SECURITY DEFINER with empty `search_path`; authenticated execution is allowed, anon is denied. Both require an authenticated global proprietor/administrator/finance role. The single-snapshot routine locks the snapshot, returns safely for an already processed snapshot, detects an incomplete journal-without-ledger condition, and selects exactly one open accounting period/year covering the recognition date. The batch has a bounded limit and processes snapshots in a loop.
- `validate_tuition_income_recognition_ledger()` is a SECURITY DEFINER trigger routine with empty `search_path`; it rejects update/delete, checks staff role and creator identity, and verifies the ledger amount against its source snapshot.
- Positive constraints include unique charge/day and charge/confirmation snapshot keys, unique charge/day ledger key, unique journal linkage, positive amounts, and foreign keys to charges, terms, calendar days, confirmations, adjustments and journal entries.
- Tenant gap: all those links are currently single-ID references and the reviewed records have no school key. The snapshot creator/reviewer role is global. The source charge, adjustment, term, calendar day, confirmation, accounting period/year, generated journal and ledger must all resolve to one school. Current uniqueness keys must be extended with school identity where business keys are school-local.
- Preserve snapshot immutability, source-basis traceability, duplicate prevention, row locks, exactly-once/idempotent processing, incomplete-operation detection and the existing pending-open-period outcome.

### 8.6 Scope and confidence

This follow-on is based on live routine definitions, execute-privilege metadata, table columns and constraints. It did not invoke any routine, read finance transaction rows, inspect bank statement file contents, or change production. It is not a complete line-by-line review of every reconciliation view, trigger body, accounting worker, application caller or scheduled task. The earlier explicit limitation remains: caller-by-caller and dependency-by-dependency review is still required.

**Updated release decision:** continue single-school operation. The accounting and reconciliation domain is not tenant-ready; do not onboard a second school until same-school constraints, membership-aware routines and the disposable two-school finance suite pass.


## 9. Finance reporting-view and caller-discovery follow-on

### 9.1 Reporting views inspected

Read-only catalogue inspection covered:
- `bank_reconciliation_statement_activity`
- `bank_reconciliation_statement_summary`
- `bank_reconciliation_unmatched_cashbook`
- `fee_charge_outstanding_details`
- `school_fee_financial_summary`
- `school_termly_fee_reports`
- `tuition_income_recognition_schedule`

All seven inspected views currently declare `security_invoker=true`; authenticated SELECT is granted and anon SELECT is not. This is a useful privilege boundary to preserve. It is not tenant isolation: the view definitions aggregate or join the current single-school finance tables without a school predicate or school ownership key.

Specific cross-school risks:
- `school_fee_financial_summary` totals charges, payments, allocations and outstanding balances across all currently eligible records; it would become a cross-tenant aggregate if shared tables were populated for multiple schools.
- `school_termly_fee_reports` groups only by academic year, term and charge category, so identically labelled terms across schools would be combined.
- `fee_charge_outstanding_details` joins fee charges to pupils and sums adjustments, allocations and reversals by charge ID; the underlying links need same-school constraints.
- `tuition_income_recognition_schedule` maps charges to academic terms by year/term text, then joins approved instructional days by term ID. Identical term labels are not an ownership proof; the charge, pupil, term, calendar, approved day, confirmation and adjustment must share a school.
- Reconciliation activity/summary/unmatched-cashbook views join imports, transactions, matches, chart accounts and journal lines by single IDs/account codes. Once account codes and bank accounts are school-local, all joins and report filters must preserve school identity.
- The views should continue to execute with invoker privileges after migration; do not solve tenant isolation by switching them to definer views or granting broad access.

### 9.2 Application caller search

A scoped GitHub code-search attempt was made against the repository default branch for `bank_reconciliation_matches`, `process_tuition_income_recognition_batch`, `record_fee_charge_adjustment`, `post_journal_entry` and `bank_statement_imports`. The connector returned no matching files for those exact identifiers. This is an index/search limitation, not evidence that callers do not exist. The caller review remains open and must be completed from the repository tree and relevant finance page sources before any migration cutover.

### 9.3 Updated scope and release decision

The seven views are now covered at definition/privilege level, but this is not a full audit of every finance view or every view dependency. Trigger bodies and application callers remain outstanding. No view was invoked with finance records, no business data was read, and no schema or grants were changed.

**Release decision remains unchanged:** the finance domain is single-school only. Retain `security_invoker=true`, add school-aware constraints and predicates in the migration design, and require two-school reporting tests that prove no totals, statement rows, unmatched cashbook lines, tuition schedules or outstanding balances leak across schools.


## 10. Finance trigger-body review: reconciliation, allocation, immutability and audit

### 10.1 Bank reconciliation match validation

The live `validate_bank_reconciliation_match()` trigger body confirms strong existing controls:
- authenticated user and global proprietor/administrator/finance role required;
- `matched_by` must equal `auth.uid()`;
- statement transaction and journal line are locked;
- journal must be posted;
- statement account must equal journal-line account;
- only approved bank/Mobile Money account codes are accepted;
- statement debit/credit must match the opposite cashbook debit/credit.

Tenant gap: these checks compare account IDs but do not establish that the statement import, account, journal header, journal line and matching staff membership belong to one school. Preserve all existing checks and add same-school validation at every linked hop. The global account-code allowlist must be validated against a school-owned account classification, not trusted as ownership.

### 10.2 Payment allocation and reversal validation

- `validate_payment_allocation()` locks both payment and fee charge, preserves guardian-to-pupil link validation, and checks allocation capacity against payment/charge totals and reversals.
- `validate_allocation_reversal()` locks the original allocation and prevents cumulative reversals exceeding the original allocation.
- `validate_payment_reversal()` locks the payment and checks existing reversals, allocations and allocation reversals before permitting a payment reversal.
- These are valuable concurrency and accounting-integrity controls. The reviewed allocation validator verifies that the payment guardian is linked to the pupil, but it does not establish that the guardian, pupil, charge and payment all belong to the same school. Add school-scoped relationship constraints and same-school checks while preserving both row locks and amount arithmetic.
- Allocation/reversal triggers are a high-priority test target for simultaneous cross-school attempts and race conditions; a simple UI test is insufficient.

### 10.3 Immutable financial records

- `prevent_financial_record_changes()` rejects update/delete for protected financial records.
- `prevent_fee_charge_deletion()` rejects fee-charge deletion and directs authorised corrections through the adjustment process.
- `prevent_accounting_source_exclusion_changes()` rejects edits/deletes to accounting-source exclusion records.
- `prevent_tuition_recognition_snapshot_changes()` rejects all snapshot updates/deletes.
- `prevent_journal_entry_deletion()` protects journal-entry deletion.
- These trigger functions are intentionally restrictive and do not independently authorise an authenticated user. Preserve them through migration; corrections should continue through audited, purpose-built workflows.

### 10.4 Financial audit and event queue

- `record_financial_audit()` is SECURITY DEFINER with empty `search_path`; it records actor ID, action, table name, record UUID and old/new row JSON in `audit_logs`.
- `capture_accounting_event()` is SECURITY DEFINER with empty `search_path`; it maps source tables to event types, skips configured excluded sources, stores a JSON snapshot in `accounting_event_queue`, and uses a unique source/event conflict key to avoid duplicate queue events.
- Positive controls: audit snapshots, immutable source records, exclusion safeguards and queue idempotency.
- Tenant gap: the audit log row is generic and has no explicit school key in the reviewed model; the queue has no school key. The source JSON snapshot may contain a future `school_id`, but downstream consumers must not rely on untrusted payload data as the sole authority. Populate school ownership from the trusted source row, persist it as a constrained queue column, and scope workers and journal creation by that school. Audit records should carry a validated school/organisation context while retaining platform-level events separately.
- Do not weaken queue uniqueness, audit capture or source immutability to achieve tenant scoping.

### 10.5 Remaining trigger audit boundaries

The review identified 44 finance-related trigger attachments across accounting periods/years, source exclusions, bank reconciliation, fee charges/adjustments, journal entries/lines, payment allocations/reversals/payments and tuition recognition. Shared functions are reused across multiple tables. This pass inspected key validation/protection/audit/event functions, but did not exhaustively inspect every function body in the 44 attachments, all expense triggers, every constraint/index, or every application caller. Treat this as a focused risk review, not final sign-off.

**Release decision:** keep current single-school operation. Any future migration must preserve these positive controls and add school-aware invariants in the database, then pass cross-school concurrency, allocation, reversal, reconciliation, audit and queue tests.


## 11. Finance application caller and setup-path review

The repository tree was enumerated from the default branch, and the following current application files were fetched and inspected. This replaces the earlier inconclusive exact-identifier code-search attempt; the repository file contents provide direct caller evidence.

### 11.1 Finance Control Centre

`ABLA_360_Finance_Control_Centre.html`:
- authenticates a session, then reads `staff_profiles` by `user_id` and checks active status plus a global proprietor/administrator/finance role in browser code;
- reads finance views including general-ledger activity, trial balance, income statement, cashbook, bank reconciliation summary/unmatched cashbook, balance sheet account summary and `school_fee_health_summary`;
- calls `get_balance_sheet_as_at(p_as_of_date)`;
- reads `school_sales_daily_summary` for the monthly shop snapshot.

The role check is useful interface gating but is not the security boundary. Each view and RPC must enforce active school membership and school scope in the database. The Finance Control Centre currently has no school selector or server-validated active-school context. A tenant-aware dashboard must scope every report and summary consistently; otherwise totals can combine identically named or unrelated schools.

### 11.2 Finance Recording

`ABLA_360_Finance_Recording.html`:
- checks the signed-in user's global staff profile and allowed role in browser code;
- directly reads `chart_of_accounts`, `payments`, `school_expenses` and `cashbook_running_balances`;
- directly inserts `school_expenses`, including client-supplied `recorded_by`, expense account and paid-from account IDs;
- relies on the database accounting-event trigger after expense insertion.

The client-provided `recorded_by` value must never be treated as trusted actor identity. The database must bind the actor to `auth.uid()`, validate expense and both account references against the same active school, and derive queue school ownership from the persisted source row. The direct insert path means table RLS, grants, trigger validation and constraints all need migration coverage; a UI role check alone is insufficient.

### 11.3 Family Statements and Invoices

`ABLA_360_Family_Statements_Integrated.html` and `ABLA_360_Invoices_Integrated_Fixed.html`:
- read pupil/guardian relationships and financial records, including fee charges, payments, payment allocations, invoice items and financial summary views;
- call `record_fee_charge_adjustment`, `process_payment_correction` and `create_abla_invoice`;
- browser role checks gate staff-only controls but do not establish school ownership.

These callers make the earlier finance RPC/view findings release-critical. The database must scope the pupil, guardian relationship, charge, payment, allocation, invoice and correction to one school. Parent-facing invoice/receipt/balance RPCs must derive the school relationship from the authenticated guardian account, not from a client-supplied pupil or school identifier.

### 11.4 Financial Year Setup legacy path

`ABLA_360_Financial_Year_Setup.html` calls `setup_fy2026_accounting_structure()`. The live routine is SECURITY DEFINER with an empty search path; authenticated EXECUTE is allowed and anon EXECUTE is denied. Its body requires an authenticated global proprietor/administrator, only permits initialisation during calendar year 2026, and checks for conflicting accounting years/current periods globally before creating FY2026 and its periods.

This is a fixed-year legacy setup path, not a reusable tenant-aware accounting-year workflow. Do not invoke it as part of this review. Before multi-school rollout, retire or tightly gate the legacy caller and use a school-scoped year/period setup routine with idempotency, same-school overlap checks and an explicit active-school membership check. The newer parameterised `create_accounting_year_with_monthly_periods` also needs school-scoped uniqueness and membership validation.

### 11.5 Accounting event worker/scheduler status

The repository's default-branch workflow inventory contains backup, recovery, declarative rehearsal, security smoke tests and isolated accounting-year/finance rehearsals, but no clearly identified production accounting-event worker workflow. The existing worker review records no `pg_cron`/scheduler or `pgmq` queue in the inspected database snapshot. Therefore the exact production invocation path for accounting event processors remains unverified. Before tenant launch, identify whether the processors are invoked by an external scheduled service, a manual operator action or another mechanism; document its credentials, cadence, retry/alerting behaviour and school-scoped claim strategy. Do not create or enable a scheduler as part of this audit.

### 11.6 Caller inventory limitations

The review inspected the identified active finance pages and related parent/invoice pages from the default branch. It did not exhaustively trace every archived/duplicate receipt HTML page, every module menu link, every browser-side Data API query in the full application, or every external automation. The duplicate invoice/receipt artefacts should be classified as active, legacy or unused before a code cutover. Treat the above as confirmed caller paths, not a claim that all callers have been enumerated.

**Required next implementation gate:** create a caller-to-table/RPC/view dependency matrix for the finance pages and parent portal, then map each entry to school membership checks, RLS, composite foreign keys, trigger validation and isolated two-school tests. No finance migration should be drafted until the source-migration reconciliation blocker is resolved.
