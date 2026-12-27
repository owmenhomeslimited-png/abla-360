# ABLA 360 — Focused SECURITY DEFINER semantic review

Date: 2026-12-27
Project: `ffpxqqwtxfffmvmacweo`
Method: read-only inspection of live PostgreSQL function source and catalogue metadata.
Production impact: None. No functions, grants, schema, or data were changed by this review.

## Catalogue baseline

The live catalogue contains 76 functions in `public` and `abla_private` that are SECURITY DEFINER and executable by `authenticated`. The common controls previously screened are: postgres ownership, explicitly empty function search_path, no anon EXECUTE, caller-scope marker in every body, and no dynamic SQL `EXECUTE`/`format()` detected.

## Function groups inspected

### Parent portal

Inspected the 11 `parent_portal_*` functions.

- Child, financial-summary, invoice, receipt, announcement, and notification-preference reads bind the signed-in user through an active `guardian_accounts` row.
- Announcement reads are limited to published announcements addressed to all parents or the linked guardian.
- Mark-as-read verifies that the announcement is published and addressed to the caller's guardian account.
- Parent message thread reads verify that the thread belongs to the caller's active guardian account. Sending a message also requires an open thread and a message body of 1–5,000 characters.
- Notification consent requires exactly one active guardian account, accepts only `whatsapp` or `sms`, requires an explicit boolean choice, and records a consent event.

No direct cross-guardian access path was identified in these inspected functions.

### Staff portal and parent communications

Inspected the 11 `staff_portal_*` functions.

- Announcement history, readership, inbox, message reading/sending, parent directory, publishing and new-thread operations require proprietor or administrator role through `has_staff_role()`.
- Announcement publishing validates title/body lengths, audience values and selected guardian IDs.
- Staff messages require an open thread and a 1–5,000-character body.
- Notification preview/queue operations require leadership, validate non-empty channels, allow only WhatsApp/SMS and require a published announcement.
- Staff-recorded consent requires leadership, a real guardian, an allowed channel, an explicit consent choice and an evidence note; the consent event records the actor and evidence.

### Attendance, QR and class operations

Inspected the main attendance, gate, QR, station and class-assignment function paths.

- QR check-in validates a 32-byte token hash, requires an active pupil, and checks that the caller is an active authorised staff member assigned to the active gate station.
- Gate-specific manual check-in validates the reason, active pupil, instructional day, active station and operator assignment.
- QR ciphertext retrieval is restricted to proprietor/administrator.
- Class attendance confirmation checks active staff and an effective class-teacher assignment for the pupil's class; roster reads are limited to the caller's effective operational class assignment.
- Attendance settings and station registration are leadership-only and validate times, grace periods and station names.
- Class assignment creation/revocation/list operations are leadership-restricted and validate effective dates, overlap and revocation reason.

**Follow-up finding:** older non-gate manual attendance RPCs allow active proprietor/administrator/teacher roles but do not check station-operator assignment. The newer gate-specific RPCs do. The live `ABLA_360_Gate_Attendance.html` page calls the station-bound `staff_attendance_check_in_manual_gate_v1`, `staff_attendance_check_in_qr`, `staff_attendance_check_out_manual_gate_v1` and `staff_attendance_check_out_qr` RPCs; `ABLA_360_Classroom_Attendance.html` calls the class-assignment-bound roster/confirmation RPCs. The reviewed current pages do not call the older non-gate manual RPCs. Keep them for compatibility until all possible clients are searched, then consider retiring their EXECUTE grants in a separately tested change. No grant was revoked.

### Finance and accounting entry controls

Inspected the caller guards and key validation paths for fee charging, accounting batch processors, tuition recognition, journal posting/reversal and payment corrections.

- Fee-charge batches require proprietor, administrator or finance; validate target type, category, term, positive amount and pupil selection; block test/demo/sample charges from live pupil accounts.
- Accounting event processors require proprietor, administrator or finance and cap batch sizes (typically 1–100; tuition recognition up to 500).
- Payment corrections require proprietor/administrator, lock the payment, validate that the allocation belongs to the payment, require positive amounts and a reason, and constrain reversal types.
- Journal reversal requires proprietor/administrator, a posted original journal, no prior reversal, an open reversal period/year, a date inside that period and a reason of at least five characters.
- Journal posting requires finance/leadership and only accepts draft journals.

The largest accounting and notification function bodies still need deeper transaction-by-transaction review for ledger invariants, replay/idempotency, queue recovery and exception paths. This report does not certify every line of all 76 functions.


### Additional financial, registration and timetable functions

A further read-only pass inspected these functions:

- `activate_financial_commencement_date`: proprietor-only; validates a date and prevents changing an activated commencement date once journal entries exist.
- `set_current_academic_term`: proprietor/administrator-only; requires an existing active term and updates the current-term flag.
- `record_fee_charge_adjustment`: proprietor/administrator-only; requires non-zero amount and a reason of at least five characters, locks the target charge and records the authoriser.
- `payment_reversal_total`: proprietor/administrator/finance-only; verifies the payment exists before returning its reversal total.
- `link_parent_account`: proprietor/administrator-only; requires a verified Auth email or phone before linking a user to a guardian.
- `staff_save_student_registration` and `staff_save_student_registration_two_parents`: proprietor/administrator-only; validate student/guardian payloads and maintain explicit guardian relationships.
- QR credential issue, replacement, retrieval and revocation functions: proprietor/administrator-only; validate hash/encrypted payload lengths, active pupil status, and record revocation events.
- Timetable access helpers: require active staff and a matching class/subject assignment, or proprietor/administrator leadership for combined-class views.
- `staff_attendance_dashboard_summary_v1`: active authorised staff only; returns school-wide aggregate counts without pupil names.
- `staff_attendance_discrepancy_report_v1`: proprietor/administrator-only; validates the reporting date range.

No direct caller-scope bypass was identified in these additional inspected functions.

- `create_abla_invoice`: proprietor/administrator/finance-only; validates non-empty unique charge IDs, locks selected charges, ensures all charges belong to the requested pupil/term, prevents duplicate invoicing, and blocks test/demo/sample charges.
- `create_accounting_year_with_monthly_periods`: proprietor/administrator-only; validates year dates and duplicate/current-year conflicts before creating periods.
- `activate_financial_commencement_date`: proprietor-only; locks the singleton settings row and prevents changing the active date once journal activity exists.
- `staff_report_card_attendance_summary_v1`: proprietor/administrator-only; validates active pupil and term before returning the attendance aggregate.
- Attendance station operator assignment/revocation/listing: proprietor/administrator-only; requires active stations/staff, uses a unique active assignment, and records revocation reason.
- Gate departure list and gate check-out paths require active staff plus an active station assignment; legacy non-gate check-out is active proprietor/administrator/teacher-only and does not enforce station assignment.
- `staff_class_assignment_create_v1`: the initial live review found an active-profile-only assignee check. This was subsequently hardened under the owner-approved policy: only active teachers, proprietors or administrators may be assigned; only active proprietors/administrators may manage assignments. See the implementation and isolated rehearsal disposition below.



## Current Supabase Advisor disposition

The live advisor was re-read after deployment on 2026-12-27:

- Security: 20 RLS-enabled tables without policies (INFO); 75 authenticated-executable SECURITY DEFINER functions in the exposed public schema (WARN); leaked-password protection disabled (WARN).
- Performance: 95 unindexed foreign keys (INFO); 30 unused indexes (INFO); 21 tables with multiple permissive policies (WARN).
- Health: no findings.

The direct catalogue query counts 76 authenticated-executable SECURITY DEFINER functions across `public` and `abla_private`; the extra function is in the non-exposed private schema, which explains the advisor's 75 public-schema count. The 20 no-policy tables were checked separately: no direct `anon` or `authenticated` table grants were found. Do not add blanket policies or revoke RPC grants simply to clear the advisor. Performance findings require workload-specific review; do not drop indexes or rewrite policies without query plans and tests.

## Disposition

- No confirmed authenticated caller-scope bypass was identified in the inspected function groups.
- No bulk permission change, grant revocation or database modification was made.
- Keep the full function-by-function review open until the largest accounting/notification bodies and legacy attendance call paths receive dedicated review and role-matrix tests.
- Do not remove authenticated EXECUTE from existing RPCs in bulk. Several are intentional application entry points.

## Targeted transaction and queue review — 2026-12-27

A second read-only pass inspected the complete live definitions of the six largest accounting/notification entry points, together with the relevant live unique indexes. This is a targeted control review, not a line-by-line certification of every branch or all 76 functions.

### Payment-receipt accounting event processor

- Caller must have a non-null authenticated user and proprietor/administrator/finance role.
- Batch limit is constrained to 1–100.
- Only due, pending/failed payment_received events for unallocated payments are selected, ordered deterministically and claimed with row locking and SKIP LOCKED; the row is marked processing, attempt count increments, and actor/lock metadata is recorded.
- The processor checks for an existing journal by payment source identity. An already-posted journal causes the queue event to be marked processed rather than posted again; a non-posted existing journal is held for manual reconciliation.
- A unique partial index on journal source identity reinforces one journal per source payment. A unique queue source index reinforces one event per source/type.
- Per-event exceptions are captured; the event is marked failed, lock metadata cleared and retry delayed five minutes. This is a visible retry/reconciliation path, not silent success.

### Fee-charge batch creation

- Signed-in actor plus proprietor/administrator/finance role are required.
- Positive amount, required batch/description/year/term fields, active academic term, target type and pupil selection are validated.
- Test/demo/sample batch references or descriptions are rejected before live pupil charges are inserted.
- The batch header and pupil charges are created in one function transaction; the unique batch-reference index prevents duplicate batch references. Only active pupils matching the selected target are inserted.
- No production charge was created as part of this review.

### Posted-journal reversal

- Only proprietor/administrator may reverse; a reason of at least five characters is mandatory.
- The original journal row is locked FOR UPDATE, must exist and be posted, and must have at least two lines.
- The selected accounting period/year are locked for share and must both be open; the reversal date must be inside the selected period.
- A reversal is created as a draft with inverse lines and passed through the existing secure post_journal_entry function.
- The live partial unique index journal_entries_one_reversal enforces at most one reversal per original journal, supplementing the row lock and explicit existence check.
- No reversal was executed.

### Announcement notification preview and queue

- Both functions require proprietor/administrator, accept only non-empty WhatsApp/SMS channel lists, and require a published announcement with a supported parent audience.
- Audience resolution is limited to active guardian accounts for all-parent announcements or explicitly selected guardian recipients.
- Queue eligibility is derived from the relevant channel opt-in preference and the presence of a usable phone number. Ineligible records are retained as skipped with a reason; this function queues records and does not itself send a message.
- A unique index on (announcement, guardian, channel) prevents duplicate delivery rows. Conflict refresh is restricted to existing queued/skipped rows, preserving later delivery states rather than resetting submitted, delivered, failed or cancelled work.
- Preview/queue counts are read from the stored delivery records. No message was queued or sent during this review.

### Staff-recorded guardian consent

- Proprietor/administrator role is required; guardian must exist; channel must be WhatsApp/SMS; consent must be an explicit boolean; evidence note is mandatory and limited to 1–1,000 characters.
- The preference is updated for the selected channel and an append-only consent event records guardian, channel, granted/withdrawn action, staff-recorded method, actor and evidence note.
- No consent was changed or fabricated during this review.

### Remaining boundary

The targeted review found no confirmed bypass in these six entry points. It does not substitute for concurrency/integration tests using controlled disposable data, a complete review of all branches in every SECURITY DEFINER function, or a role-matrix review of every legacy RPC/client. No production data, schema, function, grant, migration history, financial transaction or notification state was changed.


## Legacy attendance client inventory and class-assignment role boundary — 2026-12-27

### Repository-wide current HTML client inventory

A source scan covered all 33 HTML files in the current main-branch repository.

- No current HTML file calls the legacy non-gate RPC signatures `staff_attendance_check_in_manual(p_student_id, p_calendar_day_id, p_reason)` or `staff_attendance_check_out_manual(...)`.
- `ABLA_360_Gate_Attendance.html` calls the station-bound gate RPCs for manual/QR arrival and departure, plus the station departure list.
- `ABLA_360_Classroom_Attendance.html` calls the class-assignment-bound roster and confirmation RPCs.
- The remaining attendance-related pages call only their settings, aggregate dashboard, discrepancy or report-card RPCs as appropriate.
- The scan is limited to current repository HTML sources. It cannot prove that no older cached PWA, bookmarked legacy page, third-party integration or external client still calls the old RPCs.

**Disposition:** keep the legacy RPC grants unchanged for now. Revoking authenticated EXECUTE based only on current repository source could break an older cached/offline client. Before any retirement, establish cache expiry/update coverage and run a controlled compatibility check. No grants were revoked.

### Class assignment assignee role boundary

**Superseded initial finding:** the first read-only review identified that the live function checked only for an active staff profile and did not constrain the assignee role.

**Final disposition:** the owner approved the policy and PR #114 implemented it. Active proprietor/administrator users manage assignments; eligible assignees must be active staff with role teacher, proprietor or administrator. Finance and other non-teaching roles are excluded by default. The isolated rehearsal passed, the forward-only production migration was applied and verified, and all seven existing assignments were preserved. No assignment rows were changed during verification.

### Current client inventory conclusion

The current source tree has no legacy non-gate manual attendance RPC callers. This materially reduces the likelihood of an active first-party client depending on those legacy entry points, but does not establish that every deployed/cached client has been retired.


## Post-review implementation and deployment updates — 2026-12-27

### Class-assignment role policy

PR #114 was merged after isolated rehearsal. The forward-only migration `20261227000100_restrict_class_assignments_to_teaching_roles.sql` was applied and recorded in production. Live verification confirmed the manager gate (active proprietor/administrator) and assignee allowlist (active teacher/proprietor/administrator). Existing seven assignments remained intact. The earlier open policy question in this report is superseded by the implemented owner-approved decision.

### Staff audit boundary rehearsal

PR #115 added source checks for all four staff audit events (`staff_invited`, `staff_invitation_resent`, `staff_password_reset_requested`, `staff_access_updated`), audit-write failure handling, actor/target identity capture and the proprietor management gate. Its disposable Supabase restore and SQL boundary checks passed. The checks confirmed RLS enabled, leadership-only reads, service-role inserts, no anonymous privileges and no authenticated write privileges. PR #115 was squash-merged as `949c8b891597ade7ef2c650b56cafece562d4eeb`; the subsequent GitHub Pages deployment passed.

This rehearsal did not trigger a real staff invitation, resend, password-reset email or access change. Those external side effects remain untested and must be verified through a controlled authorised staff action when suitable.

### Remaining review boundary

The implementation updates above do not close the legacy attendance compatibility question or the deeper transaction/concurrency review of accounting and notification functions. No production staff event, financial transaction, notification queue item, or legacy RPC grant change was created as part of these updates.
