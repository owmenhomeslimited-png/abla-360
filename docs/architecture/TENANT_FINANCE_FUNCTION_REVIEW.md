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


## Additional finance routine and trigger dependency review

A second read-only pass extended the review to helper routines, additional queue workers and the trigger graph.

### FIN-08 — Global invoice numbering sequence and ABLA-specific prefix (high)

`generate_abla_invoice_number()` authorises through the global staff-role helper and calls the single `public.abla_invoice_number_seq` sequence. It returns an ABLA-branded prefix with the current year and sequence value. This is suitable only for the current single-school identity and does not provide an independent numbering namespace for multiple schools.

**Required:** generate invoice references from a school-scoped sequence or collision-safe tenant-aware allocator; preserve uniqueness, monotonicity and audit history. The school prefix/format should be configurable and should not assume every tenant is ABLA.

### FIN-09 — Additional accounting workers retain the same global queue boundary (critical blocker)

The additional routines `process_accounting_allocation_reversals` and `process_accounting_fee_adjustments` claim queue rows with `FOR UPDATE SKIP LOCKED`, then resolve the related reversal/adjustment, payment/allocation/charge, chart-of-account and accounting-period/year records before creating journal entries and lines. They use the global staff-role check and the same unscoped queue.

`process_tuition_income_recognition_snapshot` locks a snapshot, returns safely when a ledger entry already exists, and creates journal/ledger records using global accounting periods, years and chart-of-account records. The batch processor and snapshot worker both need school-aware idempotency keys and same-school validation.

**Required:** apply the tenant boundary to all worker entry points, including retries, recovery, allocation reversals, fee adjustments and tuition recognition. Ensure source event, source business record, snapshot/ledger, journal, account and period all share one school. Preserve the existing lock/idempotency patterns.

### FIN-10 — Invoice and accounting triggers enforce useful invariants but not tenant consistency (critical blocker)

Live trigger attachment inspection found:

- `audit_abla_invoice_records` runs after invoice and invoice-item inserts and writes to `audit_logs`.
- `validate_abla_invoice_item` runs before invoice-item insert and looks up invoice and fee charge records.
- `capture_accounting_event` runs after inserts into payments, payment allocations, payment allocation reversals, payment reversals, fee charges, fee charge adjustments and school expenses, inserting into `accounting_event_queue`.
- Accounting period/year validation triggers guard period bounds, year status and protected fields.
- Journal-entry and journal-line triggers validate period/year alignment, posted-state protection, journal line/account existence and balancing before posting.
- Journal reversal validation checks the original journal and posted state.
- Payment reversal validation checks payment/reversal/allocation totals.
- Deposit-account and expense-account triggers validate account references and payment-method/account requirements.
- Fee-adjustment validation protects fee balances, net allocations and recognised tuition.
- Tuition-recognition snapshot/ledger triggers validate teaching confirmation, reviewed status, calendar-day/term/fee relationships and expected ledger amounts.

These are important existing integrity controls. The reviewed trigger bodies and their attached tables do not establish a tenant context; the invoice item, journal line, payment deposit-account, school-expense account, reversal and queue-capture checks are ID-based against globally addressed records. Trigger functions execute as SECURITY DEFINER, so their tenant checks must be explicit rather than assumed from caller RLS.

**Required:** update every trigger to reject cross-school parent/child/account/period/source references. For each trigger-created audit or queue row, derive school ownership from the trusted source row and preserve it in the new record. Keep audit events append-only and retain current financial protections.

### FIN-11 — Tuition recognition derives financial events from academic operations (high)

The tuition recognition trigger is attached to approval of school-calendar day confirmations. It reads school calendar days, approved instructional days, fee charges, outstanding details, academic terms and existing snapshots/ledger entries before generating recognition snapshots. This creates a dependency between academic calendar/teaching confirmation and finance.

**Required:** when tenant keys are introduced, the school identity must agree across calendar day, confirmation, instructional-day approval, fee charge, academic term, snapshot and ledger. A cross-school mismatch must stop recognition rather than silently create a financial posting. Keep review-status, reviewer identity and recognition amount validation.

### FIN-12 — Platform-wide versus school-wide accounting setup needs explicit ownership (high)

`create_accounting_year_with_monthly_periods` and `setup_fy2026_accounting_structure` use global leadership authorisation and global checks for current years/periods. The latter is a one-off setup routine and should not become a general tenant-provisioning mechanism.

**Required:** make accounting years, periods and chart-of-account templates school-owned; treat any platform-level template as immutable shared reference data copied/instantiated into a school ledger. Provisioning must be idempotent per school and must never overwrite or lock another school's current period.

### Additional acceptance tests

- Two schools can generate invoice numbers independently without collisions, and ABLA's existing references remain unchanged.
- An invoice item cannot reference a fee charge from a different school.
- A journal line cannot use another school's chart-of-account entry; a journal cannot reference another school's period/year.
- Payment deposit and expense accounts must belong to the same school as the payment/expense.
- Trigger-created accounting events and audit records inherit the source school's identity.
- Tuition recognition cannot combine a confirmation, calendar day, fee charge or academic term from different schools.
- Queue workers and stale-event recovery are isolated by school while retaining idempotency and concurrent worker safety.
- School-specific setup cannot change another school's current accounting year or period.


## Review boundary

This is a first-pass review of the named routines and selected table structures. It does **not** certify every finance-related SECURITY DEFINER function, trigger, view, policy, grant, worker invocation path or financial report. The complete finance routine family and trigger/event dependencies remain a release gate. No live database schema or data was changed.


## Additional finance view and RLS review

A further read-only pass inspected the finance-related views and current RLS policies on the underlying finance tables.

### FIN-13 — Financial reporting views aggregate globally (critical blocker)

The inspected views include `student_financial_balances`, `school_fee_financial_summary`, `school_daily_collections`, `school_termly_fee_reports`, `invoice_financial_details`, `fee_charge_outstanding_details`, `school_expense_summary`, `school_expense_category_summary`, `school_monthly_expense_reports`, `general_ledger_account_activity`, `general_ledger_trial_balance`, `general_ledger_trial_balance_summary`, `balance_sheet_account_activity`, `income_statement_account_activity`, `bank_reconciliation_statement_activity`, `bank_reconciliation_statement_summary`, `bank_reconciliation_unmatched_cashbook` and `tuition_income_recognition_schedule`.

Their definitions aggregate across the underlying tables without explicit school predicates. The earlier catalogue review confirmed the current 25 views are all `security_invoker=true`, which is an important protection to retain: the views should execute under the caller's underlying-table permissions/RLS rather than bypassing them. However, the current RLS policies use the global `has_staff_role(...)` helper and are not tenant-scoped. Once multiple schools share the database, these reporting views can aggregate across tenants unless the underlying rows are correctly isolated.

**Required:** retain `security_invoker=true`; scope underlying RLS policies by active school membership and verified guardian-school relationships; make every view's join graph tenant-consistent. Add explicit school filtering where needed for correct grouping, balances and report output. Test totals against two synthetic schools with overlapping academic years, class names, account codes and dates.

### FIN-14 — Current finance RLS is role-scoped, not tenant-scoped (critical blocker)

The inspected policies on fee charges/batches, invoices/items, payments/allocations/reversals, school expenses, accounting queue, accounting years/periods, chart of accounts, bank reconciliation, tuition-recognition records, academic terms and audit logs generally authorise with global `has_staff_role(...)`. Examples include finance read policies for payments, fee charges, invoices, journal entries/lines and expenses; leadership policies for academic terms and accounting years/periods; and finance read access to the accounting event queue.

The policies provide role-based single-school access today, but they do not require an active membership in a specific school. A role check alone is not a tenant boundary. The finance queue and audit log are especially sensitive because they aggregate operational metadata across many source records.

**Required:** replace global role predicates with school-membership-aware policies; validate both `USING` and `WITH CHECK` on updates; derive school from protected parent/source records where appropriate; ensure insert policies cannot stamp a caller-selected foreign school ID. Keep platform audit access separate from school audit access.

### FIN-15 — Bank reconciliation is another school-owned financial subsystem (high)

The view and trigger inventory includes bank statement imports, statement transactions and reconciliation matches. Their views join imports, transactions, matches, cashbook balances, journals and chart-of-account entries. Existing insert/read policies use global finance roles. The data model must bind each imported statement, transaction, match, bank/cash account, journal line and reconciliation result to the same school.

**Required:** school-scope bank accounts and imported statement records; enforce same-school references for reconciliation matches and cashbook/journal links; isolate reconciliation reports and immutable imported statement evidence by school.

### FIN-16 — Audit records need tenant identity without losing platform oversight (high)

The inspected `record_financial_audit()` and `audit_abla_invoice_records()` trigger functions write audit events to `public.audit_logs` with actor, action, table, record ID and JSON details. The current audit read policy is leadership-role based and global. Audit events need a reliable school association so a school administrator can inspect only that school's audit trail while OWMEN GROUP platform security personnel retain separately governed platform-level oversight.

**Required:** persist source school ID on audit events (derived from the source row or a validated parent record); protect audit rows from tenant reassignment/deletion; separate tenant audit access from platform audit access; avoid treating an untrusted JSON payload as the authority for school identity.

### Additional release acceptance tests

- Each financial reporting view returns only the selected school's rows and totals, including ledger and bank reconciliation views.
- Similar account codes, academic terms, dates and class names in two schools do not combine totals or running balances.
- A finance role in School A cannot read School B's fee, payment, accounting queue, bank statement or reconciliation records through either base tables or views.
- A school leader can read that school's audit trail but cannot inspect another school's audit events.
- OWMEN GROUP platform audit access is separately authorised and logged.
- All finance view definitions remain `security_invoker=true` after migration and view/RLS tests are rerun.
