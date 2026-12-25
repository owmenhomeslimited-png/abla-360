# Tenant Review: Finance Trigger Integrity and Remaining Accounting Functions

**Review date:** 2026-12-25  
**Environment:** Read-only inspection of the live PostgreSQL catalogue export and current finance function definitions.  
**Status:** Documentation only. No financial data, accounting configuration, function, trigger, policy or schema was changed.

## Scope and relationship to earlier reviews

This document closes the remaining finance-specific trigger and accounting helper review after:
- `TENANT_FINANCE_FUNCTION_REVIEW.md` (first-pass finance RPC and event-worker review);
- `TENANT_ATTENDANCE_COMMUNICATION_ACADEMIC_EDGE_REVIEW.md` (parent portal finance-facing access and guardian relationship review);
- the generated catalogue export (all 131 function definitions, all 101 non-internal trigger definitions, ACLs, views, constraints and grants).

The catalogue includes 55 finance/accounting-related functions under the review's name-based finance grouping. The earlier finance review explicitly named 23; the remainder were inspected here or are covered by the dedicated guardian/parent review. This is a focused function/trigger assessment, not a claim that every finance routine has passed a formal independent code audit.

## Executive conclusion

The current finance engine has valuable accounting controls: locked payment/charge allocation checks, reversal amount ceilings, guardian-to-pupil validation, posted-journal immutability, balanced journal validation, account hierarchy checks, period/year date controls, bank reconciliation matching checks, tuition recognition snapshots, event capture and financial audit history.

Those controls are single-school controls. They validate relationships between ABLA records but do not yet prove that every referenced record belongs to the same tenant. A future migration must add tenant consistency without weakening the existing accounting invariants.

## Findings

### FIN-17 — Accounting period and year validation lacks school ownership
`validate_accounting_period()` checks that a period belongs to an accounting year and that dates/status/current-period flags are consistent. `validate_accounting_year()` enforces open/closed/locked lifecycle rules and prevents inappropriate changes after locking.

These are important controls to preserve. The selected year and period are currently linked by their existing IDs only; neither validation has a school context. After tenant introduction, the period's `accounting_year_id` must point to a year owned by the same school. School-scoped uniqueness is required for year code, period code and current-year/current-period invariants.

### FIN-18 — Journal and journal-line validation needs same-school account/period checks
`validate_journal_entry()` validates draft/posted lifecycle, posting metadata, journal immutability and the relationship between accounting year and period. `validate_journal_line()` prevents moving a line between journals and checks that the selected chart account exists, is active and is a posting account. `validate_journal_reversal_target()` limits reversals to eligible posted originals and prevents reversing a reversal.

The business rules are valuable and must remain. The missing tenant layer is consistency across journal, journal lines, account, period, accounting year and original journal. Composite same-school FKs or equivalent trigger checks must prevent a School A journal from using a School B account, period or reversal target.

### FIN-19 — Bank reconciliation validates accounting semantics but not tenant identity
`validate_bank_reconciliation_match()` checks the statement transaction, its imported bank account, the journal line, posted journal status and account information, and verifies the acting user through the current global leadership model.

A cross-school reference could still be structurally valid if IDs from another tenant were supplied. Bank statement import, transaction, bank account, reconciliation match, journal line, journal entry and actor membership must all resolve to one school. Preserve the existing rule that only posted journal lines can be reconciled.

### FIN-20 — Payment allocation preserves guardian-to-pupil linkage but not school scope
`validate_payment_allocation()` locks the payment and charge to prevent concurrent over-allocation, calculates adjustments and reversals, and checks that the payment guardian is linked to the charged pupil. This is a strong single-school integrity check.

The guardian-pupil relationship is currently global. In a multi-school model, the payment, guardian-school relationship, pupil, fee charge and any invoice must all belong to the same school. A guardian who is linked to pupils at two schools must not allow a payment at one school to be allocated to a charge at the other.

### FIN-21 — Reversal and adjustment guards need tenant-consistent source chains
`validate_allocation_reversal()`, `validate_payment_reversal()`, `validate_fee_charge_adjustment()` and `payment_reversal_total()` enforce original-amount ceilings and prevent over-reversal or adjustments that would undercut allocated amounts. These controls protect accounting correctness and must not be removed.

Their source chains currently follow global payment, allocation, charge, adjustment, snapshot and reversal IDs. The complete chain must be same-school: payment → allocation → charge → adjustment/reversal, and all linked accounting events must carry the same school identity. Retain row locks, concurrency protections, amount caps, reason trails and non-destructive audit history.

### FIN-22 — Chart-of-accounts hierarchy is global
`validate_chart_account_structure()` checks parent/child account type compatibility, active status, posting/group behaviour and circular hierarchy. `validate_payment_deposit_account()` and `validate_school_expense_accounts()` validate receiving and expense accounts against account types and payment methods.

These routines currently have no school ownership checks. Parent and child accounts, payment deposit accounts, expense accounts, paid-from accounts, bank accounts and journal line accounts must belong to the same school as the transaction. Account codes and system-account uniqueness must be scoped by school, not globally shared unless a deliberate immutable platform-wide reference model is designed.

### FIN-23 — Tuition recognition snapshot generation crosses global finance and calendar data
`create_tuition_recognition_snapshots()` is a SECURITY DEFINER trigger function invoked from school calendar day confirmation. It checks the reviewer and leadership role, then calculates tuition recognition from approved instructional days, academic terms, fee charges, adjustments, outstanding amounts and accounting exclusions.

This must be tenant-scoped across the calendar day, approval, term, fee charge, pupil, guardian relationship (where relevant), adjustments, recognition snapshot and accounting source exclusions. The current global financial commencement settings and global school calendar assumptions must become per-school configuration. Keep the existing recognition formula, duplicate protection and snapshot immutability.

### FIN-24 — Financial commencement date and fixed account mappings are single-school settings
`activate_financial_commencement_date()` updates the singleton row in `financial_system_settings` after leadership authorisation and prevents changing the commencement date once journal activity exists. `get_fee_account_mapping()` and `get_payment_purpose_liability_account_code()` expose fixed ABLA chart mappings.

The controls are appropriate for ABLA's current setup but cannot be treated as universal platform defaults. Financial commencement date, chart mappings, payment-purpose liability accounts, currency, fiscal year, invoice sequence and financial settings must be owned by each school. The current fixed mappings should be migrated as ABLA's own configuration, not copied into every future school without setup.

### FIN-25 — Accounting source exclusions and event-order helpers have no tenant key
`is_accounting_source_excluded()` resolves exclusions across fee adjustments, charges, payment allocations, allocation reversals and payment reversals. `has_prior_unprocessed_payment_event()` examines earlier events for a payment to preserve event processing order.

These helpers support accounting integrity, but `accounting_source_exclusions` and `accounting_event_queue` need a school key. A worker must claim and process only events for the selected school, and every source record reached from a queue item must match the event's school. Keep idempotency, ordering, row-locking and retry/stale-event recovery behaviour.

### FIN-26 — Trigger immutability functions must remain attached and regression-tested
The live trigger inventory includes protection for invoice records, fee charges, financial records, journal deletion, accounting source exclusions and tuition recognition snapshots. It also includes validation for accounting periods/years, journal entries/lines/reversals, payment allocations/reversals, chart accounts, bank reconciliation, expenses and tuition recognition.

These functions protect important financial invariants. Tenant migration must not detach or bypass them. Where a trigger function is SECURITY DEFINER, review its search path, execution identity, direct EXECUTE ACL and whether it trusts any caller-controlled school value. Trigger-only functions should have the narrowest practical EXECUTE ACL while remaining callable by their triggers; verify this in a migration test rather than assuming ACL changes are harmless.

### FIN-27 — Parent invoice, receipt and family balance RPCs need guardian-school context
The family financial summary, invoice and receipt RPCs derive access from the logged-in guardian account and pupil links. This is a useful identity/relationship check but the joins are global. They must use a school-scoped guardian relationship and ensure each invoice, receipt, payment, allocation, charge and pupil is part of the selected school. A guardian's account at one school must not expose financial records from another.

This finding is also recorded in the attendance/communications/Edge Function review.

## Queue and scheduler inventory

The live catalogue identifies `public.accounting_event_queue` as the only queue-like operational table. No `cron.job` relation, `pg_cron` extension or `pgmq` queue was present in the inspected database snapshot. The finance processors and stale-event recovery routines exist in the function catalogue; the present scheduler/worker invocation mechanism must be traced in the application and deployment configuration before multi-school rollout.

Do not assume that a database queue is tenant-safe because it is processed by a privileged function. Queue claim, source lookup, idempotency key, retry state, event audit and final journal posting all need an explicit school boundary.

## Required financial tenant invariants

1. Every finance record has exactly one owning school.
2. Pupil, guardian-school link, fee charge, invoice, payment and allocation are school-consistent.
3. Payment guardian must be linked to the pupil in that same school.
4. Reversal and adjustment totals remain bounded by the original amount and stay within the same school.
5. Journal, line, account, period, year and reversal target all belong to one school.
6. Bank import, transaction, bank account, match and journal line all belong to one school.
7. Tuition recognition uses the same school's approved calendar days, term, charges, adjustments and settings.
8. Financial settings, currency, account mappings, numbering and fiscal periods are per school.
9. Accounting event queue, source exclusions, worker claims and retries are school-scoped and idempotent.
10. Audit records derive school identity from trusted source records and remain immutable.
11. Guardian portal balances, invoices and receipts never aggregate across school boundaries unless an explicit, separately authorised cross-school family view is designed.
12. Existing ABLA totals, receipt/invoice numbering, opening balances, reversals and historical audit records reconcile exactly after migration.

## Required tests before release

- Attempt cross-school allocation, reversal, adjustment, invoice and receipt access using valid IDs from the other school.
- Attempt to post a School A journal with a School B account, period, year or reversal target.
- Attempt to match a School A bank statement line to a School B journal line.
- Process accounting events for two schools concurrently; assert no cross-tenant event claim, duplicate posting or skipped event.
- Verify school-scoped account codes, fiscal years, periods, commencement date, invoice numbering and currency.
- Verify guardian with pupils at two schools sees only the selected school's balances, invoices and receipts.
- Verify tuition recognition is calculated independently for each school's calendar, approved days, fee charges and settings.
- Re-run every allocation, reversal, journal, immutable-record and audit regression test against ABLA's existing records.

## Release decision

**Not ready for multi-school production.** The finance engine is a strong single-school foundation, but tenant consistency must be implemented at the relational, RLS, function, trigger and worker layers before another school is onboarded. No production migration should begin until the authoritative membership model, school-owned finance configuration and synthetic two-school test environment are ready.
