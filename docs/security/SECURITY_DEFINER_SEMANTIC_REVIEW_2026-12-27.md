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

**Follow-up finding:** older non-gate manual attendance RPCs allow active proprietor/administrator/teacher roles but do not check station-operator assignment. The newer gate-specific RPCs do. This may be intentional for general manual attendance, but the UI call paths should be confirmed before retiring or restricting the legacy RPCs. No grant was revoked.

### Finance and accounting entry controls

Inspected the caller guards and key validation paths for fee charging, accounting batch processors, tuition recognition, journal posting/reversal and payment corrections.

- Fee-charge batches require proprietor, administrator or finance; validate target type, category, term, positive amount and pupil selection; block test/demo/sample charges from live pupil accounts.
- Accounting event processors require proprietor, administrator or finance and cap batch sizes (typically 1–100; tuition recognition up to 500).
- Payment corrections require proprietor/administrator, lock the payment, validate that the allocation belongs to the payment, require positive amounts and a reason, and constrain reversal types.
- Journal reversal requires proprietor/administrator, a posted original journal, no prior reversal, an open reversal period/year, a date inside that period and a reason of at least five characters.
- Journal posting requires finance/leadership and only accepts draft journals.

The largest accounting and notification function bodies still need deeper transaction-by-transaction review for ledger invariants, replay/idempotency, queue recovery and exception paths. This report does not certify every line of all 76 functions.

## Disposition

- No confirmed authenticated caller-scope bypass was identified in the inspected function groups.
- No bulk permission change, grant revocation or database modification was made.
- Keep the full function-by-function review open until the largest accounting/notification bodies and legacy attendance call paths receive dedicated review and role-matrix tests.
- Do not remove authenticated EXECUTE from existing RPCs in bulk. Several are intentional application entry points.
