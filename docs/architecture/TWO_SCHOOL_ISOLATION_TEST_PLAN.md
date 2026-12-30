# ABLA 360 Two-School Isolation Test Plan

**Status:** Test specification only; not an executable tenant migration or proof of isolation.  
**Date:** 2026-12-28  
**Target:** Disposable local Supabase environment generated from the verified declarative baseline.  
**Production impact:** None. No production schema, data, Auth users, policies or Edge Functions may be changed by these tests.

## 1. Why this plan exists

The isolated baseline rehearsal in GitHub Actions run #6 passed and confirmed the current application is single-school:
- 70 application tables; RLS enabled on all 70;
- 11 critical ownership tables present;
- none of those 11 tables has `school_id`;
- no tenant control-plane tables;
- no policy predicate explicitly references `school_id` or `tenant_id`.

Therefore, a cross-school isolation test cannot honestly pass against the current production schema. The purpose of this plan is to define the evidence required after an additive tenant implementation exists. Do not simulate success by adding temporary tenant columns or stubbed role helpers to a copy of the current schema and calling that an ABLA application isolation test.

## 2. Non-negotiable test rules

1. Run only on a disposable local Supabase stack created by CI from a pinned schema snapshot and migration set.
2. Never use production URL, service-role key, Auth users, storage buckets, QR credentials or live data.
3. Use synthetic records with clearly fake names, emails and identifiers.
4. Exercise requests as the real PostgreSQL `authenticated` role with a real `auth.uid()` identity context. Do not substitute `test.staff_role`, JWT user metadata, browser state or a mocked global role function for membership authorization.
5. Use at least two schools under distinct organisations, plus one scenario with two schools under the same organisation. A school boundary must not accidentally become only an organisation boundary.
6. Assert both positive access and negative access. A test that only proves School A can read its own rows is insufficient.
7. Run the direct Data API/RLS checks and the SECURITY DEFINER RPC checks separately. A correct table policy does not prove a privileged RPC is scoped.
8. Keep QR/attendance Edge Function integration tests separate from direct SQL tests; test forwarded JWT identity and same-school station, staff and pupil validation.
9. Every test must roll back or tear down the disposable environment. No persistent test fixtures.
10. A missing tenant schema is a clear precondition failure, not a passing test.

## 3. Synthetic fixture model

Create the following only after the production-safe tenant migration has been reviewed and applied to the disposable environment:

### Organisations and schools
- Organisation A: `ORG-A-TEST`
  - School A: `SCH-A-TEST`
  - School A2: `SCH-A2-TEST`
- Organisation B: `ORG-B-TEST`
  - School B: `SCH-B-TEST`

### Identities and memberships
- Staff A: active proprietor/administrator membership in School A only.
- Staff B: active administrator membership in School B only.
- Shared staff: distinct role grants in School A and School B, to prove the same Auth identity receives only the role and records of the selected school.
- Guardian A: linked only to Pupil A in School A.
- Guardian B: linked only to Pupil B in School B.
- Optional cross-school guardian: separate guardian profiles in two schools attached to the same global Auth identity, proving guardian access follows each explicit school-specific account/relationship and never globalises pupil access.
- Suspended/revoked staff membership and suspended school fixture for fail-closed lifecycle tests.

Use fixed synthetic UUIDs and reserved `.test` email addresses. Never reuse a real staff or parent identity.

### School-owned records
For each school, create a pupil, guardian profile and link, class, academic term, fee charge, invoice, payment, attendance station and attendance record. Create school-specific announcements, communications, report/result and notification fixtures where those modules have tenant-aware data paths.

## 4. Required test matrix

| Actor / operation | Own-school expected result | Other-school expected result |
|---|---|---|
| Staff A reads pupils | Sees School A pupil | School B and A2 pupils invisible |
| Staff A inserts/updates pupil | Allowed only with School A ownership | School B/A2 ownership rejected |
| Staff A reads fees/invoices/payments | Sees School A finance rows | School B/A2 finance rows invisible |
| Staff A posts/corrects/reverses payment | Same-school rules and audit invariants apply | Cross-school pupil, invoice or allocation rejected |
| Staff A reads attendance | Sees School A attendance | School B/A2 attendance invisible |
| Staff A uses QR station | School A staff, station and pupil accepted | Any mixed-school combination rejected |
| Guardian A opens parent portal | Sees linked School A pupil only | School B/A2 pupil, results, fees and attendance absent |
| Guardian A requests notification/history | School A consent and delivery records only | School B/A2 notifications and messages inaccessible |
| Guardian A attempts payment allocation | School A linked pupil/invoice only | School B/A2 allocation rejected |
| Finance role edits family links | Denied unless explicitly granted | Cross-school link rejected for every role |
| Shared staff switches school | Role and data change to that membership | No role leakage from the other school |
| Suspended/revoked member | Denied after lifecycle change | Denied |
| Suspended school/organisation | Denied according to defined lifecycle policy | Denied |
| Unauthenticated / anon | No protected school data | No protected school data |
| Platform support identity | No implicit school access | Only explicitly approved, time-bounded, audited support session |

For every negative read, assert the row is not returned (not merely hidden by the UI). For every negative write, assert a permission/constraint failure and verify no row, ledger entry, audit side effect or notification was created.


### Communications, notifications and consent

- School A all-parent announcement is delivered only to guardians with active pupil relationships in School A; School B and School A2 guardians receive nothing.
- Selected-recipient publishing rejects a mixed-school guardian list atomically. No partial announcement, recipient, delivery or queue row remains.
- A parent cannot list, open, mark-read or reply to an announcement/thread belonging to another school, even when supplied a valid UUID.
- School A staff cannot list, read, reply to or create a thread for a School B guardian. Broad inbox and readership/history RPCs must return School A records only.
- Notification queue retries and provider callbacks retain immutable school/announcement/guardian attribution; duplicate callbacks are idempotent and cannot reassign a delivery to another school.
- WhatsApp/SMS opt-in and opt-out are independently recorded for each guardian, school and channel. Changing School A consent does not mutate School B consent or historical events.
- Shared Auth identities with guardian relationships in multiple schools see only the selected school's announcements, messages, consent preferences and family records.

### Storage and pupil-photo access

- Keep the `student-photos` bucket private. School A staff can access only photos whose authoritative pupil/object ownership resolves to School A.
- School A cannot list, download, overwrite, upload against, delete or mint signed URLs for School B objects, including when the exact object path or UUID is known.
- Test object path/metadata mismatch, pupil-school mismatch, stale or revoked membership, and attempted upsert/overwrite. Each must fail closed.
- Storage object school attribution must be validated against the pupil record; a folder prefix or client-supplied school ID alone is not proof of ownership.
- Verify signed URL expiry and that a URL cannot be minted after the issuing user's school membership has been revoked.

### Staff administration

- A proprietor or staff manager in School A can list and administer only School A memberships, invitations and role grants.
- School A cannot update, deactivate, resend an invitation for, or reset credentials for a School B staff membership by supplying its ID.
- A single Auth user may hold different roles in School A and School B; changes in one membership do not alter the other.
- Platform support capabilities are separate, explicitly granted, time-bound and audited; a global-looking staff role is not an implicit cross-tenant support grant.

## 5. Database-level invariants

Before executing behavioural tests, the preflight must fail unless:
- control-plane organisation and school tables exist;
- active school membership and school-specific role grant structures exist;
- every school-owned table in the approved ownership manifest has a non-null school key;
- school-owned relationships use same-school composite foreign keys where applicable;
- school-scoped business keys are enforced (for example admission number, invoice number and station code);
- RLS is enabled and policies resolve the active Auth user to a valid school membership;
- helper functions derive identity from `auth.uid()`, validate membership and lifecycle state, and fail closed;
- SECURITY DEFINER routines preserve an empty/locked search path and enforce the same school checks internally;
- no client-supplied school ID, JWT user metadata, local storage value or caller-settable GUC can grant membership;
- guardian account, guardian profile and pupil relationships cannot cross school boundaries;
- storage object ownership and bucket access are school-scoped, with private attendance/QR tables remaining inaccessible directly;
- platform capabilities are distinct from school staff roles.

The final table manifest must be reconciled against all 70 current tables and their foreign-key/RPC/Edge Function dependencies. Do not treat the 11-table preflight subset as the complete ownership inventory.

## 6. Test execution layers

### Layer A — schema and constraints
Check required tenant tables, columns, NOT NULL constraints, unique keys, composite foreign keys, indexes, RLS, grants and policy expressions. Confirm all expected foreign-key relationships are validated.

### Layer B — direct RLS behaviour
Insert synthetic fixtures as the disposable database owner. Then set the JWT subject and switch to the PostgreSQL `authenticated` role for each actor. Query and mutate each school-owned table directly. Verify row filtering and write checks at the database boundary.

The test must use the same JWT claim representation as the local Supabase Auth/PostgREST stack. A SQL-only helper that returns a hard-coded role is not an acceptable substitute.

### Layer C — SECURITY DEFINER RPCs
Inventory all exposed routines that read or mutate pupils, guardians, fees, invoices, payments, accounting, reports, attendance, announcements, communications and notifications. Invoke each routine as School A staff/guardian while supplying known School B IDs. Assert denial or an empty result, and verify no side effects.

Do not invent RPC names in the test suite. Derive the list from the actual post-migration function catalogue and the application/Edge Function call sites.

### Layer D — Edge Functions and storage
Use local Supabase Auth tokens for each synthetic identity. Exercise staff-management, parent-facing, finance and attendance/QR endpoints where applicable. Confirm the caller JWT is forwarded, no service-role bypass is used for user-scoped access, and school IDs are checked server-side. Test storage download/upload/list paths across school boundaries.

### Layer E — lifecycle and regression
Revoke a membership, suspend a membership, suspend a school and suspend an organisation. Repeat the same operations and prove access fails immediately according to the documented policy. Re-run the existing school app, finance, staff audit, guardian registration, QR CORS/auth and backup/restore regression suites.

## 7. Evidence and release gate

The test run must publish:
- commit SHA and migration set tested;
- disposable environment identifier (no secrets);
- fixture counts by school;
- number of direct RLS assertions, RPC assertions, Edge Function assertions and storage assertions;
- explicit positive and negative assertion totals;
- names of failed checks without exposing personal or secret data;
- confirmation that production endpoints were not contacted;
- teardown result.

Release gate: **zero cross-school reads, writes, links, finance allocations, notifications or storage access** across all tested paths. Any failure blocks tenant release. A green schema-only test or green frontend-only test is not sufficient.

## 8. Implementation sequence

1. Complete the 70-table ownership and dependency manifest, including all views, functions, triggers, storage paths and Edge Functions.
2. Reconcile the proposed control-plane design with current unique constraints and foreign keys; preserve existing ABLA UUIDs and data.
3. Build the control plane and membership model additively in a feature branch.
4. Backfill all existing ABLA rows to one synthetic ABLA school in a disposable copy; validate every relationship and count.
5. Add same-school composite constraints and membership-aware helpers/policies in stages.
6. Update and test every RPC, SECURITY DEFINER routine, Edge Function and application write path before enforcing `school_id NOT NULL`.
7. Run this two-school test suite on the disposable environment.
8. Only after all tests pass, prepare a separate production migration/release plan with backup, rollback and reconciliation evidence. Do not apply it to production as part of this test-plan task.

## 9. Current result

**NOT RUN — tenant schema does not exist in the current baseline.**

The latest structural baseline result is `BASELINE_CONFIRMED_SINGLE_SCHOOL_NOT_TENANT_READY`. This document defines the future acceptance gate; it does not claim that multi-school isolation has been implemented or verified.
