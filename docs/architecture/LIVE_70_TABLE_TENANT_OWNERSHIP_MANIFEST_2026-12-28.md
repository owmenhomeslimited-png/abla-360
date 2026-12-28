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
- Inventory all 110 SECURITY DEFINER routines and identify each exposed caller and school-ownership path; the existing routine review is a first-pass review, not final line-by-line approval.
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


## 7A. First-pass SECURITY DEFINER scope triage (read-only)

A follow-up live catalogue query on 2026-12-28 reconciled the earlier count by schema and executable role:
- `public`: 108 SECURITY DEFINER functions, 75 executable by `authenticated`;
- `abla_private`: 2 SECURITY DEFINER functions, 1 executable by `authenticated`;
- total: 110 SECURITY DEFINER functions, 76 executable by `authenticated`, 0 executable by `anon`;
- all 110 have an explicit empty `search_path` setting in `pg_proc.proconfig`.

A source-text triage of the 76 authenticated-executable routines found overlapping domain references (counts are not additive):
- 40 reference pupil/guardian identity or relationship objects;
- 21 reference finance/accounting objects;
- 28 reference attendance/QR/calendar objects;
- 13 reference academic/timetable objects;
- 17 reference announcements/parent communications/notification objects;
- 0 contain an explicit `school_id`, `tenant_id`, school-membership or tenant-helper marker in their function source.

This is a lexical triage, not proof of runtime behaviour: it can miss dynamic SQL, indirect calls, views and helper-function behaviour, and can count a function in more than one domain. The absence of a tenant marker is expected in the current single-school schema and is not by itself evidence of an exploitable cross-school path today. It does mean these routines cannot be considered tenant-ready without explicit same-school checks after the control plane is introduced.

### High-priority routine families identified for line-by-line review

- **Parent portal:** `parent_portal_my_children`, `parent_portal_family_financial_summary`, `parent_portal_my_invoices`, `parent_portal_my_receipts`, `parent_portal_my_announcements`, `parent_portal_my_message_threads`, `parent_portal_my_messages`, `parent_portal_send_message`, `parent_portal_mark_announcement_read`, notification preference/consent routines. These commonly derive access from `guardian_accounts` and `student_guardians`; future checks must also validate school-scoped guardian profile, pupil link, finance and communication ownership.
- **Pupil/guardian registration and linking:** `staff_save_student_registration`, `staff_save_student_registration_two_parents`, `staff_link_guardian_to_student`, `link_parent_account`. The school context must be derived from an authorised membership and validated for every supplied pupil/guardian/account identifier.
- **Finance and accounting:** invoice creation, fee-batch creation, payment correction/reversal, journal posting/reversal and all `process_accounting_*` workers. School attribution must be immutable through queue, source, journal and reversal chains; preserve idempotency and ledger history.
- **Attendance and QR:** manual/QR check-in/out, station operator assignment, QR credential read/write/revoke, attendance summaries and dashboard/report routines. Staff, pupil, station, calendar day, credential and attendance row must all resolve to one school.
- **Academic and timetable:** `can_view_class_timetable`, `can_view_class_timetable_entry`, `can_view_combined_class_session` and related class/teacher assignment routines. The timetable, class, assignment and staff membership must share the same school.
- **Announcements and parent communications:** staff portal announcement, readership, inbox, message and notification queue routines. Announcement, guardian, recipient, consent and delivery rows must remain school-scoped.

### Verified examples from function definitions

- `parent_portal_my_children` joins active `guardian_accounts` to `student_guardians` and `students` by guardian identity; no school predicate exists in the current source.
- `parent_portal_my_invoices` filters invoice rows by the guardian-to-student link; the future invoice and student school keys must be proven equal.
- `staff_report_card_attendance_summary_v1` checks an active proprietor/administrator profile and an active pupil, then reads the term calendar and attendance records; it does not currently validate that the caller's school membership owns the pupil and term.
- `create_abla_invoice` checks a global staff role and verifies selected fee charges match the supplied pupil/year/term, but the current routine has no school ownership check. Future implementation must validate pupil, charges, invoice and finance actor against one school.

No function was modified, revoked or deployed. No live records were read or changed. The full 76-function caller/body/call-site review remains open; the parent/guardian definitions above are a first domain pass, not a security approval.


## 7B. Parent/guardian routine definition review — first domain pass

The following parent-facing SECURITY DEFINER definitions were read directly from the live PostgreSQL catalogue on 2026-12-28. The review is limited to function source; no calls were executed and no guardian, pupil, message or payment rows were read.

| Routine | Current access logic observed | Required tenant control |
|---|---|---|
| `parent_portal_my_children()` | Resolves active `guardian_accounts` for `auth.uid()`, joins `student_guardians` to `students`; returns pupil identity, class, status and date of birth. | Validate the active school-specific guardian account and same-school guardian/pupil relationship. |
| `parent_portal_family_financial_summary()` | Uses the same guardian-to-pupil join and reads `student_financial_balances` by pupil ID. | Verify school equality across guardian, pupil and every balance/charge/payment source; review the view definition and security mode. |
| `parent_portal_my_invoices()` | Reads `invoice_financial_details` for pupils linked to the active guardian account. | Invoice, invoice items, pupil, term and all charge/payment allocations must resolve to the same school; review the underlying view and its joins. |
| `parent_portal_my_receipts()` | Selects payments linked to the active guardian account; allocation details join payment allocations → fee charges → pupils and require a guardian link; refund history is aggregated by payment. | Enforce same-school ownership for payment, guardian, allocation, charge, pupil and reversal rows; ensure one payment cannot aggregate cross-school allocations. |
| `parent_portal_my_announcements()` | Returns published announcements where audience is `all_parents` or a recipient row exists for the guardian. | The `all_parents` branch must be scoped to the guardian's active school; recipient, announcement and read rows must share that school. |
| `parent_portal_mark_announcement_read(uuid)` | Checks published/audience-or-recipient access, then inserts a guardian read receipt. | Check announcement and recipient school against the active guardian membership before both read and write. |
| `parent_portal_my_message_threads()` | Selects threads by guardian ID and account user ID; reads latest message and unread count by thread. | Thread, message, read receipt, guardian and school-specific staff membership must share one school. |
| `parent_portal_my_messages(uuid)` | Checks the requested thread belongs to the active guardian, writes read receipts, and returns all messages in the thread. Staff display name is resolved by global `staff_profiles.user_id`. | Validate thread school and every message/read row; resolve sender display identity within that school rather than a global staff profile. |
| `parent_portal_send_message(uuid,text)` | Checks active guardian and open thread ownership, then inserts a message and updates the thread. | Revalidate school membership and thread ownership on the write path; preserve school attribution in message and notification side effects. |
| `parent_portal_my_notification_preferences()` | Reads preferences through the active guardian account. | Preferences must be keyed by school-specific guardian profile or otherwise have explicit school scope. |
| `parent_portal_set_notification_consent(text,bool)` | Requires exactly one active guardian account for the Auth user, then upserts guardian preferences and records consent. | This single-account assumption conflicts with the target model where one Auth identity may have separate guardian profiles in multiple schools. Consent must be school/account-specific and unambiguous; never apply one school's consent to another. |

### Family linking and pupil registration routines

The following staff routines were also inspected:

- `link_parent_account(p_guardian_id,p_user_id)`: requires a signed-in proprietor/administrator and a verified target Auth account, then inserts a guardian-account link. It does not derive a school membership or prove that the selected guardian profile belongs to the caller's school.
- `staff_link_guardian_to_student(...)`: checks a global proprietor/administrator role, locks an active pupil, accepts an existing guardian ID or creates a guardian, and writes the pupil-guardian link. The selected pupil and guardian are not compared against a school membership.
- `staff_save_student_registration(...)` and `staff_save_student_registration_two_parents(...)`: use global proprietor/administrator authorisation and insert/update pupils and guardian relationships by supplied IDs. Updates and selected existing guardian lookups do not include school ownership predicates.

These routines have appropriate single-school role and input checks for their current operating model, but those checks are insufficient for a multi-school product. Future implementation must derive the active school from a validated server-side membership, verify every supplied UUID belongs to that school, and enforce same-school composite foreign keys. Do not trust a client-provided school ID as proof of authority.

### Parent-domain review conclusions

1. The parent portal relies on a global Auth-user → guardian-account → guardian-profile → pupil-link chain. The future model must support one Auth identity with separate school-specific guardian profiles without merging access or consent.
2. The `all_parents` announcement audience is currently global because the current schema has one school. It must become school-local, not platform-wide.
3. Parent financial views and receipt aggregation are security-critical dependencies. Reviewing the wrapper routines is not enough; the underlying views and every source/child relationship must be included in the same-school proof.
4. Message-thread ownership is checked against guardian ID, which is useful within the current single-school model, but does not establish school scope. Staff sender-name lookup is also currently global by Auth user ID.
5. Parent portal functions reviewed above are not all parent-related routines in the catalogue. Notification delivery workers, announcement fan-out, guardian account lifecycle, storage/document access and indirect helper calls remain to be reviewed.

**Caller mapping limitation:** the repository's GitHub code-search connector did not return indexed matches for the exact routine names during this pass. Therefore, this document does not claim to have verified every browser/module caller or Edge Function caller. A repository-wide checkout/text search and Edge Function call-site inventory remain required before any function is changed.


## 7C. Finance/accounting routine definition review — first domain pass

A read-only live source scan on 2026-12-28 identified authenticated-executable SECURITY DEFINER routines referencing fee charges, invoices, payments, payment allocations, journals, accounting queues, expenses or tuition recognition. The scan is lexical and overlapping; it is not a complete list of every finance routine or an execution test. The inspected definitions below all use the current global staff-role model and contain no explicit tenant/school marker.

### Transaction and source-record routines

- `create_fee_charge_batch(...)`: requires signed-in staff and a global proprietor/administrator/finance role; validates active academic year/term and requested target selection. Future implementation must constrain the target pupils, class, academic term and created batch/charges to one authorised school, and ensure selected pupil IDs cannot cross school boundaries.
- `create_abla_invoice(...)`: requires a global proprietor/administrator/finance role, validates pupil and fee-charge selection and locks selected charges. The routine must verify the pupil, every charge, term, invoice and generated invoice items all belong to the same school; school-specific invoice numbering must be enforced by a database constraint.
- `record_fee_charge_adjustment(...)`: authorises global proprietor/administrator and locks a charge before recording an adjustment. It must validate the charge's school against the actor's active membership and preserve the charge/adjustment same-school relationship.
- `process_payment_correction(...)`: authorises global proprietor/administrator, locks the payment and checks the selected allocation belongs to that payment before inserting allocation/payment reversal records. It must additionally verify payment, allocation, fee charge, pupil, guardian, reversal and accounting queue attribution all resolve to one school. Preserve the existing reversal and audit history; do not rewrite or delete financial records.
- `payment_reversal_total(uuid)`: authorises global proprietor/administrator/finance and aggregates reversals by payment ID. The payment and all reversal rows must be constrained to the caller's school.
- `post_journal_entry(uuid)`: authorises through `has_staff_role()` (the body does not call `auth.uid()` directly), locks a draft journal and posts it. The helper must be verified to derive the active identity, and the journal, lines, accounting year/period and accounts must all be same-school. A global journal UUID must never be sufficient authority.
- `reverse_posted_journal(...)`: uses a global leadership role check and validates the original posted journal and reversal period. Original journal, reversal journal, lines, period, year and chart-of-account rows must be constrained to the same school; retain one-reversal and balanced-ledger invariants.

### Queue workers and batch operations — highest priority

The following authenticated-executable worker routines select pending/failed records from the shared `accounting_event_queue` and process source records by IDs. The inspected source uses global staff-role checks and no school membership predicate:

- `process_accounting_fee_charges(limit)`
- `process_accounting_fee_adjustments(limit)`
- `process_accounting_payment_allocations(limit)`
- `process_accounting_allocation_reversals(limit)`
- `process_accounting_payment_receipts(limit)`
- `process_accounting_payment_reversals(limit)`
- `process_accounting_school_expenses(limit)`
- `recover_stale_accounting_events(limit)`
- `process_tuition_income_recognition_batch(limit)`, which selects recognition snapshots and invokes the snapshot processor
- `process_tuition_income_recognition_snapshot(snapshot_id)`

**Tenant risk:** once records from multiple schools share these tables, a staff member authorised in one school could invoke a batch routine that selects or processes queue items/snapshots belonging to other schools unless the worker derives and filters a validated school context. Queue rows need immutable school attribution, source-record school consistency checks at processing time, and school-scoped locking/retry/recovery. A batch routine must never process the entire global queue merely because the caller has a finance role in one school. The same rule applies to tuition recognition snapshots and their ledger/journal outputs.

### Global singleton assumptions

- `activate_financial_commencement_date(date,text)` locks and updates the singleton `financial_system_settings` row and checks whether any journal exists before allowing a date change. A single global financial commencement date/settings row cannot represent independent schools. Convert it to school-scoped settings with one active row per school and validate all related journals against that school; do not change the live singleton as part of this review.
- Other finance routines use global accounting years, periods and chart-of-account lookups. These reference records must become school-owned or explicitly platform-managed by a documented ownership rule; do not assume global accounts/periods are safe for each school's ledger.

### Finance release constraints

1. Derive school scope from a validated staff membership, not from a supplied pupil/payment/journal UUID or client parameter.
2. Carry immutable `school_id` through fee batch → charge → invoice item/invoice → payment/allocation/reversal → queue event → journal/ledger chains.
3. Enforce same-school composite foreign keys for every parent/child financial relationship after backfill validation.
4. Partition worker selection, retries, stale-event recovery, idempotency keys and uniqueness by school while retaining concurrency locks and replay safety.
5. Preserve the existing test/demo safeguards, reversal history, accounting period controls, balanced-journal rules and audit records.
6. Review all underlying triggers, queue-enqueue functions, journal-posting helpers and views before approving any tenant migration.

No finance routine was invoked, changed, revoked or deployed. This is a source-definition risk review only; no financial rows or balances were read.


## 7D. Attendance, QR and timetable routine review — first domain pass

The live SECURITY DEFINER definitions and the deployed-source repository version of `supabase/functions/attendance-qr/index.ts` were inspected read-only on 2026-12-28. No attendance operation, QR action or credential retrieval was invoked.

### Attendance writes and roster reads

- `staff_attendance_check_in_manual(...)` and `staff_attendance_check_in_manual_gate_v1(...)` authenticate the caller and check an active global staff profile/role. They resolve the pupil by ID and the school calendar day by ID/date, then use the singleton `abla_private.attendance_settings` row and write attendance plus event history. The gate variant also checks an active station and operator assignment. None proves that pupil, calendar day, station, operator and settings belong to the same school.
- `staff_attendance_check_in_qr(...)` resolves a pupil by the credential hash, checks active enrolment, validates a station operator and today's instructional calendar day, then writes attendance. The credential-to-pupil link is checked, but the function does not establish a common school for pupil, credential, station, operator, calendar day or attendance record.
- `staff_class_attendance_roster_v1()` checks that the caller has an active staff profile and an effective class assignment, then joins operational class names to active pupils and attendance rows. The roster is class-name based, not school-membership based; identical class labels in different schools must never merge rosters.
- `staff_report_card_attendance_summary_v1(student_id, academic_term_id)` verifies global proprietor/administrator role, active pupil and term existence, then counts instructional calendar days and the pupil's attendance. It does not prove the pupil, term, calendar days and attendance records have the same school.
- Classroom attendance confirmation also uses active staff/class assignment and pupil/class-name matching. The future check must validate the assignment, pupil, attendance record and calendar day against the same school.

### QR credential lifecycle and station administration

The following database routines use global leadership authorisation and pupil IDs, without school-membership validation:

- `staff_get_student_qr_credential_ciphertext(student_id)`
- `staff_store_student_qr_credential(student_id, token_hash, encrypted_token, nonce)`
- `staff_replace_student_qr_credential_encrypted(...)`
- `staff_revoke_student_qr_credential(student_id, reason)`
- `staff_register_attendance_station(station_name, assigned_staff_user_id)`
- `staff_update_attendance_settings(start_time, grace_minutes, end_time)`

The credential routines correctly constrain operations to the selected pupil and active credential state, but the caller's authority is currently global. In the target model, each credential, pupil, station, station operator, event and staff membership must be owned by the same school. QR token hashes/ciphertext must remain private; do not broaden direct table access when adding tenant support. Attendance settings and station configuration must become school-scoped rather than singleton/global.

### Attendance QR Edge Function source review

The repository's current `attendance-qr/index.ts` has several positive security controls:

- validates the caller JWT using `auth.getUser()` and forwards that JWT to Supabase;
- does not use a service-role key;
- requires active proprietor/administrator role before QR credential actions;
- uses SHA-256 token hashes and AES-256-GCM ciphertext with a server-side encryption secret;
- validates UUIDs, action names, payload reasons and active pupil status;
- limits bulk issuance/reprint to 250 active pupils and returns generic error messages for sensitive failures.

**Tenant gap:** the Edge Function fetches the caller's single global `staff_profiles` row and performs student lookups/bulk queries without an active-school membership context. Its RPC calls inherit the global role checks described above. When multi-school support is introduced, every single-pupil and bulk operation must derive the school from a validated membership; bulk queries must be explicitly filtered by that school, and every credential RPC must independently enforce it. The function must not accept a client-supplied school ID as authority. Continue forwarding the user JWT and do not introduce service-role access as a shortcut.

### Timetable permission helpers

- `can_view_class_timetable(timetable_id)` checks published status and whether the current global staff profile has an active class-teacher or subject-teacher assignment.
- `can_view_class_timetable_entry(entry_id)` checks published timetable status and active teacher assignment.
- `can_view_combined_class_session(session_id)` permits global proprietor/administrator or assigned staff/primary class teacher.

These are useful assignment checks but currently compare class, timetable and staff IDs without school ownership. The future permission decision must additionally validate that timetable, class, assignment, staff membership, combined-session class links and all entries belong to one active school. A matching class label or a globally unique staff profile must not grant cross-school access.

### Required isolation tests for this domain

1. Staff A cannot manually check in a School B pupil or use a School B calendar day, station, settings or operator assignment.
2. A School A QR token cannot be used at a School B gate; a School B credential cannot be read, reprinted, replaced or revoked by School A leadership.
3. Bulk issue/reprint returns only pupils and credentials belonging to the caller's selected school.
4. Teacher A's roster and classroom confirmation contain only School A pupils and attendance records, including when School B uses identical class names.
5. A report-card attendance request cannot combine a School A pupil with a School B term/calendar or attendance history.
6. Timetable and combined-session permission helpers deny all cross-school timetable, class, staff-assignment and entry combinations.
7. Attendance events, credential lifecycle events and audit records retain the same school attribution as their parent record.

No code or database changes were made. The review covers the routines listed above and the repository Edge Function source; it is not yet a full review of every attendance/academic RPC, trigger, frontend caller or storage path.

## 8. Explicit non-claims

This manifest does not implement tenant isolation, approve a final schema, prove that all 110 routines are safe, or authorise a production migration. The current result remains:

`BASELINE_CONFIRMED_SINGLE_SCHOOL_NOT_TENANT_READY`
