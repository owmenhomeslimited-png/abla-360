# ABLA 360 Parent Web Push — Secure Delivery Plan

Status: design and implementation gate only. No database changes or secrets are applied by this document.

## Confirmed current state

- Parent Portal is `ABLA_360_Parent_Portal.html`; its install panel uses the Web App Manifest and native browser install prompt where supported, with Safari home-screen instructions.
- The Parent Portal now uses its own `parent-manifest.webmanifest`, with standalone display and `start_url` set to `./ABLA_360_Parent_Portal.html`; this avoids launching the staff dashboard from the parent app icon. The global staff manifest remains separate.
- The dedicated Parent Portal manifest and the updated `sw.js` cache shell (`abla360-shell-v17`) are merged to `main` in commit `6f1fd6278b8ebe9dfe2e4f840972c525774ebd2d`. GitHub Pages deployment run `51865819548` completed successfully on that commit. Real-device install acceptance is still outstanding.
- The Parent Portal loads `offline.js`, which registers `sw.js` for the app base path when Service Worker support is available. The worker can display a received `push` event and route a notification click back into the same-origin application scope.
- PR #89 subsequently hardened notification display: the worker ignores supplied push text and URLs, displays a fixed generic lock-screen message, and routes clicks to the Parent Portal. The change is deployed with cache shell `abla360-shell-v17`. This is display privacy only; it does not create subscriptions or deliver notifications.
- This is not yet an end-to-end push system: no client subscription registration, subscription persistence, VAPID sender or delivery confirmation has been implemented.
- Existing `guardian_notification_preferences` has only `whatsapp_opt_in` and `sms_opt_in`. Existing consent events record those channels. Do not treat either flag as Web Push consent.
- Existing `announcement_notification_deliveries` is constrained to channels `whatsapp` and `sms`, providers `hubtel` and `whatsapp_business`, and a unique key on (announcement_id, guardian_id, channel). Do not widen or repurpose it for Web Push without a separately reviewed migration.
- `guardian_accounts` currently maps one active guardian to a user; parent RPCs use `auth.uid()` and the linked guardian.
- Existing announcement audience and recipient tables can inform targeting, but all recipients must be revalidated against an active guardian-account link at send time.

## Required delivery design

### 1. Separate subscription storage

Create a dedicated private-schema table (proposed name: `abla_private.guardian_web_push_subscriptions`) only after migration-history reconciliation. Suggested fields:

- `id uuid primary key`
- `guardian_id uuid not null references public.guardians(id)`
- `endpoint text not null` (never expose through the public REST schema)
- `endpoint_hash text not null unique` for deduplication and lookup
- `p256dh_key text not null`, `auth_secret text not null`
- `user_agent text` (bounded, diagnostic only)
- `created_at`, `last_seen_at`, `revoked_at`, `last_success_at`, `last_failure_at`
- optional expiration timestamp if supplied by the browser

Allow multiple active devices per guardian. Do not store a single subscription per guardian. Never return endpoint or key material to the browser after registration.

### 2. Explicit Web Push consent

Use a distinct Web Push consent setting and audit event; do not overload SMS/WhatsApp consent. Consent must be opt-in, revocable, timestamped and associated with the authenticated guardian account. Browser permission is necessary but is not a substitute for the school's recorded consent.

### 3. Narrow registration and revocation endpoints

Use authenticated Edge Functions (or tightly scoped RPCs after review) that:
- require a valid Supabase user JWT;
- resolve the guardian only from `auth.uid()` and an active `guardian_accounts` row;
- reject caller-supplied guardian IDs as authority;
- validate endpoint origin/protocol and payload size;
- upsert by endpoint hash for that authenticated guardian;
- support device-level revocation;
- never grant parents direct SELECT access to subscription rows.

Keep the table outside exposed schemas, or enforce deny-by-default RLS and revoke direct table privileges. Edge Function service-role access must remain server-side.

### 4. VAPID and sender

- Generate a VAPID key pair outside the repository.
- Store the private key and contact subject only in Supabase project secrets; the public key may be returned to the authenticated client.
- Implement a server-side sender using a maintained Web Push library compatible with Supabase Edge Runtime.
- Sender validates announcement status/audience and active guardian linkage at send time.
- Use a durable outbox with idempotency keys; record queued, submitted, delivered/accepted, failed, expired and cancelled states distinctly.
- On HTTP 404/410 from a push service, revoke the stale subscription. Retry transient errors with bounded exponential backoff and attempt caps.
- Do not put sensitive pupil, attendance or financial details in lock-screen notification bodies. Use generic wording and require sign-in to view details.

### 5. Event integration

Initial safe scope: published parent announcements only. Later, after explicit acceptance tests, add attendance alerts and payment receipts. Arrears reminders must not run against test charges or test invoices. Financial notices must use genuine, verified records and a reviewed recipient mapping.

### 6. Client experience

- Show a clear opt-in explanation before requesting browser permission.
- Explain that install and notification permission are separate steps.
- Register only after explicit opt-in and a successful `PushManager.subscribe()`.
- Provide “Notifications enabled on this device” and “Turn off on this device” controls.
- Handle unsupported browsers, denied permission, expired subscriptions, offline state and reinstall/re-subscribe.
- Do not promise delivery when a device is offline or its browser/OS suppresses notifications.

## Migration and release gate — MUST PASS BEFORE DATABASE WORK

The live Supabase migration history previously showed 31 applied entries while the repository contains only 11 migration files, with missing source files and timestamp/name mismatches. This is unresolved.

Before applying any schema or RLS migration:
1. Recover original missing migration files from backups/history, or obtain a reviewed, complete schema baseline and dependency inventory from the live project.
2. Reconcile each applied migration to its exact source/equivalent; document any intentional drift.
3. Restore a reproducible migration chain in an isolated test project/database.
4. Apply the proposed migration there first and test policies, grants, functions and rollback/recovery.
5. Review the diff against the live schema. Do not edit Supabase migration history or use migration repair merely to silence drift.
6. Only then schedule a controlled production migration with a backup and post-migration checks.

## Acceptance tests

- A guardian cannot register, list, revoke or send to another guardian's subscription.
- No anonymous or authenticated direct table access exposes endpoint or key material.
- Explicit opt-in and opt-out are audited; SMS/WhatsApp preferences remain unchanged.
- One announcement produces at most one logical delivery per guardian/device/idempotency key.
- Only published announcements for the guardian's current eligible audience are sent.
- Expired subscriptions are deactivated; transient failures retry within limits.
- Notification click opens the correct same-origin Parent Portal route.
- Test on Android Chrome installed PWA, Android Chrome browser, iOS Safari home-screen app where supported, and desktop Chromium.
- Lock-screen payloads reveal no pupil personal, attendance or financial data.
- No real parent notification is sent during tests without a designated test guardian/device and explicit test content.

## Current release decision

The Parent Portal installation/display foundation and generic notification-content hardening are merged and deployed. The latest worker cache shell is `abla360-shell-v17`. This does not establish real-device installation acceptance. Real push subscription and sending remain **not enabled**. Do not apply production schema changes until the migration gate above is satisfied.
