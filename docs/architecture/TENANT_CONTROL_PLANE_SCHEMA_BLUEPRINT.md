# Candidate Multi-School Control-Plane and Membership Schema Blueprint

**Status:** Design blueprint for review; not an executable migration.  
**Date:** 2026-12-25  
**Database changes:** None. This document does not create tables, policies, functions or data.

## 1. Recommended architecture decision

Use:
- one global Supabase Auth identity per person;
- one OWMEN GROUP organisation record per customer organisation;
- one or more school records under each organisation;
- school-specific staff profiles and memberships;
- school-specific guardian profiles and Auth-to-guardian links;
- school-owned pupils and operational records;
- separate OWMEN GROUP platform memberships and audit records;
- versioned global curriculum references plus school-owned framework/subject content.

A user may hold several memberships and different roles across schools. A guardian's relationships and consent remain school-scoped. A school proprietor is not a platform operator.

## 2. Candidate control-plane entities

These are candidate names and contracts; final names must be reconciled with current migrations and application code.

### `platform_organisations`
- `id uuid primary key`
- `organisation_code text unique not null`
- `legal_name text not null`
- `display_name text not null`
- `status text not null` (e.g. trial, active, suspended, closed)
- `country_code text not null`
- `created_at`, `updated_at`
- created/updated actor references

One organisation may own multiple schools. Do not use a school name or slug as the stable tenant key.

### `schools`
- `id uuid primary key`
- `organisation_id uuid not null references platform_organisations(id)`
- `school_code text not null`
- `slug text not null`
- `name text not null`
- `status text not null`
- `country_code text not null`
- `timezone text not null`
- `default_currency char(3) not null`
- `created_at`, `updated_at`
- unique `(organisation_id, school_code)`
- unique `(organisation_id, slug)`
- unique `(organisation_id, id)` for composite child references where required

A school ID is the tenant boundary. School status and organisation status must be checked by membership validation.

### `platform_memberships` and `platform_membership_capabilities`
- `platform_memberships`: `id`, `user_id`, `status`, effective dates, invitation/approval/audit metadata.
- `platform_membership_capabilities`: explicit capability grants such as tenant provisioning, subscription administration, service diagnostics and approved support-session initiation.

Do not put platform operator roles in `staff_profiles` or `school_memberships`. Platform support access to school content must be separately approved, time-bounded and audited.

### `school_memberships`
- `id uuid primary key`
- `school_id uuid not null`
- `user_id uuid not null references auth.users(id)`
- `status text not null` (invited, active, suspended, revoked, ended)
- `valid_from timestamptz`, `valid_until timestamptz`
- invitation, activation, suspension and revocation provenance
- `created_at`, `updated_at`
- unique `(school_id, user_id)` if the design permits one membership per user per school
- unique `(school_id, id)` for composite FK targets
- FK `school_id` to `schools(id)`

Recommended membership model: one membership per user per school, with multiple role grants rather than a single global role. If one person has two operational profiles at one school, that should be modelled explicitly and not by duplicate ungoverned membership rows.

### `school_membership_roles`
- `school_membership_id uuid not null`
- `school_id uuid not null`
- `role_code text not null`
- `granted_by uuid`, `granted_at timestamptz`
- `revoked_by uuid`, `revoked_at timestamptz`
- unique `(school_membership_id, role_code)`
- composite FK `(school_id, school_membership_id)` to `school_memberships(school_id, id)`

A controlled role catalogue should define role capabilities. Never accept a role code from browser input without checking the grantor's permission to assign it.

### `school_subscriptions`
- `id uuid primary key`
- `school_id uuid not null`
- `plan_code text not null`
- `status text not null`
- `starts_at timestamptz`, `ends_at timestamptz`
- `billing_customer_reference text` (provider reference only; no card/bank secrets)
- `entitlements jsonb` only for non-authoritative presentation/cache if possible; authoritative entitlements should be structured
- audit fields and timestamps

Subscription status must not silently alter or delete school data. Define grace, read-only, export and offboarding rules separately.

## 3. Staff and guardian model

### Staff
- Keep `auth.users` as global identity.
- Treat `staff_profiles` as a school-owned employment/profile record with `school_id`.
- Add a membership link or enforce a unique `(school_id, user_id)`.
- Preserve existing `staff_profiles.id` values and every downstream FK during migration.
- Move role and active/suspended state to `school_memberships` / `school_membership_roles` as the authoritative permission source.
- Retain legacy profile role/status columns only as a compatibility projection during staged migration; remove them later after every function and UI guard is updated.

Do not drop the existing UNIQUE(`user_id`) constraint until all FKs referencing `staff_profiles(user_id)`, attendance station/operator records, class assignments, Edge Functions and application lookups have been migrated.

### Guardians
- Treat `guardians` as a school-owned guardian profile/contact record with `school_id`.
- Treat `guardian_accounts` as the school-specific link from global `auth.users` to that guardian profile.
- Preserve current guardian and guardian-account IDs.
- Replace global unique assumptions with school-scoped uniqueness only after all parent portal, finance, announcement and messaging functions are updated.
- Keep `student_guardians` school-owned and add composite FKs to both pupil and guardian profile.
- Keep communication consent and notification preferences school-specific by default. If any preference is intended to be global, define it separately and document the legal/product basis.

## 4. Ownership model for the 70 existing tables

The refined ownership manifest now classifies:
- 59 public school-owned tables, including staff profiles, guardian profiles/accounts and school audit;
- 9 private school-owned attendance/QR tables;
- 2 hybrid curriculum tables that require row-level scope classification.

The hybrid curriculum decision is based on live records:
- one Ghana NaCCA Standards-Based Curriculum framework;
- one ABLA-specific Early Childhood Development framework;
- 31 curriculum subjects across subjects, learning areas and developmental areas.

Recommended curriculum design:
- platform reference frameworks/subjects are versioned, immutable and read-only to schools;
- school frameworks/subjects carry `school_id`;
- subject scope is inherited from its framework;
- class-subject offerings are always school-owned;
- a school may activate a global reference subject without owning or editing the global reference row;
- school customisations are stored as school-owned overrides, not updates to shared reference rows.

Do not add a nullable `school_id` to the two curriculum tables and assume all existing rows are global. ABLA's ECD framework must remain ABLA-owned.

## 5. School ownership columns and relational constraints

For every school-owned base table:
1. Add `school_id uuid` as nullable during the additive/backfill phase.
2. Create `UNIQUE (school_id, id)` or the appropriate existing composite unique key.
3. Backfill every existing ABLA row to the ABLA school ID.
4. Reconcile nulls, orphan rows and duplicate business keys.
5. Add composite FKs for school-owned references, e.g. `(school_id, student_id)` → `students(school_id, id)`.
6. Validate all new constraints.
7. Add school-scoped unique business keys such as admission number, invoice number, accounting year/period code and station code.
8. Make `school_id` NOT NULL only after all write paths stamp the verified school.
9. Add indexes for school filters and composite FKs based on actual query plans.

Do not add `school_id` to global Auth identity records or platform control-plane records. For global actor references, record the Auth user and the school membership/profile that authorised the action.

## 6. Membership resolver and RLS strategy

Recommended default: each client operation supplies a requested school ID, but the database treats it only as a selector and validates it against `auth.uid()` and the active membership record.

A stable helper contract may be:
- `user_has_school_role(p_school_id uuid, p_required_roles text[])`
- `user_has_school_capability(p_school_id uuid, p_capability text)`
- `user_is_school_guardian(p_school_id uuid, p_guardian_id uuid)`
- `user_has_platform_capability(p_capability text)`

These are behavioural contracts, not approved function names/signatures.

Requirements:
- derive identity from `auth.uid()`;
- read active membership and role grants from database records;
- check school and organisation lifecycle status;
- fail closed for missing, expired, suspended or revoked membership;
- never trust JWT user metadata, local storage, URL parameters or a client-settable PostgreSQL GUC as authority;
- validate the owning school of every record ID supplied to a privileged RPC;
- keep platform membership checks separate from school membership checks.

For RLS, each school-owned row must be checked against the row's `school_id`. UPDATE policies must validate both old and new row ownership. INSERT policies must reject a spoofed school ID. Guardian policies must validate the school-specific guardian account and pupil relationship.

The exact implementation must avoid RLS recursion and privilege escalation. Do not blindly use SECURITY DEFINER for the helper; choose and test the narrowest execution context that can safely read membership rows. If SECURITY DEFINER is required, keep it in a non-exposed schema, set a fixed search path, schema-qualify all objects, use explicit ACLs and test direct invocation.

## 7. Audit and platform support

- Add `school_id` to school audit events only when it can be derived from trusted source rows.
- Preserve existing audit row IDs and historical provenance.
- Create a separate `platform_audit_logs` for organisation, school, subscription, provisioning, support-session and platform security events.
- Record actor, capability, target, timestamp, request/correlation ID and support reason.
- Platform operators should not automatically read pupil or finance data. Use approved, time-limited support grants with automatic expiry and audit.

## 8. Implementation and release order

1. Finalise organisation/school registry and role/capability matrix.
2. Create an isolated synthetic two-school test environment.
3. Create platform registry and ABLA school record.
4. Create membership and role grants; backfill ABLA staff without changing current access.
5. Create school-specific guardian profiles/accounts and backfill ABLA relationships.
6. Add school ownership to pupils, classes, terms, calendars and academic data.
7. Add school ownership to finance/accounting, settings, numbering and event queue.
8. Add school ownership to private attendance/QR, stations, operators and credentials.
9. Add school ownership to communications, notification queues, audit and storage.
10. Resolve hybrid curriculum scope and backfill NaCCA versus ABLA ECD content.
11. Add composite constraints, indexes and per-domain RLS policies.
12. Update all SECURITY DEFINER RPCs, triggers, views, Edge Functions and frontend direct writes.
13. Run the complete two-school negative test suite and ABLA regression reconciliation.
14. Only then activate a second real school.

## 9. Explicit non-goals

This blueprint does not:
- create or alter production tables;
- add tenant columns;
- alter RLS or function grants;
- change staff roles or guardian account relationships;
- enable a second school;
- migrate, merge or deduplicate personal records;
- enable subscription enforcement or platform support access.

**Release gate:** this blueprint must be reconciled with the live foreign-key register, function register, trigger register, storage policies and application route review before executable migrations are authored.
