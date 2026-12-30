# ABLA 360 — Cross-Module Tenant Dependency Matrix

**Review date:** 28 December 2026  
**Environment:** Read-only live PostgreSQL catalogue and default-branch application inspection  
**Status:** Architecture/release planning only. No schema, policy, financial, pupil or attendance data changed.

## Executive decision

ABLA 360 is a confirmed single-school deployment, not tenant-ready. The live schema has 70 base tables with RLS enabled, but the reviewed ownership-critical records have no `school_id`, and existing foreign keys generally connect records by a single UUID rather than enforcing same-school ownership.

Tenant conversion must therefore be a coordinated database-and-application migration. Adding a school selector to the interface, adding nullable `school_id` columns, or filtering lists in JavaScript would not provide isolation.

## 1. Live relationship evidence

The following relationships were confirmed from the live PostgreSQL foreign-key catalogue. They are representative dependency paths, not an exhaustive schema export.

| Domain | Observed relationship path | Required tenant invariant |
|---|---|---|
| Pupil identity | `students.academic_class_id → academic_classes.id` | Pupil and class must belong to the same school. |
| Guardian/family | `student_guardians.student_id → students.id`; `student_guardians.guardian_id → guardians.id`; `guardian_accounts.guardian_id → guardians.id` | A guardian relationship and guardian account must be explicitly scoped to the school; no cross-school pupil link. |
| Fee charging | `fee_charges.student_id → students.id`; `fee_charges.batch_id → fee_charge_batches.id`; `fee_charge_adjustments.charge_id → fee_charges.id` | Charge, batch, adjustment and pupil must share one school. |
| Invoices | `invoices.student_id → students.id`; `invoice_items.invoice_id → invoices.id`; `invoice_items.fee_charge_id → fee_charges.id` | Invoice, pupil, item and fee charge must share one school. |
| Payments | `payments.guardian_id → guardians.id`; `payments.deposit_account_id → chart_of_accounts.id`; `payment_allocations.payment_id → payments.id`; `payment_allocations.charge_id → fee_charges.id` | Payment, guardian, charge, pupil, allocation and deposit account must be school-consistent. |
| Reversals | `payment_reversals.payment_id → payments.id`; `payment_allocation_reversals.allocation_id → payment_allocations.id` | Reversal and original record must have the same school; amount ceilings and immutability remain enforced. |
| Expenses | `school_expenses.expense_account_id/paid_from_account_id → chart_of_accounts.id` | Expense and both accounts must belong to one school; actor identity must be derived from `auth.uid()`. |
| Accounting | `accounting_periods.accounting_year_id → accounting_years.id`; `accounting_periods.academic_term_id → academic_terms.id`; `journal_entries.accounting_period_id/accounting_year_id → periods/years`; `journal_lines.journal_entry_id → journal_entries.id`; `journal_lines.account_id → chart_of_accounts.id` | Period, year, term, journal, line and account must share one school. |
| Bank reconciliation | `bank_statement_imports.account_id → chart_of_accounts.id`; `bank_statement_transactions.statement_import_id → bank_statement_imports.id`; `bank_reconciliation_matches.statement_transaction_id/journal_line_id → transaction/line` | Import, transaction, bank account, match and journal line must share one school. |
| Academic results | `academic_subject_results.student_id → students.id`; `academic_subject_results.academic_term_id → academic_terms.id`; `academic_subject_results.class_subject_id → class_subjects.id` | Student, class/subject, term and result must share one school. |
| Report cards | `academic_report_card_details.student_id → students.id`; class and term references point to `academic_classes` and `academic_terms` | Student, class, term and report must share one school. |
| Staff assignments | `academic_class_teacher_assignments.class_id → academic_classes.id`; staff assignment rows reference `staff_profiles.id` | Assignment, staff membership, class and subject must share one school; one Auth identity may have multiple school memberships. |
| Attendance | Private attendance records reference private stations; events reference attendance records; station operators reference stations | Pupil, staff operator, station, credential, calendar day, event and attendance record must share one school. Keep private QR/attendance storage private. |
| Sales/inventory | School sales and inventory tables exist; their complete cross-domain FK graph was not included in this focused query | Product, stock movement, sale, sale line, payment/cashbook and chart accounts must be school-scoped; verify all FKs and triggers before implementation. |

**Important:** the observed single-column foreign keys prove referential integrity, not tenant consistency. Composite same-school foreign keys or equivalent database-enforced constraints are required where records cross ownership boundaries.

## 2. Cross-module migration dependency order

| Batch | Modules / records | Must be established before |
|---|---|---|
| 0 — Baseline and source recovery | Reconcile authoritative migration sources; freeze schema catalogue, FK graph, trigger bodies, grants, policies and app callers. | Any executable tenant migration. |
| 1 — Organisation and school control plane | Organisations, schools, school lifecycle, platform membership, school membership, capability grants, active-school context. | Assigning ownership to existing data. |
| 2 — Staff identity and roles | Global Auth identity separated from school-specific staff employment/membership; migrate staff assignments and Edge Function authorisation. | School-scoped staff access to any module. |
| 3 — Guardian identity and family links | Guardian account model, guardian-school membership, pupil relationships, consent and notification preferences. | Parent Portal, payments and parent communications. |
| 4 — School configuration and academic calendar | Classes, terms, calendar days, assessment configuration, subjects/curriculum ownership and school-specific settings. | Pupil, academic, timetable, attendance and finance operations. |
| 5 — Pupil and academic operations | Students, enrolments, class-subjects, results, report cards, lesson plans, timetable, teaching confirmation. | Reports and fee/attendance operations relying on pupil/class/term identity. |
| 6 — Finance and accounting | Charges, batches, adjustments, invoices, payments, allocations, reversals, expenses, chart of accounts, years/periods, journals, bank reconciliation, tuition recognition and event queue. | Financial reports, reconciliation, parent balances and automated accounting. |
| 7 — Attendance, QR, communications and storage | Stations, operators, credentials, attendance events, announcements, messages, notification attempts/deliveries, consent, photo object paths and audit. | Full school operational rollout and parent-facing notifications. |
| 8 — Database enforcement and app cutover | Composite FKs, RLS policies, RPCs, views, triggers, Storage policies, Edge Functions, all direct Data API callers and offline sync. | Second-school pilot. |
| 9 — Controlled two-school pilot | Synthetic School A, School A2 and School B; adversarial read/write, parent, staff, finance, attendance, storage and lifecycle tests. | Production onboarding of a second school. |

This ordering reflects dependencies, not a commitment to migrate every module in one deployment. Each batch requires a rollback plan, idempotent backfill, validation queries and a rehearsal on a disposable copy.

## 3. Mandatory invariants shared across modules

1. The organisation and school are server-owned records; clients cannot create authority by changing URL parameters, local storage, JWT user metadata or request payloads.
2. Every operational record has exactly one owning school, except explicitly versioned platform reference data and separately governed platform-level records.
3. Every cross-record relationship is same-school validated, preferably by composite foreign keys that include `school_id`.
4. Every staff action is authorised against the authenticated user’s active membership in the selected school and a school-specific capability.
5. Every guardian read/write is authorised through the authenticated guardian account and explicit pupil relationship in that school.
6. Every RPC, view, trigger, Edge Function, Storage policy and background worker enforces the same boundary. Frontend filtering is UX only.
7. Background jobs derive school ownership from trusted persisted source rows, claim only that school’s work, and retain idempotency, locking, ordering, retry and audit semantics.
8. School suspension or membership revocation blocks future access without deleting historical records.
9. Global platform support access is separately authorised, time-limited and audited; it is not an implicit proprietor bypass.
10. All reports and aggregates are scoped consistently, including dashboards, fee health, family balances, class positions and bank reconciliation.

## 4. High-risk dependency intersections

- **Guardian ↔ pupil ↔ payment:** a payment guardian must be linked to the pupil in the same school as the fee charge. This is a direct financial privacy boundary.
- **Pupil ↔ class ↔ term ↔ result/report:** class labels and term names can repeat across schools; IDs and school ownership must be validated together.
- **Staff ↔ assignment ↔ attendance station/QR:** a staff member’s global role must not authorise actions at a school where they have no active membership.
- **Finance ↔ academic term:** accounting periods reference academic terms; current-term changes must not alter another school's reporting period.
- **Finance ↔ event queue ↔ journal:** source event, queue row, worker claim, journal, period and account must all have the same school.
- **Communications ↔ guardian consent ↔ school:** announcements and notifications must not leak across schools; consent must be applied in the relevant school/channel context.
- **Storage ↔ pupil ↔ school:** object paths and signed access must bind the object to a school and authorised pupil relationship, not just a global staff role.
- **Sales/inventory ↔ accounting:** stock, sales, cashbook and chart-account postings must remain within one school's ledger.

## 5. Application caller coverage

Confirmed caller files inspected from the default branch include:
- `ABLA_360_Finance_Control_Centre.html`
- `ABLA_360_Finance_Recording.html`
- `ABLA_360_Financial_Year_Setup.html`
- `ABLA_360_Family_Statements_Integrated.html`
- `ABLA_360_Invoices_Integrated_Fixed.html`
- `ABLA_360_School_Sales_Inventory.html`
- `ABLA_360_Academic_Performance_Report_Cards.html`
- `ABLA_360_Curriculum_Timetable_Manager.html`
- `ABLA_360_Daily_Teaching_Confirmation.html`
- `ABLA_360_Parent_Portal.html`
- Attendance QR Edge Function and staff-management Edge Function.

This is a confirmed sample of active-looking callers, not an exhaustive inventory of every HTML artefact, archived duplicate, external automation or menu link. The cutover checklist must search the complete repository and classify every caller as active, legacy or unused before changing interfaces or RPC signatures.

## 6. Release gates and explicit non-actions

Before tenant implementation:
- resolve migration-source reconciliation; do not fabricate missing migration files from live schema state;
- complete trigger-body and function-caller review for all modules;
- inspect all FK/unique/check constraints and table grants;
- map all 70 tables, all policies, views, functions, triggers and Storage policies to an owner model;
- define safe backfill ownership for every existing ABLA row using authoritative school context, not role, class label, phone, admission number or guesswork;
- rehearse the complete additive migration and rollback against a disposable database;
- pass synthetic two-school tests through direct table access, RPC, Edge Functions, Storage, reports, notifications and background processing.

No tenant migration was applied by this review. No production rows were read beyond catalogue metadata or modified. No accounting setup, scheduler, policy, trigger or application caller was changed.

**Current release status: BASELINE_CONFIRMED_SINGLE_SCHOOL_NOT_TENANT_READY.**
