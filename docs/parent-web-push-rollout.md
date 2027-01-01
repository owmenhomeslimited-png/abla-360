# ABLA 360 Parent PWA Web Push — staged implementation

## Current position
- Parent Portal installation foundation and service-worker notification display/click handling are already merged.
- The main service worker displays fixed, generic lock-screen content and opens only the Parent Portal.
- This branch stages subscription management, consent auditing, a durable announcement outbox, and authenticated server-side dispatch.
- The subscription function and announcement dispatcher are staged source code only: no Parent Web Push Edge Function is deployed, no migration is applied, and no VAPID/internal secret or production delivery is configured.

## Security and account lifecycle
- The browser never writes push endpoints or encryption keys directly to public tables.
- The subscription Edge Function verifies the caller's Supabase session, then calls the secured `parent_portal_my_children` RPC and confirms exactly one active guardian-account link.
- Subscription is refused if no non-test linked pupil is active.
- A parent with one withdrawn child and another active child retains access and notification eligibility.
- Before dispatch, the server rechecks announcement publication/audience, current selected recipients, active guardian account and at least one active non-test linked pupil. If no active linked pupil remains, it revokes the guardian's active push subscriptions and cancels the queued delivery.
- Push payloads and service-worker lock-screen content remain generic. Detailed attendance, financial, academic and announcement information stays behind Parent Portal sign-in.
- Parents must explicitly opt in using the in-portal button; disabling notifications revokes the endpoint and records an opt-out audit event. Subscription endpoints are limited to 2,048 characters, restricted to approved browser push-service HTTPS hosts, and require bounded base64url-encoded key material. If enable-consent auditing fails, the function checks that the just-created/refreshed endpoint was successfully revoked before reporting the device disabled.
- Only school-announcement notifications are currently connected. Private messages, attendance, finance and academic notification dispatchers are not implemented.

## Live database blocker
The live database reports 46 applied migrations through 20261228205135. The current `main` branch contains 30 migration files; this parent-push feature branch contains 31, including the one staged push migration. Comparing exact version/name pairs against the feature branch shows 11 matches, 35 live records without an exact source file, and 20 branch files not present in live history. One of those 20 is the new, unapplied push migration; the other 19 are pre-existing repository files absent by exact version/name. Some mismatches may have semantic counterparts, but none should be treated as reconciled without comparing original SQL and live effects. Do not apply the staged migration until the complete baseline has been reconciled and the exact live schema reviewed. Do not reset or recreate the production database.

## Remaining before activation
1. Obtain and review an authoritative schema-only export; reconcile the live migration baseline and all application-owned dependencies.
2. Rebuild the complete schema in a disposable local PostgreSQL/Supabase environment and verify migration compatibility, RLS, grants, triggers, functions, views, constraints and indexes. The current PostgreSQL CI fixture is synthetic and is not a full production-schema restore.
3. Configure VAPID keys, VAPID subject and a high-entropy `PARENT_PUSH_INTERNAL_TOKEN` only in an approved non-production environment's secret store.
4. Deploy the staged functions and migration to that non-production environment only after the full restore rehearsal passes.
5. Configure and monitor a trusted server-side scheduler for the announcement dispatcher; never invoke it from browser code.
6. Exercise real provider responses and end-to-end Android Chrome and installed iOS Safari PWA flows, including opt-in/out, denied permission, expired endpoints, multi-device partial delivery, withdrawn-child and active-sibling cases.
7. Extend event integration to private messages, attendance, finance and academic notifications only after each event's authorisation and privacy rules are reviewed.
8. Keep production migration, secrets, deployment and release behind a separate explicit approval and a verified rollback plan.

## Staged sender behaviour
- The sender accepts only a guardian ID and an allow-listed notification category from a trusted server-side caller.
- It authenticates using a dedicated high-entropy internal token stored as a Supabase Edge Function secret; no token is included in browser code.
- It rechecks the active guardian account and at least one linked pupil with `enrolment_status = Active` immediately before delivery.
- If all linked pupils are withdrawn, it revokes the guardian's active push subscriptions. If a sibling remains active, delivery remains enabled.
- Push content is deliberately generic; detailed school, financial and academic information stays inside the authenticated Parent Portal.
- HTTP 404/410 endpoints are revoked. Transient failures are rescheduled with bounded exponential backoff; each delivery is limited to five attempts.

## Current live Edge Function inventory
The live Supabase project currently has three active Edge Functions: `staff-management`, `lesson-plan-ai`, and `attendance-qr`. No parent push subscription or sender function is deployed. Do not replace or modify those existing functions as part of this rollout.


## Announcement delivery implementation staged

- The staged migration now creates an idempotent `guardian_web_push_deliveries` outbox and an AFTER INSERT / status-change trigger for published announcements.
- Recipients are queued only when their guardian account is active and they have at least one linked active, non-test pupil. Enrolment status matching is case/whitespace tolerant, and test/demo/sample markers are matched as whole words to avoid excluding legitimate names such as “Contest”. The selected-parent audience is restricted to the announcement's explicit recipient list.
- `parent-web-push-dispatch-announcements` is a server-only dispatcher protected by a high-entropy `PARENT_PUSH_INTERNAL_TOKEN`. It atomically claims queued rows, rechecks publication status, active guardian account and active linked pupils at send time, and revokes device subscriptions when no active pupils remain.
- It sends generic lock-screen text only; no pupil names, attendance details, financial information or announcement body is included. The service worker independently ignores payload text and displays its fixed generic notification.
- HTTP 404/410 device endpoints are revoked. Queue results distinguish sent, no-device, cancelled and failed outcomes.

## Still not activated

- The staged migration has not been applied.
- Neither push Edge Function has been deployed.
- No VAPID key pair or internal dispatch token has been configured.
- No scheduler or trusted server-side caller has been connected to invoke the dispatcher. The dispatcher must not be called from browser code.
- Attendance, finance, private-message and academic events are not yet wired. Announcement publishing is the first staged event only.
- A `sent` result means the push service accepted the request, not proof that the parent opened or saw the notification.


## Queue reliability added on the feature branch

- A service-role-only database claim function uses row locks and `SKIP LOCKED` to prevent concurrent dispatchers from claiming the same delivery.
- A processing claim older than five minutes can be reclaimed after a worker interruption.
- Transient database or all-device delivery failures are rescheduled with bounded exponential backoff, up to five attempts. Exhausted abandoned work is marked failed for review.
- The dispatcher rechecks the current selected-parent recipient list immediately before sending.
- These changes remain staged source and have not been applied to the live database. The migration and queue primitives have since passed the isolated PostgreSQL 17 synthetic-fixture CI rehearsal; this does not constitute a full restore of the live ABLA schema.
- A trusted scheduler, alerting and manual retry/review workflow remain release requirements. The isolated concurrency script now checks both `SKIP LOCKED` behaviour and that two available deliveries are acquired by separate one-row claims rather than pre-leased as a sequential batch.


## Partial device delivery and retry semantics

- A guardian announcement delivery is marked `sent` only when every currently active device endpoint accepted the push request.
- If one or more devices fail transiently, the guardian delivery is retried even when another device accepted the request. This is at-least-once delivery: a device that accepted an earlier attempt may receive the same announcement again during a later retry.
- The service worker uses a validated, non-visible per-announcement notification tag and `renotify: false`, so a retry normally replaces the same announcement on that device without a new alert sound. Different announcements keep separate notifications. This reduces duplicate display noise but does not provide exactly-once delivery.
- Database lookup errors for announcement publication, selected recipients, guardian account, pupil links or device subscriptions are retryable. Inactive accounts, unpublished announcements and removed selected recipients are terminal cancellations.
- Retry scheduling is shared in `supabase/functions/_shared/parent-push-retry.ts`: increasing delay, capped at 60 minutes, with five total attempts. Each retry/terminal update clears `processing_started_at`.
- Focused unit tests cover retry scheduling, exhausted attempts and multi-device outcome classification. CI type-checks the three parent push Edge Functions and runs these tests. The PostgreSQL 17 synthetic-fixture workflow also exercises the migration's queue RPC and concurrent `SKIP LOCKED` claims; full live-schema compatibility and real provider/browser delivery remain unverified.


## Selected-parent publication ordering correction

The live `staff_portal_publish_announcement()` function publishes the `school_announcements` row first and inserts `announcement_recipients` rows afterwards, within the same transaction. A trigger that only fires on announcement publication therefore runs before selected recipients exist and would enqueue no selected-parent push deliveries.

The staged migration now handles the two audiences separately:
- `all_parents`: the announcement publication trigger enqueues eligible active guardian accounts with active, non-test linked pupils.
- `selected_parents`: an additional AFTER INSERT / relevant UPDATE trigger on `announcement_recipients` enqueues each selected guardian after the recipient row exists. The announcement trigger also handles selected recipients already present when an announcement transitions into published status.
- Both paths use the unique announcement/guardian key with `ON CONFLICT DO NOTHING`, preserving idempotency. The dispatcher still revalidates the current recipient list and pupil/account eligibility immediately before sending.

This was found by reading the live publishing function definition and comparing its write order with the staged trigger. The correction is now exercised by the PostgreSQL 17 synthetic-fixture CI rehearsal, which covers both audiences, selected-recipient insert order and updates/removals, inactive guardians, active and withdrawn pupil eligibility, and draft-to-published transitions. The rehearsal is not a full restore of the production schema; that remains a separate release gate.


## Queue worker lease fencing

The queue claim RPC now assigns a fresh UUID `claim_token` every time a delivery is claimed or reclaimed. The dispatcher includes that token in every delivery-state update and clears it when the claim is completed, retried or cancelled. If a slow worker continues after its five-minute claim is reclaimed, its stale token cannot overwrite the newer worker's database state. This fences stale database writes; it does not make external push delivery exactly-once, because a push request already accepted by a provider cannot be recalled. A reclaimed worker may still cause a duplicate external send in a long-running overlap, so lease duration and actual send latency remain integration-test concerns.

Static CI checks verify the token column, claim-time token rotation, exhausted-claim cleanup and token-guarded dispatcher updates. The isolated PostgreSQL 17 CI rehearsal now exercises concurrent workers and `SKIP LOCKED` against the synthetic fixture. A full restored-schema rehearsal and real provider/browser tests remain required before activation.


## Isolated PostgreSQL validation

The feature branch now includes a PostgreSQL 17 CI service with a synthetic schema fixture. It applies the staged migration only to that disposable CI database, then checks RLS/grants, all-parent publication, selected-parent recipient insertion order and updates, active/withdrawn pupil eligibility, inactive guardians, draft-to-published transitions, queue lease-token rotation, abandoned-claim retirement and concurrent `SKIP LOCKED` behaviour. The rehearsal transaction rolls back its synthetic records. It does not connect to the live Supabase project.

The synthetic fixture is intentionally minimal. Passing it proves the migration and queue primitives work against the declared fixture schema; it is not a clean rebuild of the complete ABLA production database and does not prove compatibility with every live object dependency. A full restored-database rehearsal remains a release gate.

## Migration-history recovery decision

The earlier repository-wide recovery audit in [PR #48](https://github.com/owmenhomeslimited-png/abla-360/pull/48) already inspected all 51 then-accessible branch tips, queried GitHub path history for every missing live-applied migration filename and reviewed available Actions artefacts. It did not recover the missing December 18 SQL. The subsequent [schema-baseline assessment in PR #90](https://github.com/owmenhomeslimited-png/abla-360/pull/90) and [reconciliation refresh in PR #159](https://github.com/owmenhomeslimited-png/abla-360/pull/159) preserve the known limits of the catalogue and the changing live/repository counts.

Do not repeat the same branch-tip/path-history search as though it were new evidence. The next recovery route is an authoritative developer clone/archive or a newly reviewed schema-only export that captures the dependencies omitted by the 25 December catalogue (custom types, extensions, sequence ownership/current values, default privileges, materialized views, event triggers, publications and platform configuration). If original SQL remains unavailable, baseline only a new clean database from a reviewed complete schema dump; do not rewrite the live production migration register. No billable Supabase branch is required for the current synthetic CI tests.


### Fresh live inventory — 1 January 2027

A new read-only Supabase inventory confirms 46 applied migration records, ending at `20261228205135`, and no Supabase development branches. The feature branch contains 30 pre-existing repository migrations plus this staged Parent Web Push migration. The current exact version/name comparison remains 11 matches, 35 live entries without exact source files, and 20 repository files not present by exact version in live history (including this unapplied push migration). The existing 25–28 December audit documents remain the historical evidence; this is a fresh count, not a claim that the missing SQL has been recovered.

The live extension inventory reports these installed extensions: `pg_stat_statements` 1.11, `supabase_vault` 0.3.2, `pgcrypto` 1.3, `plpgsql` 1.0 and `uuid-ossp` 1.1. These are useful inputs for a complete baseline, but do not close the remaining gaps around custom types, sequence state/ownership, default privileges, materialized views, event triggers, publications and project configuration. All checks were read-only; no production database objects or records were changed.


## Multi-device delivery outcome tests

The announcement dispatcher uses the shared delivery-outcome helper. Unit tests now cover provider responses 404/410 as expired endpoints, transient/unknown failures as retryable, partial success plus a failed device as an at-least-once retry, all-device failures, expired-only subscriptions and invalid counters. These tests verify the classification and queue outcome decisions; they do not simulate the external push service, prove provider acceptance, or replace Android/iOS browser acceptance testing.

## Expanded live schema inventory — 1 January 2027

A further read-only catalogue pass has now inspected the live PostgreSQL catalogs for application objects that were not sufficiently represented in the earlier table/extension summary. The current counts are:

- 70 ordinary/partitioned tables in `public`.
- 143 application-schema functions.
- 104 application triggers.
- 133 application RLS policies.
- 545 application table constraints.
- 378 application indexes.
- 25 application views in `public` (28 views across all non-system schemas when the two `extensions` monitoring views and one `vault` view are included).
- 12 enum types across Supabase-managed `auth`, `realtime` and `storage` schemas; no enum types in `public`.
- No application domains, standalone composite types, or materialized views were found in this pass.
- Four non-system sequences were found. The two application sequences are `public.abla_invoice_number_seq` and `public.journal_number_seq`; neither currently has a serial/identity ownership dependency. The other two are Supabase-managed auth/realtime sequences.
- Six event triggers were found, all attached to Supabase platform functions in `extensions`.
- One publication, `supabase_realtime`, exists; it currently contains zero tables.
- Twenty-four default-privilege entries exist across managed and application schemas; these must be preserved and reviewed as part of a baseline, not recreated from assumptions.

The catalog pass also found a substantial application trigger set and several protected financial/academic workflows. This reinforces that a table-only export is not a complete baseline: function bodies, trigger definitions, policies, grants/default privileges, view definitions, sequence state and ownership, constraints, indexes, extensions, managed-schema boundaries and project-level configuration all need to be captured and reviewed together.

These figures are a read-only inventory, not a schema dump and not proof that a clean database can yet be reconstructed. In particular, Supabase-managed schemas and event triggers must be distinguished from application-owned objects before any clean-room baseline is prepared. No data, schema, migration history, secrets or project settings were changed.

## Authoritative schema recovery — Supabase CLI v3 guidance

Supabase's current CLI documentation and changelog confirm that CLI v3 changes database-command defaults: database commands target the local stack unless an explicit `--remote` target is supplied. Hosted changes now require confirmation in supported commands. Therefore, never run an ambiguous `db dump`, `db pull`, `db push`, or migration command during recovery.

### Read-only schema export route

On a trusted developer workstation with an up-to-date Supabase CLI, Docker and authorised database access:

```bash
supabase --version
supabase db dump --remote="$ABLA_DB_URL" -f ./recovery/live-schema.sql
```

- This is a schema-only export by default: do not add `--data-only`.
- The CLI uses a Supabase-aware pg_dump wrapper and excludes Supabase-managed/internal schemas and extension-created schemas. Do not substitute raw `pg_dump` as a blind full-project export.
- Keep the export outside the repository initially. Make it read-only evidence, preserve the original, and restrict access because schema definitions can reveal internal application design.
- Do not run `supabase db pull` as a shortcut here. Depending on migration history and CLI diff engine, it can create a baseline migration and update the remote migration history after confirmation. That is not the task at this stage.
- CLI v3 database commands are local by default; include the explicit `--remote="$ABLA_DB_URL"` target for the intended project and verify the printed target before proceeding.

### Managed-schema customisations need separate review

The ordinary dump intentionally skips managed schemas such as `auth` and `storage`. Supabase's newer pg-delta declarative workflow can track selected customisations on managed tables (for example, custom RLS policies and triggers on auth/storage tables whose trigger functions live outside those schemas), but it does not capture every object created inside a managed schema. Do not restore a full managed-schema dump into a new Supabase project.

As a separate inspection artefact only, an authorised operator can generate:

```bash
supabase db dump --remote="$ABLA_DB_URL" --schema auth,storage -f ./recovery/auth-storage-inspection.sql
```

This file is for extracting and reviewing application-owned policies and triggers; it is not a restore script. Compare those definitions with the managed-schema inventory and retain only application-owned customisations in a reviewed, separately ordered migration. Realtime schema is platform-managed and locked down; inspect supported policy/customisation state without attempting to recreate its platform objects.

### Declarative schema export option

For a CLI/project configuration that supports pg-delta, the current documented command is:

```bash
supabase db schema declarative generate --remote="$ABLA_DB_URL"
```

Use a clean temporary worktree or explicit output location; do not overwrite tracked schema files. The generator writes per-object schema files and cluster-level objects, but it is not a recovered historical migration sequence. The docs warn that some object classes are not tracked (including casts, operators, operator classes/families, text-search objects, statistics objects, languages, transforms and parameter ACLs); review warnings and any custom objects manually. Confirm the project's configured diff engine and CLI compatibility before choosing this route.

### Live managed-schema customisation inventory (read-only check, 1 January 2027)

The connected live catalogue queries identified these application-owned Storage customisations which must be preserved and revalidated during reconstruction:

- Private bucket `storage.buckets` entry: `student-photos`; 20 MiB per-file limit; MIME allow-list JPEG, PNG and WebP.
- Four RLS policies on `storage.objects`:
  - Staff view: proprietor, administrator and teacher roles, scoped to `student-photos`.
  - Leadership upload, replace and delete: proprietor and administrator roles, scoped to `student-photos`.
  - The policy expressions call the application helper `public.has_staff_role(...)`; that dependency must exist and be tested before these policies are restored.
- No non-internal triggers were found on `auth` tables in this read-only check.
- The visible Storage triggers on buckets/objects are Supabase-managed lifecycle, protection and updated-at triggers. Do not copy or recreate them as application migrations.
- The Auth/Storage function inventory showed the expected Supabase-owned helper functions; no additional application-owned function in those schemas was identified by the ownership/name filter used.

- The policy helper is `public.has_staff_role(text[])`, owned by `postgres`, `STABLE SECURITY DEFINER`, with an empty `search_path`; it checks `public.staff_profiles` for the current `auth.uid()`, active status and an allowed role. Its definition and dependent `staff_profiles` table must be preserved and tested together.
- RLS is enabled on both `storage.objects` and `storage.buckets`. The live grants inventory also shows table privileges for `anon` and `authenticated` on `storage.objects`; these grants are not equivalent to policy access and must be compared carefully with the RLS policy set rather than casually tightened or broadened during reconstruction.

These findings are an inventory snapshot, not a replacement for the full schema-only export. Recheck policy expressions, bucket configuration, grants and ownership against the export before preparing any restore SQL. Do not export student photo contents.

### Separate platform configuration inventory

The database export is not the entire Supabase project. Separately record, without exposing secret values:
- Auth providers, redirect URLs, email/SMTP and password/security settings.
- Storage buckets, bucket policies and object metadata/configuration (not production file contents for this task).
- Realtime publication membership and any supported custom policies.
- Cron job definitions and Vault secret *names/metadata*; never export decrypted secret values into this recovery artefact.
- Edge Function names, source revisions and JWT verification settings.
- Extensions and versions, database version, project region, Data API exposure/default privileges, network restrictions, backup/retention settings and other relevant project settings.
- Custom triggers and RLS policies on managed tables, and any custom functions/indexes in managed schemas that the normal dump omits.

### Restore and compare

1. Restore only the reviewed schema into a disposable local Supabase/Postgres environment or approved non-production project. Do not import production data.
2. Reconcile roles and default privileges carefully. Supabase documents that target-project defaults may grant more access than the source; inspect and explicitly align grants before relying on a restore.
3. Compare the restored catalogue against the live inventory: tables/columns, constraints, indexes, sequences and state, functions and owners, triggers, policies, views and security-invoker settings, grants/default privileges, extensions, publications and custom managed-schema objects.
4. Run application SQL/Edge Function tests and a full migration rehearsal against the restored schema.
5. Only after a complete reviewed baseline exists should we decide how to represent it in repository history. Do not repair or rewrite the live migration register as part of this read-only recovery step.

Important boundaries:
- A schema-only dump is not a data dump; production user data is explicitly out of scope.
- Role-only dumps can expose role names and authentication metadata. Keep them restricted and never commit them. Do not export passwords, connection strings, JWT secrets, service-role keys or decrypted Vault secrets into Git, PR comments, logs or chat.
- A schema dump does not recover the original historical SQL migration files.
- The connected Supabase tools available in this session support catalogue queries and migration inspection but do not expose a raw schema-file download/export operation. The CLI export therefore still requires a trusted workstation or controlled runner with Docker and an authorised connection.
- No export has yet been run, and no production data or schema has been changed.

References: [CLI v3 migration guide](https://supabase.com/docs/guides/local-development/cli/migrating-to-v3), [CLI db dump](https://supabase.com/docs/reference/cli/supabase-db-dump), [declarative schema workflow and caveats](https://supabase.com/docs/guides/local-development/declarative-database-schemas), [restore from platform](https://supabase.com/docs/guides/self-hosting/restore-from-platform), [Supabase CLI v3 changelog](https://supabase.com/changelog/supabase-cli-v3).

## Queue lease and dispatcher batch safety

- The dispatcher deliberately claims one guardian delivery per invocation rather than claiming a large batch and processing it sequentially. This prevents later rows in a batch from consuming their five-minute processing lease while waiting behind earlier provider requests.
- Concurrent dispatcher invocations can still process different guardians in parallel because the database claim function uses row-level locking with `SKIP LOCKED` and per-claim fencing tokens.
- The five-minute lease remains a crash-recovery threshold, not a heartbeat. Keep individual Edge Function execution bounded and verify provider timeout behaviour during staging; if a future implementation processes multiple deliveries per invocation, it must add lease renewal or a safely bounded parallel worker model before increasing the claim size.
- This reduces the identified queued-batch expiry window; it does not provide exactly-once external delivery. A provider may accept a push immediately before a worker crashes, so a later retry can still produce a duplicate.

## Push endpoint destination controls

- Client-provided subscription endpoints are validated before storage: HTTPS only, no embedded credentials, non-default port or fragment, and hostname must match an approved browser push service domain (FCM, Mozilla, Apple or Windows).
- The announcement dispatcher repeats this validation against every stored endpoint immediately before making an outbound request. Unexpected stored endpoints are revoked and skipped, providing defence in depth against legacy or incorrectly inserted rows.
- Unit tests cover accepted provider hosts and common URL/host spoofing cases. Static CI assertions verify that subscription and dispatcher both call the shared validator. This does not replace real provider acceptance tests.


## Regression evidence and per-device subscription semantics — 1 January 2027

- Added a two-session PostgreSQL regression to tests/parent-web-push-concurrency.sh: two different parent identities race to insert the same unique push endpoint. The first transaction holds the insert uncommitted while the second reaches the unique constraint. The test requires one accepted owner, one rejected claimant, and exactly one row retaining the original user/guardian ownership.
- Added synthetic multi-device database coverage: same-owner refresh updates only the matching endpoint; reviving a previously revoked endpoint is scoped to its owner; opting out one endpoint leaves the same parent's other endpoint active.
- The Parent Portal control is intentionally **per device**, not a global account-wide switch. Each browser/PWA installation has its own push endpoint. A parent must turn notifications off separately on each device where they were enabled. Server opt-out revokes only the endpoint supplied by that device.
- These tests run against the disposable PostgreSQL 17 CI fixture. They exercise the database ownership and endpoint-scoping sequence; they do not replace a staging HTTP test of the Edge Function.

## Manual browser acceptance matrix — pending staging

Do not mark either browser platform accepted until the real Parent Web Push functions and VAPID public key are configured in an approved staging environment.

### Android — current Chrome

1. Open the HTTPS staging Parent Portal in current Chrome. Confirm the page is a secure context and sw.js registers successfully with the application-root scope.
2. Sign in as a synthetic parent with one active linked pupil. Confirm the notification control is available.
3. Tap **Enable phone notifications**. Confirm Chrome's permission prompt is initiated from that tap, approve it, and verify a push subscription is saved for that parent/device.
4. Reload the portal and confirm the same device is recognised as enabled; refreshing must not create a duplicate endpoint or transfer ownership.
5. Send a staging-only generic announcement. Confirm a notification appears and tapping it opens the Parent Portal, not an untrusted payload URL.
6. Repeat on a second Android device/browser profile for the same parent. Confirm two distinct endpoints exist. Opt out on device A and verify device B remains active; then opt out on B and verify both are revoked.
7. Repeat with permission denied. The UI must explain how to re-enable notifications in browser settings and must not claim that subscription succeeded.

### iPhone/iPad — installed Safari PWA

1. Use a supported iOS/iPadOS version with Web Push support. Open the HTTPS staging Parent Portal in Safari, choose **Share → Add to Home Screen**, then launch the installed app from its home-screen icon.
2. Confirm the app runs in standalone mode. The portal must explain that enabling push from a normal Safari tab is not supported by this flow.
3. Tap **Enable phone notifications** in the installed app and grant the system permission. Confirm the Apple Web Push endpoint is stored against the correct parent and device.
4. Send a staging-only generic announcement while the installed app is not foregrounded. Confirm the notification appears and opens the Parent Portal when tapped.
5. Repeat opt-out and re-enable. Verify endpoint revocation and owner-scoped refresh, then repeat on a second installed device if available.

### Evidence to record

- Device model and OS version; browser name and exact version.
- Whether the portal is installed/standalone; secure-context and service-worker registration result.
- Permission state before and after the user action.
- Subscription endpoint host only (never record the full endpoint or encryption keys in logs/screenshots).
- Staging request outcome, server consent-audit outcome, push-service acceptance and notification-click result.
- Multi-device endpoint counts before and after each device-specific opt-out.
- Any browser console/service-worker errors, with tokens, full endpoints and personal data redacted.

**Current status:** browser/device acceptance has not been run. There is no approved staging deployment with the staged migration, Edge Functions, VAPID keys and trusted dispatcher configured. Production remains out of scope.


## Final code-level hardening pass — 1 January 2027
- Corrected parent eligibility filtering to use case/whitespace-normalised active enrolment status and PostgreSQL whole-word markers for test/demo/sample. A regression fixture uses the legitimate surname “Contest” and a padded mixed-case active status to prevent false exclusions.
- Added bounded push subscription validation: approved HTTPS provider hosts, endpoint maximum 2,048 characters, and bounded base64url key material. Unsubscribe also validates the provider endpoint; non-object JSON bodies are rejected.
- Consent-audit failure handling now checks the compensating device revocation result and reports accurately if revocation cannot be confirmed.
- Added queue indexes for due queued deliveries and abandoned processing-lease scans, with migration security checks for both indexes.
- Corrected the PostgreSQL regex escaping after the regression fixture exposed a false failure; the corrected migration passed the isolated PostgreSQL 17 rehearsal on commit `2af9058dfcdf2877f7cbfd6b351be31915c98c45`.
- Latest CI on the current source head is tracked in PR #238. These changes remain staged source only; no production migration, function, secret or scheduler was activated.


## Published announcement audience edits

A final workflow review identified that an announcement editor may change the audience after publication. The original publication trigger only watched status transitions, so a published announcement changed from selected parents to all parents could leave newly eligible guardians out of the outbox. The trigger now also watches audience changes and re-runs idempotent eligibility enqueueing whenever a published announcement's audience changes. The dispatcher continues to re-check selected-recipient membership immediately before sending, so stale queued recipients are cancelled. The PostgreSQL rehearsal now covers a published selected-parent announcement changing to all parents and asserts that the newly eligible guardian is queued.


### Name-level migration reconciliation refresh — 1 January 2027

A further comparison used the 46 live migration records returned directly by Supabase and the 31 SQL filenames on this feature branch. This comparison deliberately separates *name similarity* from exact version/name matching and from SQL equivalence:

- 11 records match both version and name exactly.
- A further 10 records have a matching migration name but a different timestamp in the source filename. Together, 21 live records have a name-level candidate source file. This is a lead for manual SQL/effect comparison only; it is **not** proof that the SQL is equivalent or that the migration can be replayed safely.
- 25 live records still have no matching source filename on the branch.
- 10 branch SQL files are not represented by a live record with the same migration name. This includes the staged Parent Web Push migration; the other nine files are older repository migrations that are not recorded by name in the live history.
- The live project currently has no Supabase development branches.

This improves the classification of the drift but does not recover missing SQL or close the baseline gate. Do not mark the 10 timestamp variants as reconciled until each candidate file is compared with live object definitions and the original change intent. Do not use a branch reset/rebase or apply migrations to production as a shortcut.
