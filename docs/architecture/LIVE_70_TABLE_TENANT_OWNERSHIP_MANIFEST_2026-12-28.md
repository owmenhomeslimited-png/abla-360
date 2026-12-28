# ABLA 360 Live 70-Table Ownership Manifest — Tenant Readiness

**Status:** Read-only inventory and proposed ownership classification; not an approved migration.  
**Inventory date:** 2026-12-28  
**Source:** Live Supabase catalogue query against project `ffpxqqwtxfffmvmacweo`, schemas `public` and `abla_private`.  
**Production changes:** None. This document records catalogue metadata only.

## 1. Verified baseline

- 70 base tables: 61 in `public`, 9 in `abla_private`.
- RLS is enabled on all 70 tables.
- No tenant control-plane tables are present.
- No current table has a verified tenant ownership boundary in the form of `school_id`.
- The existing policies and role helpers are single-school/global; RLS being enabled does not itself provide school isolation.

The inventory was read-only. It did not read pupil or guardian row contents and did not alter production.

## 2. Proposed ownership classification

The existing architecture blueprint classifies the current schema as:
- 59 public school-owned tables;
- 9 private school-owned attendance/QR tables;
- 2 curriculum tables requiring row-level scope classification.

This is a proposed target ownership model, not a statement that the tables are already tenant-safe.

### A. Public school-owned tables (59)

**People, pupil records and audit (6)**
- `public.audit_logs`
- `public.guardian_accounts`
- `public.guardians`
- `public.staff_profiles`
- `public.student_guardians`
- `public.students`

**Academic, assessment, timetable and calendar (18)**
- `public.academic_assessment_configs`
- `public.academic_class_teacher_assignments`
- `public.academic_classes`
- `public.academic_report_card_details`
- `public.academic_subject_results`
- `public.academic_subject_teacher_assignments`
- `public.academic_terms`
- `public.class_subjects`
- `public.class_timetable_entries`
- `public.class_timetables`
- `public.combined_class_timetable_classes`
- `public.combined_class_timetable_sessions`
- `public.lesson_plan_reviews`
- `public.lesson_plans`
- `public.school_calendar_day_confirmations`
- `public.school_calendar_days`
- `public.school_calendar_events`
- `public.school_timetable_periods`

**Finance, accounting and payment (23)**
- `public.accounting_event_queue`
- `public.accounting_periods`
- `public.accounting_source_exclusions`
- `public.accounting_years`
- `public.bank_reconciliation_matches`
- `public.bank_statement_imports`
- `public.bank_statement_transactions`
- `public.chart_of_accounts`
- `public.fee_charge_adjustments`
- `public.fee_charge_batches`
- `public.fee_charges`
- `public.financial_system_settings`
- `public.invoice_items`
- `public.invoices`
- `public.journal_entries`
- `public.journal_lines`
- `public.payment_allocation_reversals`
- `public.payment_allocations`
- `public.payment_reversals`
- `public.payments`
- `public.school_expenses`
- `public.tuition_income_recognition_ledger`
- `public.tuition_income_recognition_snapshots`

**Announcements, parent communication and Live Desk (12)**
- `public.announcement_notification_attempts`
- `public.announcement_notification_deliveries`
- `public.announcement_recipients`
- `public.guardian_notification_consent_events`
- `public.guardian_notification_preferences`
- `public.live_desk_management_messages`
- `public.live_desk_system_messages`
- `public.parent_announcement_reads`
- `public.parent_message_reads`
- `public.parent_message_threads`
- `public.parent_messages`
- `public.school_announcements`

### B. Private school-owned attendance and QR tables (9)

- `abla_private.attendance_record_events`
- `abla_private.attendance_records`
- `abla_private.attendance_settings`
- `abla_private.attendance_station_operators`
- `abla_private.attendance_stations`
- `abla_private.class_master`
- `abla_private.class_teacher_assignments`
- `abla_private.student_qr_credential_events`
- `abla_private.student_qr_credentials`

These tables must remain outside direct client access. Tenant scoping must be enforced through the approved server-side/RPC/Edge Function paths, and QR credentials must never be exposed as ordinary school data.

### C. Curriculum scope requires row-level classification (2)

- `public.curriculum_frameworks`
- `public.curriculum_subjects`

Do not simply mark all rows global or add nullable `school_id` and leave scope ambiguous. Existing catalogue evidence identifies a Ghana NaCCA reference framework and an ABLA-specific Early Childhood Development framework. The future model must distinguish immutable/versioned platform reference content from ABLA-owned school content. Subject scope should follow its framework; school-specific offerings and overrides must remain school-owned.

## 3. Cross-table dependencies that make this a whole-system change

A tenant migration cannot stop at adding `school_id` to `students` and `staff_profiles`. Existing foreign keys connect the following domains:

- **Pupil graph:** students → student_guardians / academic results / report cards / invoices / fee charges / attendance / QR credentials.
- **Guardian graph:** guardians → guardian_accounts / student_guardians / payments / notification consent and preferences / announcement recipients and deliveries / parent threads and reads.
- **Staff graph:** staff_profiles → attendance operators and station assignments / class teacher assignments / subject teacher assignments / lesson plans and reviews / audit actors.
- **Finance graph:** fee charges → batches / adjustments / invoice items / payment allocations / tuition recognition; payments → allocations / reversals; journals → lines / accounting periods / accounts / reconciliation.
- **Academic graph:** classes → subjects / teacher assignments / timetables / combined sessions / lesson plans; terms → assessments / results / calendars / report cards / accounting periods.
- **Communications graph:** announcements → recipients / read receipts / delivery attempts; parent threads → messages / reads.
- **Attendance graph:** attendance records → calendar day / student / station / staff actor; QR credentials → pupil / creator / revoker / credential events.

The full foreign-key inventory must be rechecked at migration time. This summary is a dependency map, not a substitute for a generated FK-by-FK validation report.

## 4. High-risk design decisions to resolve before DDL

1. **Staff identity:** current `staff_profiles.user_id` is unique and referenced by multiple attendance/QR foreign keys. Do not drop or weaken this constraint until every dependent FK, Edge Function and lookup has been migrated to school membership/profile identity.
2. **Guardian identity:** `guardian_accounts` currently has global uniqueness assumptions. Preserve Auth identity globally but scope guardian profiles, account links, consent, preferences and pupil relationships by school.
3. **Finance attribution:** every fee, invoice, payment, allocation, reversal, expense, journal, accounting period/year, queue item and recognition record must carry immutable school attribution or derive it through validated composite relationships. Preserve reversals, idempotency and ledger history.
4. **Queue workers:** asynchronous accounting/notification jobs must retain and revalidate school attribution when processed; do not infer school from a mutable global record after enqueue.
5. **Composite relationships:** child and join rows must not connect a School A parent record to a School B child record. Add same-school composite FKs after unique composite targets exist and existing data is reconciled.
6. **Business keys:** admission numbers, invoice/receipt references, accounting period/year codes, timetable identifiers and attendance station codes need school-scoped uniqueness where the business rules require it.
7. **Views and routines:** inspect security-invoker views, SECURITY DEFINER functions, triggers and RPCs. Table RLS alone cannot protect a privileged routine that accepts another school's UUID.
8. **Storage and Edge Functions:** object paths, QR stations, token records and every user-scoped Edge Function must validate the same school membership on the server.
9. **Curriculum:** keep shared NaCCA reference material immutable and distinguish it from ABLA ECD content and each school's own framework/subject overrides.

## 5. Required next evidence

Before a tenant migration is designed for production:
- Generate a complete FK list with source/target columns for all 70 tables.
- Inventory all 109 SECURITY DEFINER routines and identify each exposed caller and school-ownership path; the existing routine review is a first-pass review, not final line-by-line approval.
- Inventory all views, triggers, scheduled workers, Edge Functions, storage policies and application direct table/RPC calls.
- Reconcile each table to exactly one ownership class: platform-global reference, organisation-owned, school-owned, or explicitly hybrid.
- Record the backfill rule and row counts for every school-owned table; retain current ABLA UUIDs and history.
- Confirm all tenant-scoped unique keys and same-school composite foreign keys on a disposable database.
- Execute the two-school test plan in `TWO_SCHOOL_ISOLATION_TEST_PLAN.md` with real authenticated identities and negative tests.


## 7. Live routine catalogue snapshot (read-only)

A separate catalogue query on 2026-12-28 counted functions in `public` and `abla_private`:
- 132 functions total;
- 110 marked `SECURITY DEFINER`;
- 76 SECURITY DEFINER functions executable by `authenticated`;
- 0 SECURITY DEFINER functions executable by `anon`.

This is a fresh catalogue count and differs from the earlier 109-routine first-pass review summary. Treat the live count above as the current snapshot; reconcile overloads, newly added routines and any historical review list before relying on prior totals. This count is not a line-by-line security review. Every exposed SECURITY DEFINER function still requires caller, identity, membership, school-scope, search-path and side-effect review. In particular, a table-level RLS pass cannot establish safety of a privileged routine.

## 8. Explicit non-claims

This manifest does not implement tenant isolation, approve a final schema, prove that all 109 routines are safe, or authorise a production migration. The current result remains:

`BASELINE_CONFIRMED_SINGLE_SCHOOL_NOT_TENANT_READY`
