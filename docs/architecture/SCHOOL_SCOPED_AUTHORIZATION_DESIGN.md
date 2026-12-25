# School-Scoped Authorisation Design — OWMEN GROUP / ABLA 360

**Status:** Proposed architecture; review required before implementation.
**Snapshot:** 2026-12-25
**Branch:** `feature/multi-school-foundation-assessment`
**Database changes:** None. This document does not create tables, alter policies, change users or migrate data.

## 1. Purpose and design decision

OWMEN GROUP is the platform owner. Each customer school is an independently isolated tenant. ABLA is the first school tenant and must retain its existing users, pupil records, guardian relationships, finance history, QR credentials and access behaviour throughout a controlled migration.

The authorisation model must separate four things that the current single-school design combines:

1. **Login identity** — the Supabase Auth user (`auth.users.id`).
2. **Organisation and school** — the commercial customer and the schools it operates.
3. **Membership / relationship** — what a person is permitted to do at one school (or which pupils a guardian is linked to).
4. **Platform authority** — OWMEN GROUP operations over the service, distinct from school-level permissions.

A valid login is not permission to access a school. A school ID supplied by a browser is a requested context, not proof of membership.

## 2. Verified current-state facts

The live schema review for this design confirmed:

- `public.staff_profiles` currently contains `id`, `user_id`, `full_name`, `role`, `is_active`, `created_at` and `updated_at`. It has no school key.
- Current active staff role values observed are `proprietor` (1 row) and `teacher` (2 rows). All three observed staff profiles are active. This is a snapshot, not a complete future role catalogue.
- `public.guardian_accounts` contains `id`, `guardian_id`, `user_id`, `is_active`, `created_by` and `created_at`; it has no school key. One active account was observed.
- `public.student_guardians` links `student_id` to `guardian_id`, but the relationship has no explicit school key.
- `public.students` has no `school_id` or `tenant_id`.
- The existing `public.has_staff_role(required_roles text[])` helper resolves a global active staff profile and role. It is not a school-membership check.
- The current database contains no tenant registry or school-membership model. The ownership and function reviews document additional dependent RPC, RLS, finance, storage and Edge Function work.

These facts mean the current model must not be treated as already multi-tenant. Existing roles and rows must be mapped deliberately during the ABLA backfill.

## 3. Target authority domains

### 3.1 Platform control plane

Proposed platform-owned records (names are conceptual and must be reconciled against all migrations before implementation):

- `platform_organisations` — customer/legal organisation and commercial owner relationship.
- `schools` — tenant registry; each school belongs to one organisation.
- `platform_memberships` or an equivalent restricted authority registry — explicit OWMEN GROUP platform operators and their limited capabilities.
- `school_subscriptions` — plan, entitlement, lifecycle and billing status.
- `platform_audit_logs` — immutable record of platform-level support, provisioning, access and commercial actions.

Platform roles must not be stored as ordinary school roles. A school proprietor is not automatically a platform operator. A platform operator does not automatically become a school proprietor or gain unrestricted access to school data.

Platform actions should be narrowly capability-based (for example, provision tenant, manage subscription, view service health, initiate a documented support session). Access to customer content for support must be time-bound, purpose-bound, approved where appropriate, logged, and separately revocable. Routine support should use metadata and diagnostics rather than pupil or finance content.

### 3.2 Global identity

Supabase Auth remains the source of authenticated identity. One `auth.users.id` may represent a person who works at more than one school and/or is a guardian at one or more schools.

Do not duplicate Auth accounts merely because a person belongs to multiple schools. Do not use email address, phone number, display name, or a browser-provided user ID as the authority key. Use the verified `auth.uid()` identity and explicit relationship records.

Personal identity/contact data may need a later privacy/data-model review. Do not assume the current `guardians` table can safely become a global cross-school directory without separating identity from school-specific contact, consent and relationship data.

### 3.3 School membership

Proposed `school_memberships` (conceptual):

- stable membership ID;
- `school_id`;
- `user_id` referencing the Auth identity;
- school-scoped role or role-grant relation;
- status such as invited, active, suspended, revoked;
- effective dates and invitation/activation provenance;
- created/updated actor and timestamps;
- optional staff-profile reference during migration.

A person can have multiple membership rows for different schools. A membership is active only when its status and effective dates permit access and the referenced school/organisation is enabled.

Use a constrained role catalogue or role-grant model rather than accepting arbitrary client-supplied role strings. Role names and permission matrices must be finalised against the actual application routes and RPCs before migration.

Candidate school roles include proprietor, administrator, finance, teacher and other narrowly scoped operational roles where required. The currently observed values `proprietor` and `teacher` must be mapped explicitly; do not silently rename or discard them. Finance and administrator roles are design candidates, not a claim that these values were found in the current live staff table.

Prefer permissions/capabilities behind a versioned role matrix. A role must not implicitly inherit every permission of a higher role unless that inheritance is explicitly documented and tested.

### 3.4 Guardian-school relationship

Guardian identity is not the same thing as guardian authority at a school.

A guardian can be related to pupils at multiple schools, but access is granted only through the active school-specific guardian relationship and pupil links. The model must preserve:

- school-specific guardian account activation;
- pupil-to-guardian relationship and primary/contact permissions;
- school-specific communication preferences and consent evidence;
- school-specific financial visibility;
- the ability to revoke one school's access without revoking access at another school.

A global login must never cause the parent portal to aggregate children, invoices, receipts, messages or announcements across all schools by default. The active school context and every pupil/financial relationship must be validated.

## 4. School context and session handling

The user interface may let a person choose one of their schools, but the selection is only a request. Every database operation must independently verify the authenticated user and current active membership.

### Preferred request contract

- On login, the application asks the server for the schools the user may access.
- The list is derived from active membership/guardian relationships, not from client storage or JWT user metadata.
- The user selects a school; the client sends the selected school ID to a dedicated context-selection RPC.
- That RPC verifies `auth.uid()`, the active membership or guardian relationship, school status and any required role before recording the context.
- All subsequent protected operations resolve the current context from a server-controlled record tied to the authenticated identity and, where supported and verified, the current Auth session identifier.
- A context-selection failure clears or leaves no active school context. There is no fallback to the first school, ABLA, a remembered browser value or a global role.
- Switching schools revalidates access and changes the context atomically. It must not reuse a prior school's cached records or permissions.

The implementation must verify the exact Supabase JWT session identifier claim and lifecycle behaviour against current Supabase documentation before relying on it. If a reliable session binding is unavailable, protected RPCs must receive a school ID and validate membership for every call, and the RLS strategy must not trust a caller-settable PostgreSQL setting as proof of school membership.

### Security rules

- Never authorise using `raw_user_meta_data`, `user_metadata`, browser local storage, route parameters, or a client-supplied role.
- Do not rely on stale JWT role or school claims for revocation-sensitive decisions.
- Do not treat `auth.role() = 'authenticated'` as user identity; use the `TO authenticated` policy clause and verify `auth.uid()`.
- Do not trust a custom PostgreSQL GUC set by the client as an authorised tenant context.
- Fail closed when context is absent, ambiguous, expired, suspended, revoked or inconsistent.
- Membership changes must take effect on the next protected database operation, not wait for a long-lived JWT role claim to expire.

## 5. Database authorisation contract

The final SQL signatures and schemas are implementation decisions, not established names. The following describes required behaviour.

### 5.1 Read-only membership resolution

A restricted helper equivalent to `current_user_has_school_access(school_id, required_capabilities)` must:

1. Require non-null `auth.uid()`.
2. Resolve the current server-validated school context or validate the explicit requested school.
3. Check the user has an active, effective membership (or the appropriate guardian-school relationship).
4. Check the school and organisation are active and not blocked by platform lifecycle controls.
5. Resolve role permissions from trusted database records.
6. Return false / no rows for every missing, suspended, revoked or ambiguous condition.

Separate helpers should exist for staff membership, guardian relationship and platform authority. Do not combine them into one broad "is admin" predicate.

### 5.2 Record ownership validation

For every RPC, trigger, worker and policy that accepts a record ID:

- Resolve the record's owning school from the database.
- Verify the caller has the required capability at that same school.
- Verify every referenced pupil, guardian relationship, class, term, staff membership, invoice, payment, journal, station, calendar day, message, attachment and queue item belongs to the same school.
- Reject cross-school combinations even if the caller is a member of both schools, unless a documented platform-level workflow explicitly requires otherwise.
- Stamp school ownership on new records from the verified context, never from a client-provided value alone.
- Ensure child rows inherit/validate ownership through composite foreign keys or equivalent enforced constraints.

An ID belonging to another school must not become accessible merely because a user can guess or obtain its UUID. Return a consistent not-found/denied response that does not disclose whether another tenant owns the ID.

### 5.3 RLS and grants

RLS is a mandatory database boundary, not a substitute for RPC validation.

- Every exposed school-owned table must have RLS enabled and explicit least-privilege grants.
- Policies must check school membership and record ownership for each operation.
- UPDATE policies require both a correct `USING` predicate and `WITH CHECK` predicate to prevent moving rows between schools.
- INSERT policies must prevent spoofing another `school_id`.
- Do not add blanket policies to the 11 currently fail-closed public tables identified in the foundation assessment.
- Keep private operational tables in `abla_private` non-exposed; apply appropriate defence-in-depth controls and validate all privileged access paths.
- Preserve the existing `security_invoker = true` setting on all 25 views. Review underlying RLS and grants for every view; no report may aggregate across tenants.
- Review storage object policies and path ownership; a school prefix is a namespace, not authorisation by itself.
- Keep service-role credentials server-side. Edge Functions must verify the user and school membership themselves before privileged work.

### 5.4 SECURITY DEFINER functions

The existing project has many SECURITY DEFINER routines. They require individual review; do not blanket-revoke, blanket-convert to SECURITY INVOKER, or grant new execute rights to make the migration easier.

Any retained SECURITY DEFINER function must have:

- a documented reason it needs elevated privileges;
- explicit authenticated identity checks where user initiated;
- a fixed safe search path (the reviewed routines already use `SET search_path = ''`);
- schema-qualified object references;
- explicit EXECUTE ACLs, including removal of unintended PUBLIC/anon access;
- tenant membership and same-school record validation inside the function body;
- an audit event with actor, school, action and relevant source identifiers;
- negative cross-tenant tests.

Internal worker functions should not be exposed as general client-callable RPCs.

## 6. Migration compatibility: current staff model

The current `staff_profiles` and `has_staff_role(required_roles text[])` are global single-school constructs. They cannot remain the final authorisation authority once more than one school is active.

Safe transition requirements:

1. Inventory every caller of `has_staff_role`, every staff-profile read, and all route guards before changing its semantics.
2. Establish the platform organisation and school registry in a reviewed migration.
3. Create an explicit ABLA school record and map every existing active staff profile to an ABLA membership, preserving its current role and Auth user ID.
4. Preserve staff profile IDs and history unless a separately reviewed migration proves a safe mapping.
5. Reconcile duplicate, inactive, orphaned or conflicting profiles before backfill; do not infer missing memberships from email or browser state.
6. Introduce school-aware helpers and update one dependency family at a time.
7. Keep a temporary compatibility layer only while ABLA is the sole enabled tenant, with an explicit removal milestone. It must not authorise a second school through the old global role helper.
8. Replace the global helper's call sites and test them before enabling another tenant.
9. Remove compatibility only after code, database functions, policies, storage, Edge Functions, workers and operational procedures no longer depend on it.

Do not update the production `has_staff_role` function in this design stage.

## 7. Invitations, lifecycle and revocation

- A school proprietor/administrator may invite a person only into their own school and only for roles they are allowed to grant.
- Invitation tokens must be random, single-use, expiring, hashed at rest where applicable, and bound to the intended school, email/identity and role grant.
- Accepting an invitation must verify the signed-in identity matches the invitation's permitted recipient or use a documented secure account-linking process.
- A school cannot grant platform roles.
- Membership activation, role changes, suspension and revocation must be audited.
- Suspension/revocation must immediately block database access through membership checks even if a JWT has not yet refreshed.
- Removing a user from one school must not delete their Auth identity or memberships at other schools.
- Deleting a person or school must be a separate lifecycle workflow with retention, legal hold, export and backup considerations.

## 8. Audit and platform support

Maintain distinct audit domains:

- **School audit:** actions performed within a school, attributed to the school, actor, capability, source record and timestamp.
- **Platform audit:** OWMEN GROUP provisioning, subscription, operator access, support sessions, security changes and platform administration.

Never accept the school ID in an audit payload as authoritative. Derive it from the validated operation/context and persist the source record relationship. Audit records should be append-only for ordinary users. A platform operator's support access to school content must create a platform audit event and a corresponding school-visible/support audit record where appropriate.

## 9. Required two-school acceptance tests

Before enabling a second real school, create synthetic School A and School B, with separate users and test records. Run the tests through both direct database/API paths and application workflows.

| Scenario | Expected result |
|---|---|
| School A teacher reads School A class | Allowed for assigned capability |
| School A teacher reads School B class by guessed UUID | Denied / not found |
| User is teacher at A and finance at B | Role at A never grants finance at A |
| User switches A to B | Context changes only after B membership is verified |
| Suspended A membership with an old JWT | A access denied immediately |
| Revoked A membership but active B membership | A denied; B remains available |
| Browser tampers with school ID or role | No privilege change; request denied or revalidated |
| User edits `user_metadata` role/school claims | No authorisation effect |
| Guardian has children at A and B | Each school's portal returns only its own children and records |
| Guardian account at A is disabled | A portal denied; B relationship unaffected |
| Guardian tries another school's invoice/payment UUID | Denied / not found |
| School administrator attempts to grant platform operator | Denied |
| Platform operator uses provisioning capability | Only permitted platform operation; audited |
| Platform operator attempts routine pupil/finance access | Denied absent an approved, time-bound support grant |
| Unauthenticated / anon caller invokes protected RPC | Denied |
| User supplies another school's pupil, term, invoice or station ID | Same-school validation rejects the combination |
| Queue worker processes mixed-school events | Each event is processed only under its validated school; no cross-school joins |
| Financial report view aggregates balances | Only the active/authorised school is visible |
| Storage object path is changed to another school prefix | Denied by membership and object ownership checks |
| School A user queries platform audit/control-plane tables | Denied |
| School is suspended or subscription blocks service | Tenant access follows explicit platform lifecycle policy and is audited |

Tests must cover SELECT, INSERT, UPDATE, DELETE, RPC execution, view access, storage operations, Edge Functions and background workers. A zero-row result and an explicit permission error are both valid deny outcomes; tests must also prove the protected target row remains unchanged.

## 10. Delivery sequence and release gates

1. **Complete inventory:** machine-verifiable table/view/FK/policy/function/trigger/grant/storage/Edge Function manifest. Diff it against the existing ownership map.
2. **Complete authorisation review:** all privileged routines, all policies, all views, all trigger paths, all workers and all app route guards.
3. **Approve target model:** resolve global identity versus school profile, membership roles, guardian relationship model, platform operator capabilities and active-context mechanism.
4. **Build synthetic test harness:** two schools, multi-school staff, guardians, finance and storage fixtures; prove negative cases before touching ABLA.
5. **Registry migration:** create platform organisation and school registry with rollback/containment plan; no second school activated.
6. **ABLA backfill:** map existing users, pupils, guardian links, settings and operational records to ABLA with count and referential-integrity reconciliation.
7. **Enforce tenant boundaries:** update RLS, grants, functions, triggers, views, storage, Edge Functions, queues and application guards in dependency order.
8. **Regression and security gate:** ABLA workflows and financial balances/references unchanged; all two-school negative tests pass.
9. **Commercial pilot:** only then provision a synthetic or controlled second tenant and verify onboarding, subscription, support and offboarding.

No real second school should be onboarded until all release gates are signed off.

## 11. Open design decisions (must be resolved before schema implementation)

- Whether a school is always a one-to-one tenant under an organisation or an organisation may own multiple schools (the target supports one organisation to many schools).
- Whether school roles are a single role per membership or multiple explicit role grants. Prefer explicit grants if staff need combined duties, but verify application complexity.
- Whether guardian accounts become a distinct guardian-school membership table or a school-scoped extension of the current account model.
- Whether staff profile details remain in `staff_profiles` as a school profile or are split into global person identity and school-specific staff profile.
- Exact session-bound active-school context implementation and its token/session invalidation behaviour.
- Platform support access approval, time limit, permitted data scope and customer notification policy.
- School subscription suspension behaviour, grace periods, data export and read-only access rules.

## 12. References

- Supabase Row Level Security guide: https://supabase.com/docs/guides/database/postgres/row-level-security
- Supabase security guidance: https://supabase.com/docs/guides/security
- Project ownership map: [SCHOOL_OWNERSHIP_MAPPING.md](SCHOOL_OWNERSHIP_MAPPING.md)
- Function boundary review: [TENANT_FUNCTION_REVIEW.md](TENANT_FUNCTION_REVIEW.md)
- Finance boundary review: [TENANT_FINANCE_FUNCTION_REVIEW.md](TENANT_FINANCE_FUNCTION_REVIEW.md)
- Foundation assessment: [MULTI_SCHOOL_FOUNDATION_ASSESSMENT.md](MULTI_SCHOOL_FOUNDATION_ASSESSMENT.md)
