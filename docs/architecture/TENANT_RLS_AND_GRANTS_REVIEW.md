# Tenant Review: Row-Level Security, Table Grants and Views

**Review date:** 2026-12-25  
**Source:** Generated live PostgreSQL catalogue export and Supabase security issue report.  
**Status:** Read-only security review. No policy, grant, view, table or user change was made.

## Verified current baseline

- 70 base tables: 61 in `public`, 9 in `abla_private`.
- RLS is enabled on all 70 base tables.
- No base table has FORCE ROW LEVEL SECURITY.
- 118 RLS policies exist across 50 base tables.
- The remaining 20 base tables have RLS enabled but no policies: 11 public tables and all 9 private tables.
- 0 of the 118 current policies contains an explicit `school_id` or `tenant_id` predicate.
- 108 of the 118 policies call the current global `has_staff_role()` helper.
- 34 policies refer directly to `auth.uid()`.
- 25 views are configured with `security_invoker=true`.
- 11 public base tables with no policies also have no direct anon/authenticated table grants in the inspected catalogue; the private schema has no direct anon access. The no-policy pattern is fail-closed and must not be "fixed" with broad policies.

## Tables with RLS enabled but no policies

### Private attendance and QR tables (9)
- `abla_private.attendance_record_events`
- `abla_private.attendance_records`
- `abla_private.attendance_settings`
- `abla_private.attendance_station_operators`
- `abla_private.attendance_stations`
- `abla_private.class_master`
- `abla_private.class_teacher_assignments`
- `abla_private.student_qr_credential_events`
- `abla_private.student_qr_credentials`

These tables are intentionally kept out of direct client access and are reached through reviewed privileged functions. Keep the schema private and preserve the fail-closed policy state unless a specific direct access requirement is designed and tested.

### Public communication and guardian tables (11)
- `public.announcement_notification_attempts`
- `public.announcement_notification_deliveries`
- `public.announcement_recipients`
- `public.guardian_accounts`
- `public.guardian_notification_consent_events`
- `public.guardian_notification_preferences`
- `public.parent_announcement_reads`
- `public.parent_message_reads`
- `public.parent_message_threads`
- `public.parent_messages`
- `public.school_announcements`

These public tables have RLS enabled but no policies, so direct Data API access is denied by RLS. Current parent/staff portal access is mediated through SECURITY DEFINER RPCs. Those RPCs must validate guardian-school relationship, active membership, same-school thread/announcement/recipient IDs and notification consent internally before a second school is introduced.

## RLS policy findings

### RLS-01 — No current policy establishes tenant ownership
All 118 policies are pre-tenant policies. None uses a school/tenant key. Existing staff policies rely heavily on global role checks. A policy that says "authenticated proprietor" is not sufficient in a multi-school platform: it must say "active proprietor membership for this record's school".

### RLS-02 — Global `has_staff_role()` is not a tenant authorisation helper
108 policies call `has_staff_role()`. That helper derives the role from the single global `staff_profiles` record and cannot distinguish the same user being a teacher in one school and administrator in another. Replace its role-resolution contract in a coordinated migration; do not simply add a browser-supplied school ID to its arguments.

### RLS-03 — Parent/guardian tables are intentionally no-policy and RPC-mediated
Guardian accounts, parent message threads/messages, announcements, recipient lists, reads, preferences and consent events are not directly exposed by table policies. Preserve that boundary unless an explicit policy design is approved. Tenant safety must be implemented inside each RPC and the relationships it traverses.

### RLS-04 — Private attendance/QR tables are intentionally no-policy
Private attendance, station and QR credential tables have RLS enabled and no policies. Keep the schema private and keep raw tokens/ciphertext away from general client queries. Add school ownership and server-side membership validation to the privileged RPC/Edge Function path.

### RLS-05 — Security-invoker views depend entirely on underlying table policies
All 25 views use `security_invoker=true`, which is the correct direction and must be retained. However, view definitions such as student balances, family balances, school collections, expense reports, general ledger, trial balance, bank reconciliation and tuition recognition do not establish school boundaries themselves. Underlying base-table RLS and relationship constraints must enforce tenant isolation for every join and aggregate.

### RLS-06 — FORCE RLS is not enabled
No base table currently has FORCE RLS. Table owners and roles with BYPASSRLS may bypass ordinary RLS. The migration design must explicitly document the function owner/execution context and decide where FORCE RLS is appropriate. Do not enable it indiscriminately: SECURITY DEFINER trigger/RPC behaviour, service-role workers and existing operational flows must be tested first.

### RLS-07 — An anon policy remains on school calendar events
The `school_calendar_events` table has a parent-read SELECT policy whose role list includes `anon`. The current catalogue also shows anon table privileges removed from the public schema, so the policy alone does not grant access. Keep the no-anon-grant baseline and re-evaluate this legacy policy as part of the parent portal redesign; do not re-grant anon table access.

## Recommended tenant-aware policy pattern

The final implementation should use a trusted server-side membership resolver, with the requested school context validated against `auth.uid()` and an active membership record. For each table:
- SELECT must prove that the row belongs to a school where the user has the required active membership or explicit guardian relationship.
- INSERT must prove the new row's school and every referenced parent record are in that same school.
- UPDATE must validate both the existing row (`USING`) and the new row (`WITH CHECK`) so a row cannot be reassigned to another school.
- DELETE must be limited to the role and lifecycle actions allowed in that school.
- Platform-owner/support permissions must be separate, narrowly scoped and audited.
- Private tables remain inaccessible to browser roles unless a reviewed use case requires a specific policy.

Do not implement one broad policy across all tables. Pupil, guardian, finance, attendance, academic, communications and platform control-plane tables have different access semantics.

## Required automated policy tests

1. For each of the 70 tables, test anon, authenticated School A, authenticated School B and platform operator access.
2. Test direct Data API SELECT/INSERT/UPDATE/DELETE, including UPDATE with changed `school_id`.
3. Test direct RPC access to every SECURITY DEFINER routine.
4. Test a valid user with two school memberships and different roles.
5. Test suspended membership while JWT remains unexpired.
6. Test guardian relationship removal and a guardian with pupils at two schools.
7. Test every view's totals and joins against synthetic records in two schools.
8. Test storage objects, notification deliveries and queue worker operations.
9. Test trigger execution under the intended function owner and verify audit/immutability triggers still work.
10. Verify no broad anon grants or public bucket access are introduced.

## Release gate

**The current RLS model is single-school and is not ready for shared multi-school deployment.** The correct next implementation step is a controlled development/test environment and an authoritative membership resolver, followed by per-domain policies and two-school tests. Do not enable broad policies, FORCE RLS, or revoke all authenticated function execution as a shortcut.
