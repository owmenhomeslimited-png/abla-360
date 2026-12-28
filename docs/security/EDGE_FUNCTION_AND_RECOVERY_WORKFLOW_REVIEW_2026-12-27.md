# ABLA 360 focused Edge Function and recovery-workflow security review

Date: 2026-12-27
Scope: PR #109 recovery branch; static source review only.
Production impact: None. No Edge Function was deployed and no production setting or data was changed.

## Edge Function access-control review

### `staff-management`

- Requires a Bearer token and validates it with Supabase Auth `getUser()`.
- Reads the caller's active `staff_profiles` record using the caller-scoped client.
- Restricts all staff-management actions to an active `proprietor` profile.
- Restricts assignable staff roles to `administrator`, `teacher` and `finance`; callers cannot assign a proprietor role.
- Protects the proprietor profile from role, email and activation changes.
- Validates staff UUIDs, email format, role values and boolean activation values.
- Uses the service-role/secret key only in the Edge Function runtime; it is not embedded in browser code.
- Invitation failure after Auth user creation triggers a compensating Auth-user deletion if profile creation fails.
- Invitation resend and password-reset actions target an existing active non-proprietor staff profile.

### `lesson-plan-ai`

- Requires a Bearer token and validates the token against Supabase Auth.
- Verifies the caller has an active staff profile and permits only proprietor, administrator or teacher roles.
- Uses the publishable/anon key with the caller's JWT to read the caller's profile; it does not use a service-role key.
- Requires a valid generate/improve mode and a non-empty topic.
- Copies only an explicit allowlist of lesson fields and bounds each supplied string.
- Keeps the OpenAI key in the Edge Function environment and returns a generic provider error to the client rather than exposing provider response content.
- System instructions explicitly prohibit inventing official NaCCA references and treat lesson text as untrusted data.

## Configuration and workflow hardening applied

- Added explicit `verify_jwt = true` entries for `staff-management` and `lesson-plan-ai` in `supabase/config.toml`. This is source configuration for subsequent deployments; no deployment was performed and this review does not claim to have changed or independently queried the live function configuration.
- Pinned the `actions/download-artifact` dependency by full commit SHA in both the archive-inventory and backup-decrypt-inspection workflows, using the same verified SHA already used by the declarative-baseline rehearsal.
- Both inspection workflows use manual dispatch, validate the expected recovery branch and confirmation string before accessing the backup passphrase, decrypt only on the ephemeral runner, and clean temporary plaintext in an exit trap. The inventory workflow prints archive member paths and sizes, not SQL bodies or row data.
- Backup and inspection secrets remain GitHub Actions secrets; no secret values were added to source.

## Findings and limits

- No hard-coded credential value was identified in the two reviewed Edge Functions or the reviewed recovery workflows.
- Both Edge Functions use wildcard CORS. Their privileged operations still require and validate a Bearer token, but CORS is broader than necessary. Before broader public exposure, restrict allowed origins to the ABLA 360 production origin(s) and any explicitly required local development origin(s).
- The staff-management function does not write a dedicated application audit event for invitation, role, email or activation changes. Supabase Auth/database logs may provide partial evidence, but a durable school-level audit trail should be added as a separately tested feature before treating this as a fully audited administrative workflow.
- No dedicated rate-limit layer was identified in the function source for staff invitations or reset requests. Auth email rate limits still apply at the platform layer; review those settings and consider per-proprietor throttling before scaling.
- This was a static source review. No live endpoint penetration test, browser-origin test, role-matrix integration test, dependency audit or deployed-version comparison was performed. Do not represent it as a complete security certification.

## Release decision

The focused source review found no critical authentication bypass or embedded service-role credential in the reviewed functions. The functions are suitable to retain as reviewed source in the recovery PR, but the review does not authorise deployment. CORS tightening, durable audit logging, rate-limit review and runtime role-matrix tests should be tracked as follow-up hardening before wider rollout.

PR #109 remains draft and unmerged. Repository visibility remains an owner decision because the public repository exposes detailed internal schema and application architecture. No production changes were made.


## Live deployment and database security verification — 2026-12-27

A read-only check of the active Supabase project confirmed:

- `staff-management` is ACTIVE, deployed version 6, with platform JWT verification enabled.
- `lesson-plan-ai` is ACTIVE, deployed version 2, with platform JWT verification enabled.
- `attendance-qr` is ACTIVE, deployed version 9, with platform JWT verification enabled.
- The current deployed `staff-management` and `lesson-plan-ai` source both use wildcard CORS. Both authenticate the caller and apply staff-role checks, but origin restriction remains a follow-up before wider rollout.
- The live database already has `public.audit_logs` (582 existing rows) and a leadership-read RLS policy. The read-only inspection found no `staff_profiles` audit trigger and no `staff_profiles` entries in the audit log. The staff-management Edge Function does not yet explicitly write staff invitation, role, email or activation events. Add those events through a reviewed, tested change; do not assume the existing audit table covers staff administration.
- The security advisor reports 20 RLS-enabled tables with no policies. A read-only privilege check found no `anon` or `authenticated` table grants on those 20 tables (9 in `abla_private`, 11 in `public`). They are therefore not directly accessible to those API roles; the warning should remain documented, not “fixed” by adding broad policies.
- The security advisor also reports 75 `SECURITY DEFINER` functions executable by `authenticated`. These require function-by-function review of their body, ownership, argument validation and grants. Do not revoke them in bulk: some are intentional authenticated RPCs with internal role and ownership checks.
- Supabase Auth leaked-password protection is currently disabled. Enable it in the Supabase Dashboard under Authentication password/security settings, then verify the setting. No in-chat Supabase tool is available to change this Auth setting.
- No production SQL, Edge Function deployment, Auth setting or application data was changed during these checks.

These findings supplement the static review. They are a current read-only snapshot, not a security certification.


## Edge Function CORS release verification — 28 December 2026

The Attendance QR CORS hardening was merged in PR #158 and deployed to the live project after both GitHub Actions checks passed.

- Source PR: https://github.com/owmenhomeslimited-png/abla-360/pull/158
- Live project: `ffpxqqwtxfffmvmacweo` — `ACTIVE_HEALTHY`
- `attendance-qr`: ACTIVE version 10, `verify_jwt = true`; deployed source imports the shared ABLA origin allowlist and no longer contains wildcard `Access-Control-Allow-Origin: *`.
- `staff-management`: ACTIVE version 7, `verify_jwt = true`; deployed source uses the shared ABLA origin allowlist.
- `lesson-plan-ai`: ACTIVE version 4, `verify_jwt = true`; deployed source uses the shared ABLA origin allowlist.
- Shared browser origin allowlist: `https://owmenhomeslimited-png.github.io`.
- Non-browser requests without an Origin header remain subject to the functions' normal Bearer-token and role checks.

The QR source change was type-checked by the QR release validation workflow, and the existing CORS unit tests passed. The live function inventory and deployed source were read back after deployment to confirm active versions, JWT verification and the absence of wildcard CORS in all three functions.

**Live smoke-test result — PASS:** GitHub Actions run [52326681294](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52326681294) tested all three deployed functions. For each function, the approved ABLA origin received preflight HTTP 204, an unapproved origin received HTTP 403 without an `Access-Control-Allow-Origin` response, and an unauthenticated POST received HTTP 401 while retaining the approved CORS origin. The workflow completed successfully. This is an automated endpoint boundary test, not a full browser UI test or penetration test. No database schema, migration history, pupil records, QR credentials or Storage objects were changed by the smoke test.
