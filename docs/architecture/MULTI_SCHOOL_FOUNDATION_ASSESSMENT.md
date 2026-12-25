

## 9. Additional access-path findings

### Tables with no direct public policies

A targeted grant check found 11 public tables with RLS enabled, no RLS policies and no direct table privileges for either `anon` or `authenticated`:

- `announcement_notification_attempts`
- `announcement_notification_deliveries`
- `announcement_recipients`
- `guardian_accounts`
- `guardian_notification_consent_events`
- `guardian_notification_preferences`
- `parent_announcement_reads`
- `parent_message_reads`
- `parent_message_threads`
- `parent_messages`
- `school_announcements`

This is currently fail-closed at the direct table-grant layer. Do not add broad policies to these tables. Before tenant rollout, review each RPC or trusted server workflow that reads or writes them and enforce the tenant boundary there.

### Storage

The only bucket found is `student-photos`, configured as private, with a 20 MiB limit and JPEG, PNG and WebP MIME types. Four policies currently use `has_staff_role` with global ABLA roles for read, upload, update and delete. Replace this with school-scoped membership checks and school-prefixed object paths only as part of a tested storage migration. Keep the bucket private.

### Edge Functions

Three active Edge Functions were found, all configured with JWT verification enabled:

- `lesson-plan-ai` (version 1)
- `staff-management` (version 5)
- `attendance-qr` (version 8)

JWT verification proves that a request carries a valid token; it does not establish the caller's school membership. Each function must independently validate active school membership and ownership of referenced records before multi-school release.

### Migration history

The live migration history contains 31 migrations through `20261224084414_remove_anon_access_to_public_tables_and_sequences`. Tenantisation must be delivered as new forward-only migrations with explicit rollback/containment plans; do not rewrite applied migration history.

## 10. Updated next engineering deliverable

Generate a version-controlled manifest from live catalog metadata with one entry per table, view, foreign key, RLS policy, storage policy and callable privileged function. Include the three Edge Functions and their tenant-authentication review status. The manifest must be regenerated and diffed before each tenant migration so newly added tables or RPCs cannot escape the ownership review. No production schema changes should be made until this inventory and the migration dependency order are reviewed.
