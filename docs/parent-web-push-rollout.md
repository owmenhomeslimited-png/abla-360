# ABLA 360 Parent PWA Web Push — staged implementation

## Current position
- Parent Portal installation foundation and service-worker notification display/click handling are already merged.
- The main service worker is at cache version v17 and displays generic lock-screen content.
- This branch stages the subscription-management schema and authenticated Edge Function.
- No live database migration, VAPID secret, or production notification delivery is activated by this branch.

## Security and account lifecycle
- The browser never writes push endpoints or encryption keys directly to public tables.
- The Edge Function verifies the caller's Supabase session, then calls the secured `parent_portal_my_children` RPC.
- Subscription is refused if no non-test linked pupil is active.
- A parent with one withdrawn child and another active child retains access and notification eligibility.
- When all linked children are withdrawn, the Parent Portal's existing child check blocks subscription changes; the future sender must repeat this active-child check before every delivery and retire stale subscriptions.
- Push payloads must remain generic on the lock screen. Detailed attendance, financial, or academic information stays behind Parent Portal sign-in.
- Parents must explicitly opt in using the in-portal button; disabling notifications records an opt-out and revokes the endpoint.

## Live database blocker
The live database reports 46 migrations through 20261228205135. The current `main` branch contains 11 migration files. The central-SSO development branch contains 31 migration files, but comparing exact version/name pairs shows only 11 matches: 35 live migration records have no matching source file in that branch, while 20 branch migration files are not present in the live history. This is a genuine migration-history divergence, not a simple missing-file count. Do not apply the staged migration until the complete baseline has been reconciled and the exact live schema reviewed. Do not reset or recreate the production database.

## Remaining before activation
1. Reconcile migration baseline and review RLS/grants in a staging database.
2. Configure VAPID public/private keys and subject securely in Supabase Edge Function secrets.
3. Add and deploy the notification sender, with active-child checks, generic payloads, retry handling and delivery audit.
4. Wire authorised announcement, private-message, attendance and verified finance events to the sender.
5. Test Android Chrome and installed iOS Safari PWA on real devices, including permission denial, opt-out, expired subscriptions and withdrawn-child cases.
6. Deploy to staging and verify before any production release.
