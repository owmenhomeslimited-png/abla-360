# Multi-School Foundation: Live Database Assessment

**Status:** Architecture assessment only — no production schema changes  
**Platform owner:** OWMEN GROUP  
**First operating tenant:** Ampontuah Best Link Academy (ABLA)  
**Supabase project:** `ffpxqqwtxfffmvmacweo`  
**Assessment date:** 24 December 2026

## 1. Executive finding

The current ABLA 360 database is a single-school application. The live database contains 61 base tables in the exposed `public` schema and 9 operational tables in `abla_private`. All 61 public tables have Row Level Security enabled, but none currently contains a `school_id` or `tenant_id` ownership column. No school/tenant registry table was found.

There are 25 public views. All 25 have `security_invoker=true`, are selectable by `authenticated`, and are not selectable by `anon`. This is a positive baseline: the views invoke underlying table permissions and RLS rather than bypassing them. They will still need tenant-aware underlying policies and query validation before a second school is onboarded.

The database has 147 foreign keys in `public` and 23 in `abla_private`, so ownership must be propagated along a substantial relationship graph. There are 118 public RLS policies and 75 authenticated-callable SECURITY DEFINER functions in `public`; the latter require a complete tenant-scope review. The private schema contains 2 SECURITY DEFINER functions and 9 RLS-enabled tables with no direct table policies.

The only current Storage bucket is the private `student-photos` bucket. It has four object policies that currently authorise access using the global ABLA staff-role helper. These policies must become school-aware before multiple schools share the project.

This is a verified architectural gap, not a reason to add a tenant column indiscriminately. The database contains linked student, guardian, staff, academic, attendance, communication, finance and accounting records. Tenant ownership must be introduced through a controlled migration that preserves existing identifiers, financial history, audit history, QR credentials and parent links.

## 2. Live database baseline

| Area | Observed state |
|---|---|
| Public base tables | 61 |
| Private attendance/QR tables | 9 |
| Public tables with RLS enabled | 61 |
| Public tables with RLS forced | 0 |
| Public tables with `school_id` or `tenant_id` | 0 |
| Tenant/school registry table | Not found |
| Public foreign keys | 147 |
| Private-schema foreign keys | 23 |
| Public RLS policies | 118 |
| Private-schema RLS policies | 0 |
| Authenticated-callable public SECURITY DEFINER functions | 75 |
| Private-schema SECURITY DEFINER functions | 2 |
| Public views | 25 |
| Views with `security_invoker=true` | 25 |
| Views selectable by anon | 0 |
| Views selectable by authenticated | 25 |
| Storage buckets | 1 (private `student-photos`) |
| Student-photo object policies | 4 (global ABLA role helper) |
| Active public staff profiles | 3 |
| Student rows | 72 |
| Guardian rows | 3 |
| Student–guardian links | 7 |
| Audit log rows | 511 (estimated live row count) |
| Academic subject result rows | 0 |
| Report-card detail rows | 0 |

RLS being enabled is a useful baseline, but it does not by itself provide tenant isolation. Existing policies and privileged functions must be made tenant-aware before a second school is onboarded. The 9 private tables have RLS enabled and no direct table policies; their intended access path must be confirmed through private-schema grants and narrowly authorised RPCs rather than adding broad policies.

## 3. Domain inventory and ownership classification

The following classification is the target ownership model. It is a design map, not a claim that tenant keys exist today.

### A. School-owned operational records

These records should belong to exactly one school. The school ownership should be explicit on the root record and enforced through tenant-aware foreign keys or equivalent database constraints.

- **People and enrolment:** `students`, `guardians`, `student_guardians`, `guardian_accounts`, `staff_profiles`.
- **Academic structure:** `academic_classes`, `academic_terms`, `class_subjects`, `academic_class_teacher_assignments`, `academic_subject_teacher_assignments`, `academic_assessment_configs`, `academic_subject_results`, `academic_report_card_details`.
- **Curriculum and teaching:** `curriculum_frameworks`, `curriculum_subjects`, `lesson_plans`, `lesson_plan_reviews`.
- **Timetable and calendar:** `class_timetables`, `class_timetable_entries`, `school_timetable_periods`, `combined_class_timetable_sessions`, `combined_class_timetable_classes`, `school_calendar_days`, `school_calendar_day_confirmations`, `school_calendar_events`.
- **School communication:** `school_announcements`, `announcement_recipients`, `announcement_notification_attempts`, `announcement_notification_deliveries`, `parent_announcement_reads`, `parent_message_threads`, `parent_messages`, `parent_message_reads`, `guardian_notification_preferences`, `guardian_notification_consent_events`, `live_desk_management_messages`, `live_desk_system_messages`.
- **Fees and finance:** `fee_charge_batches`, `fee_charges`, `fee_charge_adjustments`, `invoices`, `invoice_items`, `payments`, `payment_allocations`, `payment_reversals`, `payment_allocation_reversals`, `financial_system_settings`, `school_expenses`, `chart_of_accounts`, `journal_entries`, `journal_lines`, `accounting_years`, `accounting_periods`, `accounting_event_queue`, `accounting_source_exclusions`, `bank_statement_imports`, `bank_statement_transactions`, `bank_reconciliation_matches`, `tuition_income_recognition_ledger`, `tuition_income_recognition_snapshots`.
- **Audit and operational evidence:** `audit_logs`.

**Important:** `audit_logs` must carry a school context for school-scoped actions, while retaining a platform-level event context for genuine OWMEN GROUP administration. Audit records must never be silently reassigned when a school changes ownership.

### B. Private attendance and QR records

The `abla_private` schema currently contains:

- `attendance_records`
- `attendance_record_events`
- `attendance_settings`
- `attendance_stations`
- `attendance_station_operators`
- `class_master`
- `class_teacher_assignments`
- `student_qr_credentials`
- `student_qr_credential_events`

These records are school-owned and must be included in the tenant model. QR secrets and encrypted credential material must remain private; do not move them into an exposed schema as part of tenantisation. Attendance rows must be constrained to a pupil belonging to the same school as the attendance record.

### C. Platform-level records

The new platform registry and subscription/licensing records belong to OWMEN GROUP, not to an individual school. Proposed platform tables include:

- `platform_organisations` — OWMEN GROUP and any future platform-owning entities.
- `schools` — tenant registry, each school linked to its owning platform organisation.
- `school_memberships` — user-to-school membership, with school-scoped roles and active status.
- `school_subscriptions` — plan, billing state, limits, renewal and entitlement history.
- `platform_audit_logs` — platform-wide administrative actions, kept distinct from school audit history where appropriate.

These names are proposals only. They must be reconciled with any existing licensing or billing implementation before tables are created.

### D. Shared reference data

Curriculum frameworks and standard subject catalogues may eventually be shared as platform-managed reference data, but schools need versioned selections or school-specific overrides. Do not make mutable school configuration global. A school must be able to choose its curriculum, classes, grading bands, academic calendar, currency, fee structure, branding and communication preferences independently.

## 4. Tenant identity and authorisation model

1. A school is a tenant. A tenant belongs to an OWMEN GROUP platform organisation.
2. A user may belong to more than one school. A single global `staff_profiles.role` is therefore insufficient as the long-term source of school authorisation.
3. Introduce school-scoped memberships and role assignments. Resolve the active school from a trusted membership context; never trust a browser-supplied school ID or user-editable JWT metadata as proof of access.
4. Every school-owned row must be checked against the caller's active membership in that school.
5. Every parent/guardian read must prove both an active guardian account and a pupil–guardian link within the same school.
6. Cross-school access must be denied by default. OWMEN GROUP platform support access must be separately permissioned, time-bounded where appropriate, and audited.
7. Where records reference one another, use composite tenant-aware foreign keys (for example, `(school_id, student_id)`) where practical, so a row from one school cannot be linked to a row from another school.
8. SECURITY DEFINER functions, views, storage policies, RPCs and background processors must all enforce tenant scope. RLS alone is not sufficient for privileged code.

## 5. Safe migration plan

### Phase 0 — Baseline and dependency inventory (current phase)

- Preserve a copy of the current schema, policies, grants, constraints, triggers, views and function definitions.
- Produce a definitive table-to-domain map, including every foreign key and every SECURITY DEFINER function touching school data.
- Identify tables with no direct client policies and verify that access is intentionally mediated through RPCs or trusted server code.
- Identify storage buckets and object paths containing pupil, staff or school-specific files.
- Do not change live data during this phase.

### Phase 1 — Introduce platform and tenant registry

- Create the platform organisation, school registry and school membership model.
- Add one ABLA tenant and verify its identity before assigning operational data.
- Preserve existing staff identities; map current ABLA staff to school-scoped memberships.
- Keep existing role checks working during a controlled compatibility period.
- Add tenant-aware helper functions in a private, non-exposed schema.

### Phase 2 — Backfill school ownership

- Add nullable `school_id` columns first to school-owned root tables.
- Backfill every existing ABLA row to the ABLA tenant using deterministic, reviewed migration logic.
- Propagate ownership through dependent tables using verified foreign-key relationships.
- Add NOT NULL and tenant-aware composite constraints only after orphan and cross-tenant checks pass.
- Do not generate new pupil, guardian, staff, finance or attendance records to fill gaps.

### Phase 3 — Enforce isolation

- Update RLS policies to require active membership in the row's school.
- Update all RPCs and SECURITY DEFINER functions to derive and validate school access from trusted membership records.
- Retain `security_invoker=true` on tenant-facing views and confirm their underlying RLS policies enforce school scope.
- Scope Storage policies and object paths by school.
- Add automated cross-tenant denial tests for every domain.

### Phase 4 — Commercial operations

- Add plan entitlements, subscription status, school limits and billing lifecycle.
- Add school onboarding, controlled school creation, suspension/reactivation and export/closure workflows.
- Add tenant-aware monitoring, audit reports, backups and support procedures.
- Keep platform billing separate from each school's accounting ledger.

### Phase 5 — Second-school pilot

- Create a test tenant with synthetic data only.
- Verify that a staff user from School A cannot read, modify, export or infer School B records, and vice versa.
- Verify guardian access, finance, attendance, reports, notifications, QR flows, storage and background accounting processors.
- Only then onboard a real second school.

## 6. Required regression and acceptance tests

- Existing ABLA IDs and all current records remain unchanged after backfill.
- Every school-owned row has exactly one valid school owner.
- No foreign-key relationship crosses school boundaries.
- Staff permissions are evaluated within the selected school, not globally.
- Guardians see only linked children in their own school.
- Finance reports, receipts, reversals and journals cannot mix schools.
- Attendance QR credentials and attendance events cannot be replayed or queried across schools.
- Report cards, SBA positions, calendars and timetables are school-specific.
- Storage objects cannot be enumerated or downloaded across schools.
- Platform support access is explicit, limited and audited.
- School deletion/closure is a controlled lifecycle, not a cascading deletion of financial or audit history.

## 7. Current decisions

- **No tenant columns have been added.**
- **No live data has been modified.**
- **No existing policies have been weakened or replaced.**
- ABLA remains the first tenant and must continue operating during migration.
- The multi-tenant design must be additive and reversible at each migration stage.
- Do not onboard another school until isolation tests pass.

## 8. Next engineering deliverable

Build a machine-verifiable ownership manifest covering all 61 public tables and 9 private tables, all foreign keys, all RLS policies, all views and all callable privileged functions. Use that manifest to generate and review the exact migration order. The first production migration should introduce only the platform registry and ABLA tenant mapping; it must not bulk-change every operational table in one release.
