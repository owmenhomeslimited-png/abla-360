# ABLA 360 Parent PWA and push-notification foundation

## Implemented in this change
- Parent Portal links the existing web app manifest and exposes an installation panel.
- Android browsers can present the native `beforeinstallprompt` installation flow; iOS users receive Safari Add to Home Screen instructions.
- Service worker cache is versioned to `abla360-shell-v16` in `sw.js` (verified against the current `main` branch).
- Service worker can display a push payload and safely open the Parent Portal when the notification is tapped.

## Not activated by this change
Push delivery is not yet active. A service worker can display a push event, but the system still needs:
1. Durable Web Push subscription storage linked to an authenticated guardian account and device.
2. RLS and narrowly scoped RPC/Edge Function operations to register, rotate and revoke subscriptions.
3. VAPID public/private keys stored as Supabase secrets, never in browser code or Git.
4. A JWT-authenticated subscription endpoint and server-side sender targeting only the correct guardian's verified subscriptions.
5. Delivery logs, retries, invalid-subscription cleanup, opt-out handling and real-device tests.

## Production safeguards
- Existing notification preferences currently model SMS and WhatsApp only; do not silently treat those consent flags as Web Push consent.
- Do not send arrears notifications from test/demo finance records.
- Do not send parent notifications until a real guardian account is verified and linked to the correct active pupil(s).
- Supabase migration history does not match the SQL files available in the repository. Reconcile it or establish a reviewed schema baseline before applying new database migrations.
- No database schema, RLS policy, secret, Edge Function or production financial record is changed by this foundation.

## Acceptance checks
- Parent Portal manifest link resolves.
- Install control is keyboard accessible and provides Android/iOS guidance.
- Push handler validates navigation remains within the ABLA 360 origin and app scope.
- A real push subscription and end-to-end delivery test remain required before describing notifications as live.

## 2026-12-26 lock-screen privacy hardening

The service-worker display handler now ignores all push payload text and URL fields. It displays a fixed generic message and always opens the Parent Portal, rather than accepting a caller-supplied same-origin deep link. This is defence in depth: even if a future sender accidentally includes pupil, attendance or finance details in a push payload, those fields are not rendered on the lock screen by this worker.

The service-worker shell cache is now `abla360-shell-v17`. This does not activate Web Push delivery, create subscriptions, request notification permission or send notifications. The backend migration and sender release gates remain unchanged.
