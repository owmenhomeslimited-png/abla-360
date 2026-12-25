# Multi-school tenant finance function review

**Review date:** 2026-12-25  
**Environment:** Live ABLA Supabase project; read-only inspection  
**Branch:** `feature/multi-school-foundation-assessment`  
**Scope:** First-pass review of selected fee, invoice, payment-correction, journal and accounting-worker SECURITY DEFINER routines and relevant table structures. This is not a complete review of every finance routine or trigger.

## Executive finding

The current finance implementation is a single-school model. The reviewed privileged routines use global `public.has_staff_role(...)` authorisation and operate on global pupil, fee, calendar and accounting records. None of the inspected finance tables has `school_id` or `tenant_id`. This is a **multi-school isolation blocker**, not evidence of a cross-school incident in the current single-school ABLA installation.

## Routines inspected

The first-pass review covered these routine paths:

- `create_fee_charge_batch(...)`
- `create_abla_invoice(...)`
- `process_payment_correction(...)`
- `record_fee_charge_adjustment(...)`
- `post_journal_entry(p_journal_entry_id)`
- `reverse_posted_journal(...)`
- `create_accounting_year_with_monthly_periods(...)`
- `process_accounting_fee_charges(p_limit)`
- `process_accounting_payment_allocations(p_limit)`
- `process_accounting_payment_receipts(p_limit)`
- `process_accounting_payment_reversals(p_limit)`
- `process_accounting_school_expenses(p_limit)`
- `process_tuition_income_recognition_batch(p_limit)`
- `recover_stale_accounting_events(p_limit)`

Reviewed functions are SECURITY DEFINER with an empty `search_path`; inspected callable routines grant EXECUTE to `authenticated` (and, where applicable, `service_role`/owner). Keep schema qualification and search-path hardening. Do not blanket revoke or grant function access.

## Findings

### FIN-01 — Global staff authorisation (critical blocker)

The reviewed staff-facing routines call `public.has_staff_role(...)` with global roles such as proprietor, administrator and finance. The helper resolves an active global staff profile, not an active membership in a selected school. A staff role is therefore not yet bounded by school.

**Required:** resolve authenticated identity and active school membership inside trusted database code; derive role from that membership; reject suspended/revoked membership. Never trust browser-supplied school IDs or roles. Keep OWMEN GROUP platform administration separate from school finance roles.

### FIN-02 — Fee batch creation uses global pupils and calendar (critical blocker)

`create_fee_charge_batch` validates an active `academic_terms` row, selects from `public.students`, and inserts into `fee_charge_batches` and `fee_charges`. Its authorisation is global, and the inspected data path has no same-school validation for term, class or selected pupil IDs.

**Required:** resolve school from active membership; constrain term, class and every pupil to that school; stamp the same immutable school ID on the batch and generated charges; reject mixed-school/foreign IDs, including array inputs.

### FIN-03 — Invoice consistency checks do not establish tenant ownership (critical blocker)

`create_abla_invoice` locks selected charges, checks existence, pupil/year/term consistency and duplicate invoicing, then creates the invoice and invoice items. These are useful integrity checks, but do not prove that actor, pupil, charges and invoice belong to one school.

**Required:** verify pupil and all selected charges against the actor's school; enforce invoice/charge/pupil school consistency with same-school constraints and function checks.

### FIN-04 — Payment correction and fee adjustment require tenant-bound source validation (high)

`process_payment_correction` locks the payment and allocation before inserting reversal records. `record_fee_charge_adjustment` locks the fee charge before inserting its adjustment. Preserve these concurrency and audit controls. Their global role checks and source validation do not establish school ownership.

**Required:** verify payment, guardian relationship, allocation, charge and reversal/adjustment all belong to the same school. Preserve cumulative reversal limits, immutable correction history and approval requirements.

### FIN-05 — Journal posting/reversal and accounting periods are global (critical blocker)

`post_journal_entry` and `reverse_posted_journal` address journal and period/year records by IDs with global leadership authorisation. `create_accounting_year_with_monthly_periods` checks current years/periods globally. The inspected structures have no school key.

**Required:** scope year/period/account codes and current-period uniqueness per school; require journal, lines, accounts, period and year to share a school; validate reversal targets in the same school. A supplied foreign ID must fail closed.

### FIN-06 — Accounting event queue is a cross-tenant processing boundary (critical blocker)

The fee, payment-allocation, receipt, payment-reversal and school-expense processors and stale-event recovery use `accounting_event_queue`. They use `FOR UPDATE SKIP LOCKED`, a useful concurrency pattern, but the queue has no school ID and processors use global staff-role checks.

**Required:** stamp immutable school ownership on source events; verify source and journal destination belong to that school; scope claim/retry/recovery to an authorised school or tightly controlled platform worker. Do not trust tenant identifiers in event payloads without validating source records.

### FIN-07 — Inspected finance/accounting tables lack school keys (critical blocker)

Live column inspection confirmed no `school_id` or `tenant_id` on:

- Fees/invoices: `fee_charge_batches`, `fee_charges`, `invoices`, `invoice_items`
- Payments: `payments`, `payment_allocations`, `payment_reversals`, `payment_allocation_reversals`
- Accounting: `accounting_event_queue`, `accounting_years`, `accounting_periods`, `journal_entries`, `journal_lines`, `chart_of_accounts`
- Dependencies: `school_expenses`, `financial_system_settings`, `academic_terms`, `students`

Tenant isolation cannot be fixed in RPCs alone. Schema, FK graph, RLS, views, triggers, exports and background processing must be migrated together.

## Financial invariants to preserve

1. A fee charge is invoiced only once; invoice items match the same pupil, school, year and term.
2. Allocations cannot exceed valid payment/charge balances.
3. Reversals cannot exceed original payment/allocation; retain auditable, non-destructive reversal history.
4. Corrections retain authorisation, approval and reason trails.
5. Posted journals are not edited in place; journal entries balance and corrections use controlled reversal journals.
6. Journal, lines, accounts, accounting period and year are school-consistent.
7. Event processing remains idempotent, concurrency-safe and school-scoped, including retries/recovery.
8. Currencies, commencement settings, numbering sequences, chart of accounts and current periods are independent per school.
9. Guardian statements, invoices and receipts are limited to verified guardian relationships in the selected school.

## Required implementation sequence

1. Complete review of finance routines, triggers, views, policies, grants, FK dependencies and worker invocation paths.
2. Define trusted active-school membership and school-scoped role resolution; separate platform-owner permissions.
3. Establish the school registry, map ABLA as first tenant and prepare an auditable backfill.
4. Add school ownership to finance roots and dependants; backfill and reconcile ABLA before NOT NULL and same-school composite constraints.
5. Scope terms, accounts, settings, years/periods, numbering and event queue.
6. Update every finance RPC, trigger and worker; implement least-privilege grants and school-aware RLS. Preserve `search_path = ''`.
7. Recheck security-invoker views and all reports/exports.
8. Complete two-school isolation and ABLA regression tests before commercial onboarding.

## Release acceptance tests

- School A finance staff cannot create, view, adjust or invoice School B pupils/charges.
- Foreign pupil, fee, payment, invoice, allocation, journal, account and period IDs fail closed.
- A fee batch cannot mix schools; an invoice rejects a foreign-school charge even if year/term values match.
- Guardian accounts linked across schools see only the selected verified school's pupils and financial records.
- Allocations/reversals cannot cross schools or exceed original amounts.
- School A cannot post, inspect or reverse School B journals or periods.
- Queue claim, retry and stale-event recovery cannot process another school's events under a school-scoped actor.
- School-specific periods, numbering, accounts and settings remain independent.
- ABLA balances, references, allocations and posted journals remain unchanged after migration.

## Review boundary

This is a first-pass review of the named routines and selected table structures. It does **not** certify every finance-related SECURITY DEFINER function, trigger, view, policy, grant, worker invocation path or financial report. The complete finance routine family and trigger/event dependencies remain a release gate. No live database schema or data was changed.
