# ABLA 360 Tenant Migration Dependency and Rollout Roadmap

**Status:** Implementation planning only; not an executable migration.
**Prepared:** 2026-12-28
**Evidence:** Live read-only PostgreSQL foreign-key catalogue for `public` and `abla_private`, 70-table baseline, plus the existing tenant ownership and domain reviews.
**Production changes:** None.

## 1. Release decision

The current database is a single-school baseline. All 70 base tables have RLS enabled, but none of the 118 policies has an explicit school/tenant predicate. No organisation, school registry or school-membership control-plane tables exist. The migration-history reconciliation is incomplete, so no production DDL should be authored or applied until the authoritative migration sources and deployment process are reconciled.

The roadmap below deliberately preserves existing row IDs, financial history, Auth identities, guardian relationships, attendance records, QR credentials, audit history and object references.

## 2. Dependency rules from the live foreign-key graph

The live FK graph confirms these parent-before-child relationships:

| Parent / anchor | Existing dependent records | Migration implication |
|---|---|---|
| `auth.users` | staff profiles, guardian accounts, audit actors, creators/approvers across academic, finance, communications and calendar | Keep Auth identity global. Do not make Auth users school-owned. Add school memberships and retain actor provenance. |
| `platform_organisations` → `schools` (new) | all school-owned domains | Create the organisation and ABLA school anchor before backfilling any school-owned table. |
| `staff_profiles` | academic teacher assignments, lesson plans/reviews, combined sessions, private attendance records/events, station operators, QR audit actors | Preserve profile IDs and current unique `user_id` until every referencing FK and caller has been migrated. Membership/role authority must be introduced before switching role checks. |
| `guardians` | guardian accounts, student links, payments, announcements, message threads, consent/preferences and notification deliveries | Establish school-scoped guardian profiles/accounts before adding same-school constraints to parent and communications records. |
| `academic_classes` | students, class subjects, teacher assignments, report cards, timetables, combined timetable membership and lesson plans | Backfill classes before pupils and all class-dependent academic rows; class identity becomes school-scoped. |
| `academic_terms` | assessment configs, results, report cards, accounting periods, calendar days, timetable, lesson plans, tuition recognition | Create/backfill school terms before every academic, calendar and finance period reference; replace global current-term mutation with per-school selection. |
| `curriculum_frameworks` → `curriculum_subjects` | class subjects → teacher assignments, timetable entries and lesson plans | Resolve global reference vs school-owned curriculum before adding school ownership. Keep NaCCA reference data distinct from ABLA ECD content. |
| `students` | student-guardian links, fees, invoices, results, report cards, private attendance and QR credentials | Backfill pupils and validate admission-number uniqueness before financial, academic, attendance or parent-link children. |
| `school_calendar_days` | confirmations, private attendance and tuition recognition | Calendar ownership must be established before attendance and daily tuition recognition. |
| `school_timetable_periods`, `class_timetables`, `class_subjects`, assignments | timetable entries, combined sessions/classes and lesson plans | Scope every parent and child in one school before enabling timetable/lesson-plan writes. |
| `fee_charge_batches` → `fee_charges` | adjustments, invoice items, payment allocations and tuition recognition | Scope student and fee charge before invoice/payment allocations. Preserve charge IDs and adjustment history. |
| `invoices` / `payments` | invoice items, allocations, reversals, accounting event processing | Scope invoice/payment and referenced student/guardian/charge consistently before changing allocation or accounting logic. |
| `accounting_years` → `accounting_periods` → `journal_entries` → `journal_lines` | accounting queue, reversals, bank reconciliation, tuition recognition | Establish school ownership at the accounting-year root and propagate through every ledger child. Preserve posting, reversal and reconciliation history. |
| `school_announcements` / `parent_message_threads` | recipients, reads, deliveries/attempts, messages and message reads | Add school ownership to parent records first; queue/attempt/read/message children inherit and validate the same school. |
| `abla_private.attendance_stations` / `students` / `school_calendar_days` | attendance records/events, station operators and QR credentials | Private attendance migration follows staff, pupil and calendar anchors; preserve private schema and existing QR encryption/hash design. |

The graph contains several high-fan-out anchors. A tenant migration must not treat the 70 tables as independent columns to be updated in one bulk operation.

## 3. Recommended implementation batches

### Batch 0 — Source and baseline lock (no production DDL)

1. Reconcile the 37 live migration-history entries against the 21 SQL files currently on main; recover authoritative source for unmatched entries.
2. Produce a canonical schema snapshot: tables, columns, PK/unique/FK constraints, indexes, RLS policies, grants, views, triggers, routines, Storage policies and Edge Function callers.
3. Freeze a signed-off 70-table ownership manifest and mark each table school-owned, platform-owned, global-reference or hybrid.
4. Capture safe row counts and orphan/duplicate diagnostics by table without exporting personal or sensitive content.
5. Confirm encrypted database and Storage backup artefacts, expiry/retention and restore evidence before any schema change.
6. Build a disposable Supabase test environment and seed only synthetic School A, School A2 and School B data.

**Exit gate:** source history and baseline are reproducible; no unresolved ownership classification for a table in the first migration batch.

### Batch 1 — Control plane

Create, in order:
1. `platform_organisations`
2. `schools`
3. controlled platform capability catalogue and `platform_memberships`
4. `school_memberships`
5. `school_membership_roles`
6. school capability mapping and audit events
7. subscription/entitlement records only after access lifecycle rules are specified

Seed one organisation and one ABLA school in the isolated test environment first. Do not activate subscription enforcement.

**Exit gate:** constraints enforce organisation-to-school ownership, one valid ABLA school anchor, and membership lifecycle checks; synthetic users cannot self-assign memberships or roles.

### Batch 2 — Staff identity and roles

1. Add school ownership to staff employment/profile records using additive nullable columns.
2. Backfill each existing staff profile to ABLA and create a corresponding school membership/role grant.
3. Preserve `staff_profiles.id`, `staff_profiles.user_id` and all current referencing FKs.
4. Introduce membership-aware authorization helpers alongside the legacy helper; compare decisions in tests.
5. Migrate staff-management, attendance, academic, finance, timetable, announcement and lesson-plan RPC/Edge callers.
6. Only after every reference is migrated, consider removing global unique/role assumptions in a separate later migration.

**Exit gate:** existing staff retain exactly their current ABLA permissions; School A users cannot access School B; one Auth user can have independent roles at two schools.

### Batch 3 — Guardian identity and family links

1. Add school ownership to guardian profiles and school-specific guardian-account links.
2. Backfill guardians and accounts to ABLA without changing Auth user IDs.
3. Rework uniqueness that currently assumes one guardian profile/account globally.
4. Add school-aware student-guardian relationships and composite same-school FKs.
5. Migrate parent portal, payment allocation, invoices, announcements, messaging and notification consent RPCs.
6. Test shared parent Auth identities across two schools.

**Exit gate:** no guardian can reach a pupil, invoice, payment, message or announcement from another school unless a separately designed and explicitly authorised cross-school family view is used.

### Batch 4 — School, class, term and curriculum foundations

1. Scope `academic_classes` and `academic_terms`; backfill ABLA classes/term.
2. Scope calendar days/events and timetable periods.
3. Classify curriculum frameworks/subjects: versioned platform reference vs school-owned framework; preserve ABLA ECD ownership.
4. Scope class subjects and class/subject teacher assignments.
5. Replace global current-term state with per-school current-term rules.
6. Add composite FKs and school-scoped unique business keys.

**Exit gate:** identical class names and term labels in two schools cannot collide or cross-link.

### Batch 5 — Pupil, academic and teaching records

1. Add school ownership to `students`; backfill existing pupil IDs to ABLA.
2. Validate admission-number uniqueness within each school.
3. Scope assessment configuration, subject results and report-card details.
4. Scope lesson plans, reviews, timetables, combined sessions and teaching confirmations.
5. Update subject positions, report-card cohort calculations and offline teaching sync to require the intended active school.
6. Preserve existing marks, approval state, report-card content and authorship.

**Exit gate:** cross-school pupil/mark/report reads and writes fail; positions and summaries only aggregate the same school's cohort.

### Batch 6 — Finance and accounting

1. Scope fee-charge batches and fee charges after pupil and term anchors are ready.
2. Scope invoices and invoice items; validate student/charge same-school links.
3. Scope payments, payment allocations, reversals and guardian payer relationships.
4. Scope chart of accounts, expenses, accounting years/periods, journal entries/lines, bank imports/matches, accounting event queues and tuition recognition.
5. Add school-scoped invoice/reference numbers and idempotency keys.
6. Reconcile opening balances and historical journals per school; preserve all reversal and posting audit trails.

**Exit gate:** synthetic cross-school payment, allocation, invoice and journal attempts are rejected; ABLA totals and historical balances reconcile exactly before release.

### Batch 7 — Attendance, QR, communications, Storage and audit

1. Scope calendar confirmations and private attendance settings.
2. Scope attendance stations, station operators, QR credentials, records and events.
3. Scope announcements, recipients, readership, notification deliveries/attempts, message threads/messages/reads and guardian consent/preferences.
4. Scope audit events and Live Desk management messages.
5. Keep `student-photos` private; validate object ownership against the pupil's school before every list, read, upload, overwrite, delete or signed-URL operation.
6. Migrate Edge Functions and any delivery worker to carry immutable school attribution.

**Exit gate:** negative tests cover cross-school QR attendance, photos, announcement broadcast, message threads, notification retries and audit queries.

### Batch 8 — RLS, RPC, views, triggers and app cutover

1. Add school-aware composite constraints before relying on application filters.
2. Add table-specific RLS policies with INSERT/UPDATE old-row and new-row ownership checks.
3. Review SECURITY DEFINER routines one-by-one; keep fixed empty search paths and explicit grants; do not blanket-revoke or blanket-grant.
4. Update security-invoker views, triggers, Edge Functions and every direct Data API caller.
5. Add server-derived active-school context; client school ID remains a selector only.
6. Run advisors, policy coverage checks, function ACL checks, query-plan/index checks and the full negative two-school suite.
7. Run ABLA functional regression and reconcile pupil, guardian, attendance, marks, fees, payments, invoices, journals and Storage counts.

**Exit gate:** zero cross-school reads/writes in all test surfaces; ABLA regression has no unexplained count or balance differences; backup and rollback rehearsal passed.

### Batch 9 — Controlled second-school pilot

1. Create a synthetic tenant first; then onboard one approved pilot school only after all exit gates pass.
2. Verify separate organisation, school, staff, guardians, classes, terms, fees, currency, calendar and branding.
3. Test role changes, staff suspension, guardian access revocation and school suspension.
4. Monitor audit events, denied cross-tenant requests, queue attribution, storage access and financial reconciliation.
5. Do not onboard additional schools until the pilot review is signed off.

## 4. Cross-cutting migration mechanics

- **Expand, migrate, contract:** add nullable fields and new constraints first; dual-write/compare; backfill in bounded batches; validate; then enforce NOT NULL and remove legacy paths only in later releases.
- **Stable IDs:** preserve every existing UUID and business record ID. Never recreate pupils, guardians, staff, payments or journals to make tenant migration easier.
- **Composite references:** for every same-school relationship, create a unique parent key such as `(school_id, id)` and child FK such as `(school_id, student_id)`. Validate parent and child school IDs are equal.
- **Idempotent backfill:** update only rows whose school attribution is null; assert expected row counts; record a checkpoint; make retries safe.
- **Write-path freeze:** before backfill, either pause the affected write path briefly or deploy compatible dual-write logic; do not allow rows to be created without school attribution during transition.
- **No unsafe inference:** do not infer school from role, class name, phone number, admission number, URL, local storage or JWT user metadata.
- **Queues:** stamp immutable school attribution at enqueue time; validate against source row on processing and callback; maintain idempotency.
- **Storage:** object path prefix is not an authorisation proof; verify the referenced pupil and school.
- **Rollback:** prefer forward-fix after validated backfill. Keep old columns/helpers during a defined compatibility window. A rollback must not discard newly written school ownership or financial history.
- **Observability:** log school ID, actor membership ID, capability, target record, request ID and denial reason without logging pupil details or secrets.

## 5. Mandatory pre-migration diagnostics

Run in the isolated environment first, then as read-only production checks:
- orphan checks for every existing FK and every proposed composite FK;
- duplicate checks for school-scoped admission numbers, invoice numbers, accounting codes, station codes and membership roles;
- row counts by ownership domain before and after backfill;
- every student/guardian relationship resolves to one school;
- every payment payer and allocation resolves to the same school as its pupil/charge;
- every result/report/timetable/lesson-plan chain resolves to one school;
- every attendance/QR record resolves to one school, station and calendar;
- every announcement/message/delivery/consent chain resolves to one school;
- every Storage object maps to a pupil in the same school;
- no policy or routine allows a caller to choose an arbitrary school ID.

## 6. Known hard blockers and decisions

1. **Migration source reconciliation:** live migration history is not fully represented by repository SQL files. This is a blocker to executable production migrations.
2. **Staff profile uniqueness:** `staff_profiles.user_id` is currently unique and directly referenced by several private attendance/class-teacher FKs. Do not drop it in the first phase.
3. **Guardian account uniqueness:** current unique assumptions on guardian and Auth user do not support a straightforward many-school guardian model. Decide whether one guardian profile per school is required and how one Auth identity links to multiple school profiles.
4. **Curriculum hybrid ownership:** NaCCA reference data and ABLA ECD framework need distinct ownership/versioning.
5. **Global current term:** current-term selection must become school-specific before more than one school is active.
6. **Finance attribution:** no school keys exist on students, fees, payments, invoices, accounts or journals. Financial isolation must be treated as a coordinated domain migration, not a superficial column addition.
7. **External notifications:** identify and migrate every provider delivery worker, callback and scheduled job before enabling multi-school messaging.
8. **Storage signed URLs:** locate every URL issuance/download caller and ensure school membership is checked before issuing URLs.


## 8. Trigger and automated-side-effect register

A live read-only trigger catalogue returned 95 distinct triggers across 41 tables: 93 public-schema triggers across 40 tables and 2 private attendance-event immutability triggers on 1 table. This matters because school attribution must be propagated through trigger side effects, not just direct application writes.

Critical trigger groups to include in the migration and regression plan:

- **Financial audit and immutability:** financial audit triggers on payments, allocations, reversals, expenses, accounting years/periods, bank imports/matches and chart-of-account changes; protection triggers prevent edits/deletes to posted financial records. Preserve these controls and add trusted school attribution to their audit output.
- **Accounting event capture:** payment, payment allocation, reversal and expense inserts enqueue accounting events. The event capture and queue worker must inherit and verify the same immutable school as the source transaction.
- **Tuition recognition:** calendar confirmation updates create tuition recognition snapshots; ledger/snapshot protection triggers preserve history. The recognition routines and all source links must be same-school before multi-school activation.
- **Academic register auditing:** class, subject, teacher assignment, timetable, curriculum and related changes emit audit records. Add school identity from the validated source row and do not accept a client-supplied school ID as audit authority.
- **Timetable integrity:** class timetable entries, periods, combined sessions and memberships have conflict/overlap/publication validation triggers. These validators must compare school IDs before checking time conflicts, otherwise identical classes/periods across schools may collide or cross-link.
- **Calendar validation:** calendar day/event and confirmation validators and audit triggers must scope term, date and confirmation uniqueness to the same school.
- **Attendance and QR:** pupil withdrawal automatically revokes QR credentials; attendance event rows are protected against update/delete. The withdrawal trigger must revoke only credentials for that pupil in that school, and immutable event history must retain school attribution.
- **Lesson-plan workflow:** submission/review triggers and validation routines must ensure author, reviewer, class, subject, timetable, term and plan belong to one school.
- **Generic updated-at triggers:** these are not tenant security controls; retain them but do not count them as school isolation.

Before a migration batch is released, enumerate triggers attached to every table in that batch, inspect each trigger function body, and add negative cross-school tests for all cross-table lookups and side effects. The catalogue count is not a substitute for reviewing trigger function definitions.

## 9. Explicit non-claims

This roadmap does not prove tenant isolation, authorise a production schema change, certify every routine or edge worker, or approve a second-school launch. It is a dependency-ordered implementation plan based on the live FK catalogue and previously documented reviews.

**Current release status remains:** `BASELINE_CONFIRMED_SINGLE_SCHOOL_NOT_TENANT_READY`.
