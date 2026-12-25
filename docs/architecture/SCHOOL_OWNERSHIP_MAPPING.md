# School Ownership Mapping — ABLA 360

**Status:** Architecture assessment only; no database changes.
**Snapshot:** 2026-12-25
**Scope:** 70 current base tables across `public` and `abla_private`.
**Purpose:** Establish a reviewed ownership classification before any tenant migration.

## 1. Classification rules

- **School-owned:** operational records, configuration, financial records, people records or communications created and controlled by one school. These require a verified `school_id` boundary (directly or through a rigorously enforced parent relationship).
- **Platform-owned:** OWMEN GROUP commercial control-plane records such as organisations, tenant registry, licensing, subscriptions and platform audit. These must not be mixed with school operational data.
- **Shared reference / versioned catalogue:** centrally maintained reference content may be shared read-only, but school-specific activation, mapping, overrides and history remain tenant-owned.
- **Derived / queue / audit:** ownership follows the source school record; background workers and audit trails must carry and validate that school context.
- **Identity vs relationship:** a login/person identity may be global, while their staff membership, guardian relationship and permissions are school-scoped.

The current schema has no `school_id` or `tenant_id` columns and no tenant registry. The classifications below are proposed target ownership, not claims that tenant isolation already exists.

## 2. Proposed ownership inventory

### 2.1 School-owned academic, teaching and assessment data

| Table | Target owner | Boundary / notes |
|---|---|---|
| `academic_assessment_configs` | School | Term/stage assessment weights and grading configuration. |
| `academic_class_teacher_assignments` | School | Assignment joins school class and school staff membership. |
| `academic_classes` | School | Class catalogue and school-specific class structure. |
| `academic_report_card_details` | School | Pupil/term report-card data; composite references to school pupil, class and term. |
| `academic_subject_results` | School | Pupil assessment results; validate pupil, subject and term belong to same school. |
| `academic_subject_teacher_assignments` | School | Assignment joins school subject and staff membership. |
| `academic_terms` | School | School academic-year and term calendar. |
| `class_subjects` | School | School class-to-subject offering; references shared curriculum subject where applicable. |
| `class_timetable_entries` | School | Child of school timetable; all referenced assignments/periods must share school. |
| `class_timetables` | School | School timetable versions and publication state. |
| `combined_class_timetable_classes` | School | Child of school combined session and school class. |
| `combined_class_timetable_sessions` | School | School teaching session and staff assignment. |
| `lesson_plan_reviews` | School | Review of school lesson plan by school staff member. |
| `lesson_plans` | School | School term/class/subject and author/reviewer membership. |
| `school_calendar_day_confirmations` | School | School-day teaching confirmation and reviewer. |
| `school_calendar_days` | School | School instructional calendar. |
| `school_timetable_periods` | School | School timetable periods and daily schedule. |

### 2.2 School-owned pupil, guardian relationship and parent services

| Table | Target owner | Boundary / notes |
|---|---|---|
| `students` | School | Each pupil belongs to exactly one school; preserve existing ABLA IDs/admission numbers. |
| `student_guardians` | School relationship | Link a school pupil to a guardian identity; guardian may have relationships at multiple schools. |
| `guardians` | School-owned guardian profile | Treat this as the school's guardian/contact profile. A global person/Auth identity may link to multiple school-specific guardian profiles; never share one school's contact/relationship authority with another school by inference. |
| `guardian_accounts` | School-scoped guardian membership | Link the global Auth user to a school-owned guardian profile. Replace the current one-to-one uniqueness assumptions with school-scoped constraints only after all parent RPCs and relationships are migrated. |
| `guardian_notification_consent_events` | School-scoped relationship/evidence | Consent purpose, school, channel, actor and evidence must be explicit; do not reuse one school's consent as another's. |
| `guardian_notification_preferences` | School-scoped preference | Preferences may differ by school; avoid global preference leakage. |
| `announcement_notification_attempts` | Derived school delivery | Inherit school from delivery; workers must retain school context. |
| `announcement_notification_deliveries` | School | School announcement, school guardian relationship and delivery channel. |
| `announcement_recipients` | School | School announcement-to-guardian recipients. |
| `parent_announcement_reads` | School | Read receipt for a school announcement and school guardian relationship. |
| `parent_message_threads` | School | School-scoped guardian conversation; validate guardian membership. |
| `parent_messages` | School | Child of school-scoped thread; sender identity is not sufficient authorisation. |
| `parent_message_reads` | School | Read receipt inherits school from thread/message and validates reader membership. |

### 2.3 School-owned finance and accounting

| Table | Target owner | Boundary / notes |
|---|---|---|
| `accounting_event_queue` | Derived school queue | Must inherit and persist source school; worker validates tenant before posting. |
| `accounting_periods` | School | School accounting year and academic term. |
| `accounting_source_exclusions` | School | Exclusion must be limited to school source records and approved by that school's authorised role. |
| `accounting_years` | School | School accounting calendar and close/lock controls. |
| `bank_reconciliation_matches` | School | Both statement transaction and journal line must belong to same school. |
| `bank_statement_imports` | School | School bank account and imported statement. |
| `bank_statement_transactions` | School | Child of school statement import. |
| `chart_of_accounts` | School | School chart; any future platform templates must be copied/versioned into each school rather than shared as mutable tenant data. |
| `fee_charge_adjustments` | School | Adjustment to a school fee charge; approval by school-authorised member. |
| `fee_charge_batches` | School | School fee batch, academic year/term and charging rules. |
| `fee_charges` | School | School pupil charge and batch; composite same-school relationship. |
| `financial_system_settings` | School | Current singleton must become one settings row per school. |
| `invoice_items` | School | Invoice and fee charge must belong to same school. |
| `invoices` | School | School pupil, number sequence and financial period. |
| `journal_entries` | School | School ledger and accounting period; preserve posting/reversal integrity. |
| `journal_lines` | School | Child of school journal entry and school chart account. |
| `payment_allocation_reversals` | School | Reversal inherits school from allocation/payment/charge. |
| `payment_allocations` | School | Payment and fee charge must belong to same school. |
| `payment_reversals` | School | Reversal inherits school from payment and authorisation. |
| `payments` | School | School receipt, guardian relationship, deposit account and numbering sequence. |
| `school_expenses` | School | School expenditure and school chart-of-account references. |
| `tuition_income_recognition_ledger` | School | School charge, calendar, confirmation and journal references. |
| `tuition_income_recognition_snapshots` | School | School charge, term, calendar and adjustment references. |

### 2.4 School-owned staff, communications, operations and audit

| Table | Target owner | Boundary / notes |
|---|---|---|
| `staff_profiles` | School-owned staff profile | One school-specific employment/profile record per school membership. Preserve profile IDs and redesign the current global UNIQUE(user_id) constraint and dependent FKs before allowing one Auth user to hold profiles at multiple schools. |
| `audit_logs` | School audit | Attribute existing school operational events to ABLA only where provenance is reliable. Create a separate platform audit stream for OWMEN GROUP provisioning, subscription and support actions; do not mix platform authority into school audit. |
| `live_desk_management_messages` | School | School-authored operational messages and audience. |
| `live_desk_system_messages` | School configuration | Despite the name, current school UI messages should be school-scoped; reserve platform announcements for a distinct platform table. |
| `school_announcements` | School | School publication, recipients and delivery. |
| `school_calendar_events` | School | School event and approval workflow. |

### 2.5 Private attendance and QR operations

| Table | Target owner | Boundary / notes |
|---|---|---|
| `abla_private.attendance_record_events` | School | Inherit school through attendance record; actor must have membership at that school. |
| `abla_private.attendance_records` | School | Pupil/day/station and staff references must all resolve to one school. |
| `abla_private.attendance_settings` | School | Replace current singleton with per-school settings. |
| `abla_private.attendance_station_operators` | School | Station and operator membership must share school. |
| `abla_private.attendance_stations` | School | Gate/station configuration per school. |
| `abla_private.class_master` | School | Legacy class catalogue; reconcile with `public.academic_classes` before migration; do not assume duplicate tables can be dropped. |
| `abla_private.class_teacher_assignments` | School | Legacy class assignment; reconcile with public academic assignments. |
| `abla_private.student_qr_credential_events` | School | Credential event inherits school from pupil/credential; immutable audit. |
| `abla_private.student_qr_credentials` | School | Pupil QR credential; token material remains private and encrypted. |

**Note:** The nine private tables are not exposed through the public schema. RLS is enabled but there are currently no policies. Preserve their private-schema posture; enforce access through carefully reviewed server-side functions and explicit school membership checks. Do not add broad client grants or policies.

### 2.6 Hybrid curriculum catalogue (2)

| Table | Target owner | Boundary / notes |
|---|---|---|
| `curriculum_frameworks` | Hybrid: platform reference and school-owned framework | Live data contains both the Ghana NaCCA Standards-Based Curriculum and an ABLA-specific Early Childhood Development Framework. Add explicit scope/ownership: centrally maintained jurisdiction frameworks may be shared read-only; school frameworks remain school-owned. |
| `curriculum_subjects` | Inherit framework scope | Subjects under a shared framework may be shared read-only; subjects under a school framework or school override remain school-owned. Enforce that each subject's framework and any class-subject offering resolve to the correct scope. |

## 3. Shared and platform-owned domains

The following are proposed control-plane domains; they are not tables in the current 70-table inventory.

### OWMEN GROUP platform-owned control plane
- Organisation registry and ownership hierarchy.
- School/tenant registry and lifecycle state.
- School memberships and role grants (membership rows are scoped to a school).
- Subscription plans, entitlements, billing accounts and licence status.
- Platform-level audit events, provisioning and support access records.
- Platform configuration, integration credentials and service operations.

### Shared reference catalogue candidates
- Currency, country, grading templates and standard class/subject templates should be versioned reference data, not shared mutable school settings.

## 4. Cross-cutting implementation requirements

1. Add school ownership only after the school registry and ABLA backfill strategy are approved.
2. For every child table, either add a direct `school_id` or prove the parent chain is enforced by composite foreign keys and every access path. Direct school IDs on high-risk finance, pupil, attendance and communication tables may improve query safety and auditability.
3. Introduce unique keys such as `(school_id, id)` and composite foreign keys so a child cannot reference a parent from another school.
4. School membership must be derived from authenticated identity and active database membership, never from user-editable metadata or an unvalidated browser value.
5. A user may be a staff member, guardian or platform operator in different contexts. Roles are scoped; platform operator privileges must not silently grant school-level access.
6. Audit records must capture actor, school, action, target, timestamp and correlation/reference ID. Keep platform audit distinct from school audit.
7. Review every RLS policy, view, SECURITY DEFINER function, trigger, RPC, Edge Function, Storage policy and background worker. Tenant isolation cannot be achieved by adding columns alone.
8. Preserve all ABLA identifiers, pupil/guardian links, financial references, receipt/invoice numbers and audit history during backfill.
9. Keep private attendance/QR tables private. QR tokens and encryption material must never be exposed to clients or copied between schools.
10. School-scoped number sequences, settings, calendars, fee structures, currency and grading rules must not leak across tenants.

## 5. Ambiguities requiring code-level review before migration

- `guardians` currently combines identity and contact data; determine whether contact details need school-specific snapshots or a separate school-guardian profile.
- `staff_profiles` currently has one role per profile and references one auth user; decide whether to retain one profile per school membership or split global staff identity from school profile.
- Legacy private attendance class tables coexist with public academic class/assignment tables; identify active code paths and data before choosing canonical sources.
- `financial_system_settings` and `abla_private.attendance_settings` are singleton-shaped and require per-school conversion.
- Finance and accounting child tables often reach ownership through multiple FK hops; enforce same-school composite relationships and test reversals, posting and reconciliation.
- Notification delivery and queue workers must carry explicit tenant context, not infer it from a global guardian or staff identity.
- The existing `audit_logs` table has no school column; define how historical events are attributed without inventing provenance.

## 6. Acceptance gates

A second synthetic school must be tested before commercial launch:

- School A staff cannot read, alter or export School B pupils, guardians, staff, attendance, lesson plans, reports, announcements or files.
- A guardian linked to pupils at two schools can see only the pupils and messages for the selected authorised school context.
- A staff user with memberships at two schools receives only the role permissions granted in the active school.
- Fee charges, invoices, payments, allocations, reversals, journals, bank imports and reports cannot cross school boundaries.
- Number sequences and singleton settings are isolated per school.
- Attendance stations, QR credentials, QR events and storage objects cannot be reused or accessed across schools.
- Background jobs, SECURITY DEFINER functions, views and Edge Functions enforce the same tenant boundary.
- Platform support actions are separately authorised, time-bounded, audited and do not become ordinary school membership.

## 7. Verification snapshot and limitations

The read-only catalogue query returned 70 base tables: 61 in `public` and 9 in `abla_private`. It included each table's columns, RLS-enabled flag, policy count and foreign-key targets. The current schema has no `school_id` or `tenant_id` columns.

This document is a first-pass ownership map based on the live catalogue. It does not claim that every ownership choice is final, and it does not yet replace the complete catalogue export of policy expressions, routine bodies, triggers, grants and indexes. Code-path review and a second-school threat-model review remain mandatory before migration design is approved.

**No live schema, data, policies, functions, storage objects or user accounts were changed in producing this document.**


### 7.1 Ownership refinement from live identity and curriculum review

The 2026-12-25 review of live definitions and reference rows resolves four of the six initial `needs_review` classifications:
- `staff_profiles` is a school-owned employment/profile record; the Auth identity remains global. The current unique `user_id` constraint and its dependent FKs must be migrated together.
- `guardians` is a school-owned contact/profile record; a global person identity may link to different school-specific guardian profiles.
- `guardian_accounts` is a school-scoped link between Auth identity and guardian profile, not a global guardian permission.
- `audit_logs` is school operational audit; OWMEN GROUP platform actions require a separate platform audit stream.

The two curriculum tables remain hybrid/unresolved rather than wholly shared: live data includes one Ghana NaCCA framework and one ABLA-specific ECD framework, with 31 subjects across subject, learning-area and developmental-area types. Ownership of each subject should inherit from its framework. This avoids incorrectly treating ABLA's custom ECD content as global shared reference data.
