# Staff, Guardian and Pupil Tenant Model

**Status:** Design assessment only — no schema or data changes  
**Project:** ABLA 360 / OWMEN GROUP multi-school foundation  
**Reviewed:** 2026-12-25  
**Branch:** `feature/multi-school-foundation-assessment`

## 1. Executive decision

Use a **global authentication identity with school-scoped memberships and school-owned operational profiles**.

- A Supabase Auth user is a platform identity. One person may legitimately work with or parent pupils at more than one school.
- A staff membership is specific to one school and carries that school's role, status and access period.
- A guardian's relationship to a pupil is specific to the school-owned pupil record. Do not grant a guardian access to another school's pupil merely because the same person is known there.
- A pupil is owned by exactly one school. Keep the existing pupil UUIDs during migration; never merge pupils across schools based only on matching names, dates of birth or guardian details.
- School context supplied by the browser is a requested context, not proof of authorisation. Every server-side operation must verify the authenticated user has an active membership for that school and the required permission.

This model supports one person being a teacher at School A and a guardian at School B without treating either role as global.

## 2. Verified current schema

Read-only inspection of the live Supabase catalogue found:

### Staff

`public.staff_profiles` currently has:
- UUID primary key `id`
- Required `user_id` referencing `auth.users(id)`
- Required `full_name`, `role`, and `is_active`
- A UNIQUE constraint on `user_id` (one staff profile per Auth user)
- A role CHECK limited to proprietor, administrator, teacher and finance
- A SELECT policy allowing the user to read their own profile or leadership to read profiles
- No direct INSERT, UPDATE or DELETE policy in the inspected policy set

This is a single-school staff model. Role and active status currently live directly on the profile, rather than on a school membership.

### Guardians and parent accounts

`public.guardians` currently contains a UUID, name, relationship, phone numbers and address. It has staff-role-based read/write policies.

`public.guardian_accounts` currently has:
- UUID primary key
- Required `guardian_id` and `user_id`
- `is_active`
- UNIQUE constraints on both `guardian_id` and `user_id`
- No direct RLS policies in the inspected policy set

This permits one Auth user per guardian record and one guardian account per Auth user. It does not model multiple school-specific guardian relationships for the same person.

### Pupils and guardian links

`public.students` has a UUID primary key, admission number, pupil details, class and enrolment status. It currently has no school identifier and no school-scoped uniqueness constraint for admission numbers.

`public.student_guardians` links a pupil to a guardian, with `is_primary`; its unique key is `(student_id, guardian_id)`. The existing FK constraints connect it to the global-looking `students` and `guardians` tables, but do not independently enforce a common school boundary.

### Important dependencies

The current schema has downstream relationships that must be included in any migration:
- Finance: fee charges and invoices reference pupils; payments reference guardians; payment allocation validation checks the guardian-to-pupil link.
- Parent communications: announcement recipients, parent message threads, read records, notification preferences and notification deliveries reference guardians.
- Academic: subject results and report-card details reference pupils; class/subject teacher assignments and lesson plans reference staff profiles.
- Attendance and QR: private attendance, station, operator, event and QR tables reference pupils, staff users or staff profiles.
- A number of SECURITY DEFINER functions perform direct staff-profile role checks or guardian-account joins.

A simple addition of `school_id` to only `students` and `staff_profiles` would therefore be incomplete and could leave cross-school access paths.

## 3. Recommended target identity model

### Platform identity

Keep Supabase Auth as the global identity provider. A single Auth user may have multiple school memberships and may hold different roles at different schools.

Do not use `raw_user_meta_data` or browser state as an authorisation source.

### Staff membership

Introduce a school-scoped membership entity (final table name to be reconciled with the platform registry design), conceptually containing:
- `id`
- `school_id`
- `user_id`
- `staff_profile_id` or school-specific staff details
- `role` and, if required, granular permission assignments
- `status` (invited, active, suspended, ended)
- `valid_from`, `valid_until`
- audit fields such as created_by, approved_by and timestamps

A user can have one active membership per school, subject to a unique constraint on the chosen identity key. Do not enforce one membership globally.

**Profile design choice:** treat the existing `staff_profiles` row as a school-specific employment/profile record, not the global identity. A future profile can be created for the same Auth user at another school. Keep its UUID stable so academic foreign keys can continue to identify the correct school's staff profile. Remove the global uniqueness assumption on `user_id` only as part of a coordinated migration, after all direct user_id foreign keys and role checks are redesigned.

### Guardian model

Keep the Auth user global, but make the guardian's school relationship explicit. Prefer a school-owned guardian profile/contact record with a school-scoped relationship to pupils, rather than exposing one global guardian contact record across unrelated schools.

A guardian may have:
- one Auth identity;
- a separate guardian profile/relationship at each school;
- access only to pupils explicitly linked within that school;
- different contact preferences and consent records per school where appropriate.

The existing `guardian_accounts` one-to-one constraints must be redesigned so an Auth user can be linked to more than one school's guardian profile without granting cross-school access. Do not simply drop uniqueness without adding school-scoped ownership and access checks.

### Pupil ownership

Add a school ownership key to the pupil and all pupil-owned records in a staged migration. Preserve current pupil UUIDs and ABLA admission numbers. Admission-number uniqueness should become school-scoped, for example `UNIQUE (school_id, admission_number)`.

Use composite unique keys and composite foreign keys where necessary (for example `(school_id, student_id)`) so a child record cannot point to a pupil belonging to a different school. Apply the same principle to guardian links, finance, attendance, reports, announcements and storage metadata.

## 4. Authorisation requirements

1. Resolve the requested school against the authenticated user's active membership on the server.
2. Check role/permission within that school for every read and write.
3. For parent access, prove the active guardian account/profile belongs to the Auth user and that the pupil link belongs to the same school.
4. For staff access, prove the acting staff membership is active for the same school as the target record.
5. Enforce ownership with RLS and database constraints, not only front-end filters.
6. Review every SECURITY DEFINER function individually. Functions must validate `auth.uid()`, school membership, permission and target-row school ownership internally.
7. Keep private schemas private. Add school-aware checks to Edge Functions and Storage policies; JWT verification alone is not school authorisation.
8. Retain `security_invoker=true` on views and ensure their underlying queries cannot cross school boundaries.

## 5. Migration hazards and safeguards

- Do not add a nullable school column and immediately enable broad policies. Backfill and validate ABLA ownership first.
- Do not infer school ownership from a user role, class name, guardian phone number or admission-number pattern.
- Do not globally share guardian contact details between schools by matching names or phone numbers.
- Replace staff-profile role checks in SECURITY DEFINER functions with a verified school-membership permission check, one function family at a time.
- Rework foreign keys currently targeting `staff_profiles(user_id)` before making `user_id` non-unique.
- Review all guardian-linked finance and communication tables together; otherwise a guardian could see another school's payment, invoice or message.
- Keep the ABLA tenant's existing data, UUIDs, attendance history, QR credentials, payment history and audit trail intact.
- Use synthetic second-school records to test isolation before onboarding any real second school.

## 6. Required acceptance tests

### Staff
- A staff user at School A cannot read, update, export or invoke privileged functions against School B records.
- A user with teacher role at School A and administrator role at School B receives the correct permissions in each school.
- Suspending or ending School A membership does not remove a valid School B membership.
- A browser-supplied school ID cannot override membership checks.

### Guardians
- A guardian linked to a pupil at School A cannot discover pupils, invoices, payments, announcements, messages, reports or photos at School B.
- One Auth user may have guardian relationships at two schools, with each school's pupil list remaining separate.
- Revoking one school's guardian access does not revoke another school's valid relationship.
- Payment allocation remains restricted to the guardian-to-pupil relationship within the same school.

### Pupils and records
- A pupil UUID from School A cannot be attached to School B fee, report, attendance, announcement or QR records.
- Duplicate admission numbers are rejected within one school but may exist at different schools.
- Existing ABLA pupils retain their IDs, history and guardian links after migration.

### Platform security
- Test direct Data API access, RPCs, Edge Functions, Storage paths, views and background jobs for cross-tenant access.
- Test both authenticated and unauthenticated requests.
- Verify no SECURITY DEFINER function relies solely on a global staff role check.

## 7. Recommended implementation sequence

1. Finalise the platform registry and school membership contract.
2. Define ABLA as the first school and produce a deterministic ownership/backfill map.
3. Add school ownership to pupil, guardian relationship and staff membership domains in a reviewed migration plan.
4. Add composite constraints and tenant-aware RLS without changing existing ABLA behaviour.
5. Refactor guardian and staff SECURITY DEFINER functions and Edge Functions.
6. Add school-scoped Storage authorisation and verify object paths/metadata.
7. Run the cross-tenant acceptance suite with a synthetic second school.
8. Only then consider onboarding a second real school.

**Decision:** proceed with a global Auth identity plus school-scoped staff memberships, school-scoped guardian profiles/relationships, and strictly school-owned pupil records. This is a design recommendation, not permission to alter the live schema.