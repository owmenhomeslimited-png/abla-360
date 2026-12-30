# ABLA 360 Central Staff Sign-in Foundation

## Purpose
Provide one central staff sign-in experience for ABLA 360 modules while preserving each module's existing server-side role checks. The Parent Portal remains a separate parent-facing experience.

## Findings from the existing application
- Staff modules use the same Supabase project and staff identity table (`staff_profiles`).
- The Student Registry already validates an authenticated user's active staff profile.
- Several modules independently render sign-in forms; other modules already reuse a persisted Supabase session.
- The Staff Management preview is served from a Vercel preview origin, while the existing GitHub Pages application uses a different origin. Browser local storage is origin-scoped, so a session created on one host is not automatically available on the other.

## Changes in this foundation branch
- Added `ABLA_360_Sign_In.html` as the central staff sign-in page.
- Added `ABLA_360_SSO_Guard.js` to redirect unauthenticated visits to the central sign-in page and return the user to the requested module after successful authentication.
- Integrated the guard into the Student Registry, Staff Management, Central Dashboard, Finance, attendance, academic, timetable, lesson planning, staff communications, school calendar, report card, and other staff-facing pages.
- Preserved module-specific permission checks; the shared guard does not grant access to any module.
- Kept the Parent Portal on its own interface and isolated its browser session key so parent sign-out or staff sign-out does not inadvertently clear the other audience's session.
- Added password-reset request and password-recovery handling to the central staff sign-in page.

## Security boundaries
- The central page verifies that the signed-in identity has an active `staff_profiles` record before redirecting.
- Each module must continue to enforce its own role requirements and database/Edge Function authorisation. The central sign-in guard is not an authorisation substitute.
- Return paths are restricted to same-origin HTML paths; external destinations and the sign-in/parent portal pages are rejected.
- No staff accounts, roles, passwords, invitations, production records, RLS policies, or Edge Functions are changed by this branch.

## Hosting and session behaviour
- Modules must be opened on the same origin within a given environment to share the browser session.
- A GitHub Pages session and a Vercel preview session remain separate by browser design. This preview should therefore be tested using the Vercel preview host for both sign-in and subsequent module navigation.
- The production GitHub Pages deployment remains unchanged until the preview is reviewed and explicitly approved.

## Validation still required
- Browser test on the Vercel preview: sign in once, navigate among integrated staff modules, and confirm no second sign-in is requested.
- Verify direct unauthenticated module visits redirect to central sign-in and return to the requested module.
- Verify role restrictions still deny unauthorised modules without granting extra permissions.
- Verify sign-out, expired sessions, password reset, and Parent Portal session isolation.
- Review browser console/network errors before production rollout.
