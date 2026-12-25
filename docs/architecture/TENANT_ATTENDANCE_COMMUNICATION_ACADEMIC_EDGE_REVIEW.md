# Tenant Review: Attendance, Communications, Academic Workflows and Edge Functions

**Review date:** 2026-12-25  
**Environment:** Read-only inspection of the live ABLA 360 Supabase catalogue and deployed Edge Function source.  
**Status:** Documentation and review only. No database, user, storage, Edge Function or application changes were made.

## Scope

This review extends the first-pass tenant function and finance reviews. It inspects the relevant function definitions and ACLs in the generated catalogue export, their trigger attachments, the three active Edge Function source bundles, and the current Supabase security findings.

Reviewed domains:
- QR credential issuance, reprint, replacement and revocation;
- gate attendance, station operators and classroom attendance;
- staff and parent messaging, announcements, notification consent and delivery queues;
- class-teacher assignments, lesson-plan review and timetable workflows;
- audit triggers and calendar/academic integrity triggers;
- deployed Edge Function authentication and privileged access patterns.

This is a targeted domain review, not a claim that all 131 functions have now had a complete line-by-line tenant assessment.

## Executive conclusion

The current implementation remains a single-school ABLA system. The existing code contains useful safeguards—JWT validation, `auth.uid()` checks, active staff/guardian checks, role gates, input validation, audit records, private QR storage, encrypted QR tokens and concurrency protections—but most of those safeguards are based on a single global ABLA staff or guardian identity.

They do not establish that the caller, pupil, guardian, station, announcement, message thread, class, term, timetable or notification target all belong to the same selected school. These paths must be converted to active school-membership and same-school relationship checks before a shared multi-school deployment.

## Findings

### ATT-01 — QR Edge Function uses global staff role and global pupil register
**Severity: Critical for multi-school launch; not evidence of a current ABLA cross-school leak because only one tenant is deployed.**

The active `attendance-qr` Edge Function (v8, `verify_jwt=true`) validates the bearer token with `auth.getUser()`, forwards the caller JWT to Supabase, and does not use a service-role key. These are positive controls.

However, it loads the caller's active `staff_profiles` row and accepts global `proprietor` or `administrator` roles. It has no active school membership or selected-school context. Its bulk issue and bulk reprint paths query every active row in `public.students`; individual actions accept a pupil UUID and then call global QR RPCs. Bulk reprint returns decrypted QR tokens to the authorised caller for card printing.

**Required change before multi-school use:** derive an authorised school context from a server-verified active membership; scope pupil listing and individual pupil validation to that school; bind QR credential, attendance station, operator assignment and audit event to that same school; reject mismatched IDs. Keep the existing JWT verification, caller-JWT forwarding, private credential tables, encryption key secrecy, AES-GCM integrity checks, token hashing and bounded bulk size.

### ATT-02 — QR credential RPCs do not establish a school boundary
The following privileged routines accept pupil IDs and use global staff-role checks or global active-staff checks: `staff_issue_student_qr_credential`, `staff_get_student_qr_credential_ciphertext`, `staff_store_student_qr_credential`, `staff_replace_student_qr_credential`, `staff_replace_student_qr_credential_encrypted`, `staff_revoke_student_qr_credential`, and the QR attendance check-in/check-out routines.

The encrypted credential design is sound in principle, and raw-token retrieval is intentionally restricted to the Edge Function workflow. Tenant migration must validate pupil ownership, station ownership, operator membership and credential ownership together. Never expose credential ciphertext or raw QR tokens through a school selector or a general list endpoint.

The private `abla_private.auto_revoke_student_qr_credentials()` function is a trigger function attached to pupil withdrawal. It has inherited default PUBLIC EXECUTE in its current ACL. A fresh privilege check confirms `authenticated` has USAGE on `abla_private`, while `anon` does not; both roles show effective function EXECUTE through the default ACL, but PostgreSQL trigger-returning functions cannot be invoked as ordinary scalar/table RPCs. The existing 2026-12-24 trigger-ACL migration only targets SECURITY DEFINER trigger functions in `public`, so it does not cover this private trigger. Explicitly harden this function's EXECUTE ACL in a controlled migration and regression-test pupil-withdrawal revocation.

### ATT-03 — Attendance stations and operator assignments are globally addressed
Station registration, assignment, revocation, listing, gate arrival/departure and dashboard functions validate global staff roles and station/operator records. Gate departure lookup joins attendance records to pupils and calendar days but has no school context.

**Required change:** every station, operator assignment, pupil, calendar day and attendance record must resolve to one school. A user assigned to a station in School A must not operate School B's station or see School B's gate list. Station IDs supplied by clients are selectors only, never proof of authority.

### ATT-04 — Classroom attendance and staff-class assignments use legacy global assignment logic
The classroom attendance confirmation and roster routines resolve active staff profiles, class names and pupil records through global ABLA tables. Legacy class-teacher assignments are stored in `abla_private.class_teacher_assignments`, separate from the public academic assignment tables.

**Required change:** preserve the existing assignment model during the first migration; map its records to ABLA's school ownership and require same-school pupil, class, calendar-day and staff-membership checks. Do not merge or replace the legacy assignment tables until their application dependencies and history are understood.

### COM-01 — Parent announcements and readership are global
Parent announcement functions scope reads by guardian account and recipient list, which is useful within a single school. They do not scope announcements, recipients or guardians by school. Staff announcement publication checks that selected guardian IDs exist, but not that they are linked to the publishing staff member's school. The parent read marker similarly checks publication and recipient eligibility without a school boundary.

**Required change:** announcement, recipient, read marker, guardian-school relationship and publishing membership must all agree on the same school. A guardian who has children at multiple schools must see only the announcements of the relevant school context.

### COM-02 — Parent and staff messaging threads are globally addressed
Parent messaging functions check that a thread belongs to the guardian identity; staff messaging functions check a global leadership role and thread existence. This is a valuable within-school IDOR safeguard, but it is not a tenant boundary. Staff thread creation accepts a guardian ID after checking only that the guardian exists globally.

**Required change:** thread, guardian-school link, pupil relationship (where applicable), sender membership and message rows must share a school ID. Every read, send, thread creation and staff inbox operation must validate the same-school relationship. Parent identity may be shared across schools; the conversation thread may not be.

### COM-03 — Parent directory, announcement readership and notification preview expose global school populations
Staff directory/readership functions and announcement notification preview/queue routines operate over global guardians and global announcements. Leadership gates use `has_staff_role()`, which is a single-school global role check. Notification queues are not yet school-keyed.

**Required change:** scope target audiences, delivery rows, consent preferences and delivery attempts by school; store school identity on each queued delivery and audit event; enforce same-school consent and recipient eligibility at queue time and again at dispatch time. A queued job must not become a cross-school delivery channel.

### COM-04 — Notification consent is guardian-global
Parent and staff consent routines record preferences against a global guardian ID. A guardian with relationships in more than one school needs a deliberate consent model: channel preference may be guardian-wide if explicitly intended, but school-specific evidence, sender identity, purpose and delivery eligibility must remain attributable to the relevant school. Do not silently treat a consent recorded by School A as permission for School B's messaging.

### ACA-01 — Timetable visibility is based on global staff assignments
`can_view_class_timetable`, `can_view_class_timetable_entry` and `can_view_combined_class_session` check published state and staff assignment relationships, but do not include school membership. `create_combined_class_timetable_session` and `set_combined_class_timetable_session_status` use global leadership authorisation and validate classes, academic terms, periods and teacher conflicts without tenant keys.

**Required change:** term, timetable, period, class, staff assignment, room conflict and combined-class membership must be school-consistent. Keep the existing conflict detection and publish validation as business invariants.

### ACA-02 — Lesson-plan and current-term workflows use global role checks
`review_lesson_plan` uses global proprietor/administrator access; the AI lesson-plan Edge Function (v1, `verify_jwt=true`) verifies a signed-in user and active global staff profile, but not selected-school membership or class/subject assignment. `set_current_academic_term` also uses global staff role checks.

The lesson-plan AI function does not use a service-role key for database access; it forwards the caller's JWT and calls the AI provider separately. Keep that least-privilege pattern. Before multi-school use, verify the requested class, subject, curriculum references, teacher assignment and term all belong to the caller's active school.

### AUD-01 — Audit triggers write to global audit structures
Academic register, Live Desk, calendar and finance audit trigger functions currently record changes without a consistent school ownership key. Trigger functions run under their configured execution context; SECURITY DEFINER trigger functions must not be assumed to inherit tenant restrictions from the caller's table RLS.

**Required change:** derive school identity from the authoritative source row or a validated parent relationship—not from arbitrary JSON payloads or client-supplied values. Keep school audit events separate from OWMEN GROUP platform audit events. Preserve immutable financial audit history and existing before/after provenance.

### EDGE-01 — Staff management uses service-role access after proprietor verification
The active `staff-management` Edge Function (v5, `verify_jwt=true`) validates the caller with `auth.getUser()`, checks an active global `staff_profiles` row with role `proprietor`, then uses a server-side service-role/secret key for staff profile and Auth Admin operations. The service key is not returned to the browser, and the proprietor-only gate is a positive control.

It is nevertheless a platform-wide identity operation in the current design. The multi-school replacement must distinguish platform identity administration from school membership administration. A school administrator must not gain the ability to manage users or memberships in another school. Keep privileged keys server-side and apply explicit least-privilege checks before every Admin API action.

### EDGE-02 — Edge Function CORS is permissive
The three deployed functions use wildcard CORS origin headers. This does not bypass JWT checks by itself, but a production multi-school release should define the approved ABLA/OWMEN application origins and test preflight and credentialed requests. CORS is not an authorisation boundary and must never replace JWT or membership validation.

## Trigger and queue dependency notes

The live export contains 101 non-internal triggers across 41 tables. The reviewed trigger families include:
- attendance event immutability and pupil-withdrawal QR revocation;
- academic register audit and timetable/combined-class validation;
- lesson-plan workflow/scope enforcement;
- calendar day/event validation and audit;
- financial record protection, invoice validation, payment/allocation/reversal validation, accounting event capture and financial audit;
- tuition recognition snapshot/ledger protection.

The only queue-like operational table identified is `public.accounting_event_queue`; no `pg_cron` job relation or `pgmq` queue was present in the inspected database. The accounting processors and stale-event recovery functions therefore remain an explicit worker review dependency. Their row-locking/idempotency safeguards must be retained while introducing school-scoped queue claims and processing.

## Supabase security checks observed

The live security issue report includes:
- leaked-password protection disabled;
- 75 public SECURITY DEFINER functions callable by authenticated users;
- 20 RLS-enabled tables with no policies, including the nine private attendance/QR tables and several guardian/parent communication tables.

The no-policy tables currently fail closed for direct client access where grants are absent; do not add blanket policies. They are accessed through privileged routines or server-side code and require explicit same-school validation there. Review every function ACL by intended caller; do not blanket revoke all 75 functions because some are intentional authenticated RPCs.

## Required acceptance tests

1. A School A administrator cannot read, update, revoke or reprint a School B pupil's QR credential.
2. A School A station operator cannot register, assign, revoke or use a School B attendance station.
3. Bulk QR issue/reprint returns only active pupils belonging to the selected school.
4. A guardian linked to pupils at two schools sees only the selected school's announcements, threads, pupils, invoices and receipts.
5. A School A staff member cannot publish to, preview, queue notifications for or inspect readership of School B guardians.
6. A consent record made in School A is not treated as School B consent unless the product's explicit consent model says it is global and the audit evidence supports it.
7. A teacher cannot view another school's timetable or combined session by guessing UUIDs.
8. A School A timetable cannot reference School B classes, teachers, terms or periods.
9. A lesson-plan review and AI draft require an active membership and same-school class/subject assignment.
10. Audit and queue workers preserve school identity and cannot claim or process another school's events.
11. Suspended or revoked membership immediately blocks all school RPCs, including calls made with a still-valid JWT.
12. Platform support access is separate, time-bounded, audited and cannot silently impersonate a school administrator.

## Recommended implementation order

1. Finish the function/trigger/Edge Function call graph and worker inventory.
2. Establish the authoritative school-membership and active-school context contract from the authorisation design.
3. Build an isolated development/test environment and synthetic second-school fixtures.
4. Add school identity to the registry and map ABLA records without altering existing production data.
5. Update attendance/QR, guardians/communications, academic workflows and financial processing in separate migrations.
6. Add cross-tenant denial tests before enabling any second school.
7. Harden trigger-function ACLs and review Supabase security issues in the same controlled release plan.

**Release gate:** these findings must be resolved and the two-school acceptance suite must pass before the shared multi-school project is considered safe for commercial onboarding.
