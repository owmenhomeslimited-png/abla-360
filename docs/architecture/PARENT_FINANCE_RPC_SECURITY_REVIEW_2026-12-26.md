# ABLA 360 — Parent and Finance RPC Security Review

Review date: 26 December 2026  
Project: `ffpxqqwtxfffmvmacweo`  
Scope: read-only inspection of live PostgreSQL function definitions and RLS policy metadata. No database changes were made.

## Confirmed controls

### Parent identity and pupil scope

The following SECURITY DEFINER routines were inspected:

- `parent_portal_my_children()`
- `parent_portal_my_invoices()`
- `parent_portal_my_messages(uuid)`
- `parent_portal_send_message(uuid, text)`

Each resolves the active guardian account using `guardian_accounts.user_id = auth.uid()` and requires `is_active = true`. The children and invoice routines scope returned pupils through `student_guardians`; the message routines first resolve the caller's guardian and verify that the requested thread belongs to that guardian. Sending additionally requires an open thread and validates a non-empty message of at most 5,000 characters.

The message-read routine records reads only for messages in the already-verified thread and excludes messages sent by the current user.

### Staff-role helper

`public.has_staff_role(text[])` is SECURITY DEFINER with an empty fixed search path. It returns true only where a `staff_profiles` row matches `auth.uid()`, is active, and has a role in the supplied allowlist. A missing/anonymous UID cannot match an active staff profile.

The inspected staff routines use explicit allowlists:
- Parent inbox and parent directory: proprietor or administrator.
- Announcement history and notification preview: proprietor or administrator.
- Journal posting: proprietor, administrator or finance.
- Attendance discrepancy report: proprietor or administrator.

`post_journal_entry(uuid)` locks the target journal row, requires it to exist and remain in draft status, then posts it. Its comments identify a validation trigger for minimum lines, debit/credit balance and accounting period; this review did not independently re-test that trigger.

### RLS and direct table access

RLS is enabled on the inspected sensitive tables. The following tables had no direct RLS policies in the catalogue at review time: `guardian_accounts`, `parent_message_threads`, `parent_messages`, `parent_message_reads`, `school_announcements`, and `announcement_recipients`. This is consistent with denying direct row access and requiring the narrowly scoped SECURITY DEFINER routines for the parent/staff workflows.

Staff-facing RLS policies on `guardians`, `student_guardians`, `students` and `journal_entries` use `has_staff_role` with role allowlists. Journal insertion also checks `created_by = auth.uid()`; journal updates require the finance/leadership role allowlist.

## Limitations and follow-up

- This was a static definition and catalogue review, not an authenticated multi-role penetration test.
- No test user sessions were impersonated and no production records were read or changed.
- The review did not complete a full audit of every dependent view, trigger, table grant, storage policy or caller in the frontend.
- The broader SECURITY DEFINER inventory still needs routine-by-routine review; a fixed search path and a role-check call alone are not proof of correct business logic.
- Continue checking parent account uniqueness, dependent view security behaviour, announcement recipient scoping, journal posting triggers and frontend RPC call paths.
- The live migration history still does not match the repository migration files. Do not apply schema, RLS or function changes until the migration-history recovery gate is satisfied.

## Decision

No critical bypass was demonstrated in the inspected function bodies. The reviewed parent routines bind data access to the authenticated active guardian and linked pupil/thread records; staff routines use the active staff-role helper. This is a positive static-review result, not a production security certification.
