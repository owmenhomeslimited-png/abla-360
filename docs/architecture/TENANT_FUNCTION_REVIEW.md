# Tenant Boundary Review — SECURITY DEFINER Functions

**Status:** Initial code-level database review; no implementation changes.
**Reviewed:** 2026-12-25
**Source:** Live PostgreSQL function definitions and ACLs in Supabase project `ffpxqqwtxfffmvmacweo`.
**Scope of this pass:** Identity, guardian/parent portal, pupil registration, QR attendance and report-card attendance access paths. This is not yet a full line-by-line review of all 109 SECURITY DEFINER routines.

## 1. Executive finding

The current functions implement a single-school authorisation model. The reviewed routines authenticate a user and/or check a global staff role or guardian-to-pupil link, but do not have a school membership context because the current schema has no tenant registry or school ownership columns.

**Do not introduce a second school or migrate tenant columns until these functions and their dependent policies, triggers, views, Edge Functions and storage rules are updated and tested together.**

The use of `SET search_path = ''` is consistent across the reviewed routines, and the reviewed callable functions deny direct `anon` execution. Those are useful hardening measures, but they do not establish tenant isolation.

## 2. High-priority findings

### F-01 — Global staff role check is not tenant-scoped
**Function:** `public.has_staff_role(required_roles text[])`

Current behaviour checks for an active `staff_profiles` row whose `user_id = auth.uid()` and whose single `role` is in the requested list.

- No school ID or active school membership is evaluated.
- A role is global to the user/profile rather than explicitly scoped to a school.
- Many privileged routines call this helper, so changing its contract is a central dependency.

**Required target:** resolve a verified active membership for the requested/active school context; check the role on that membership. Never accept an unvalidated client role or user metadata claim. Platform operator privileges must remain a separate authority domain.

### F-02 — Guardian portal routines inherit all linked pupil relationships globally
**Functions reviewed:**
- `parent_portal_my_children()`
- `parent_portal_family_financial_summary()`
- `parent_portal_my_invoices()`
- `parent_portal_my_receipts()`

Current routines join `guardian_accounts`, `student_guardians`, `students` and financial tables by guardian/user or pupil IDs. This is a sound relationship-based single-school pattern, but it has no school membership/context condition.

- A guardian identity linked to pupils in multiple schools could cause results to be aggregated across schools if these joins remain unchanged.
- Receipt details traverse payment allocations, fee charges, pupils and reversals; every relationship must remain in the same school.
- A selected school context must be checked against a real active guardian-school relationship, not merely trusted from a browser parameter.

**Required target:** guardian login identity may be global; guardian account/membership and each pupil relationship must be school-scoped. Each portal routine must filter through the verified school membership and same-school guardian-pupil links.

### F-03 — Parent account linking has no school context
**Function:** `public.link_parent_account(p_guardian_id uuid, p_user_id uuid)`

Current routine checks that the caller has proprietor/administrator role, verifies the target auth account has a confirmed email or phone, then inserts a guardian account link.

- It does not verify that the guardian belongs to the caller's school.
- It does not record the school for which the account link is being created.
- A global guardian identity could otherwise become an unintended bridge between schools.

**Required target:** accept or derive a school context, verify the actor's active leadership membership at that school, and create a guardian-school membership/link only for the same school's guardian relationship.

### F-04 — Pupil registration and guardian linking do not validate same-school ownership
**Functions reviewed:**
- `public.staff_save_student_registration(...)`
- `public.staff_link_guardian_to_student(...)`

Both routines use the global staff role helper. They validate pupil/guardian existence, but an existing guardian ID is looked up globally. The routines do not establish that the guardian is authorised/known in the pupil's school context.

**Required target:** resolve the pupil's school from a trusted school context; verify the actor's membership; ensure a selected guardian has a permitted relationship/profile in that school. New guardian contact data should be stored in a school-specific relationship/profile model or an explicitly approved identity model. Preserve existing ABLA links during backfill.

### F-05 — QR attendance routines assume one global school
**Functions reviewed:**
- `public.staff_attendance_check_in_qr(p_token_hash, p_station_id)`
- `public.staff_attendance_check_out_qr(p_token_hash, p_station_id, p_reason)`
- `public.staff_issue_student_qr_credential(p_student_id)`
- `public.staff_get_student_qr_credential_ciphertext(p_student_id)`
- Related QR storage/replacement routines are in the same high-risk review queue.

Current QR check-in/out routines:
- authorise staff through global `staff_profiles` role rows;
- resolve a pupil from a QR token hash;
- resolve an active station and operator;
- resolve the current calendar day and singleton attendance settings;
- do not verify that pupil, station, operator, calendar day and settings belong to one school.

The credential retrieval/issue routines also authorise global proprietor/administrator role and select by pupil ID without a school membership check.

**Required target:** QR credential, pupil, station, operator membership, calendar day and attendance settings must all resolve to the same school. QR credential issuance/retrieval must require leadership membership for that school. Keep token hashes and encrypted token material in the private schema; never return them to an unauthorised tenant.

### F-06 — Report-card attendance summary checks global leadership
**Function:** `abla_private.staff_report_card_attendance_summary_v1(p_student_id, p_academic_term_id)`

The routine checks an active proprietor/administrator staff profile, active pupil and existing academic term. It does not verify that the pupil, term, calendar days and attendance records share one school or that the caller has leadership membership in that school.

**Required target:** require a school-scoped leadership membership and enforce same-school pupil/term/calendar/attendance relationships.

## 3. Other privileged routine families requiring review

The live catalogue includes SECURITY DEFINER routines for these additional domains. Their names and current signatures identify migration-critical dependencies; each body still needs individual review and a matching tenant acceptance test.

| Domain | Function family | Required tenant review |
|---|---|---|
| Finance and billing | invoice creation/numbering, fee batches, fee adjustments, payment correction/reversal, journal posting/reversal | Enforce school ownership for pupil, charge, invoice, payment, chart, accounting period, journal and numbering sequence. |
| Accounting workers | capture event, process accounting batches, recover stale events, tuition recognition | Persist school ID in queue events and snapshots; worker must validate source ownership and process one tenant context at a time. |
| Staff attendance | manual check-in/out, dashboard, discrepancy reports, gate lists, operator assignment, station management | Validate school membership and same-school station, pupil, day and settings. |
| Staff portal and announcements | parent directory, announcement history/readership, publishing, notification queue, consent, messages and threads | Validate school-scoped staff/guardian memberships, audience, recipient and communication thread. |
| Timetable and lessons | can-view timetable/session helpers and timetable validation triggers | Validate class, timetable, subject, teacher membership and session share a school. |
| Audit and integrity triggers | audit capture, invoice/calendar/register audit, finance and academic validation triggers | Preserve source school attribution in immutable audit events and enforce same-school references. |

## 4. ACL and hardening observations

- The reviewed callable SECURITY DEFINER functions deny `anon` execution and grant `authenticated` execution where needed.
- Trigger functions are not directly executable by `anon` or `authenticated` in the inspected ACL snapshot.
- The reviewed functions consistently set an empty search path and schema-qualify referenced objects.
- These controls should be retained. Do not blanket-revoke all authenticated execution or change all functions to SECURITY INVOKER without dependency analysis.
- Trigger functions are privileged database code too; their data writes must inherit tenant identity from the triggering row and its validated relationships.

## 5. Target function contract

Before a multi-school rollout, define one trusted database-side school context contract:

1. Authenticate with `auth.uid()`.
2. Resolve an explicitly selected school only after verifying an active membership for that user and school.
3. Resolve role/permissions from the membership row, not a global staff profile role or user-editable JWT metadata.
4. For guardian actions, verify active guardian-school membership and the relevant pupil relationship in that same school.
5. Validate every input record ID against the resolved school before read/write.
6. For multi-row operations, reject any set containing IDs from another school.
7. Stamp school ID on created records, queue events and audit events from the trusted context.
8. Keep platform administration separate from school membership and explicitly audit any support access.

The implementation should use a consistent, documented helper API and avoid silently defaulting to a school when the caller's active school is ambiguous.

## 6. Required tests before migration approval

- One user is staff in School A and teacher in School B: each role is honoured only in its own school.
- A guardian identity is linked to children in two schools: child list, invoices, receipts, announcements, messages and consent are isolated by selected school.
- School A administrator attempts to link a School B guardian or pupil: denied.
- School A staff submits a School B pupil ID, calendar ID, station ID, QR token or attendance record ID: denied.
- A QR token issued by School A cannot be used with School B station or calendar.
- School A finance user cannot invoice, charge, allocate, reverse, post, reconcile or export School B records.
- Background accounting workers cannot process events across school boundaries without validating each event's tenant.
- Trigger-created audit records preserve school ID and cannot be reattributed by a client.
- Existing ABLA staff, guardian, pupil, attendance and financial workflows continue to pass regression tests after tenant enforcement.

## 7. Scope and limitations

This pass reviewed the live definitions of the central staff-role helper, guardian account linking, parent portal children/financial summaries/invoices/receipts, pupil registration/guardian linking, QR attendance/credential functions and report-card attendance summary. It also inventoried the remaining SECURITY DEFINER function names, signatures and execution ACLs.

The full set of 109 SECURITY DEFINER routines has not yet been reviewed line by line. A function inventory is not proof of safe behaviour. The next pass must inspect finance/accounting, staff communications, timetable/lesson and all trigger functions, then map each to its caller, policy, trigger and Edge Function dependencies.

**No database schema, data, RLS policies, grants, functions, triggers, storage objects or user accounts were changed.**
