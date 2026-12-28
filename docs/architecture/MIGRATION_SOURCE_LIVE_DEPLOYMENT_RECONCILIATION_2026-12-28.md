# Repository migration-to-live deployment reconciliation — 2026-12-28

## Scope and method

This is a focused, read-only comparison of selected SQL migrations on GitHub `main` with the live Supabase catalogue for project `ffpxqqwtxfffmvmacweo`. It is not a complete migration-history reconstruction. The repository currently contains 21 migration SQL files; the live database history and repository file set were previously found not to match exactly.

No migration was applied and no production object was changed for this review.

## Confirmed comparisons

| Repository migration | Source-level purpose | Live catalogue result | Assessment |
|---|---|---|---|
| `20261217000100_student_qr_withdrawal_revocation.sql` | Adds private QR credential event audit table, leadership revocation RPC, private trigger function and student withdrawal trigger | `abla_private.student_qr_credential_events` exists; `abla_private.auto_revoke_student_qr_credentials()` exists as SECURITY DEFINER and is not executable by authenticated or anon; `public.staff_revoke_student_qr_credential(uuid,text)` exists, authenticated execute true, anon false | Key objects deployed. A separate exact trigger-catalogue query confirmed `public.students_auto_revoke_qr_on_withdrawal` is enabled and fires after an active pupil's enrolment status changes away from Active; it invokes `abla_private.auto_revoke_student_qr_credentials()`. |
| `20261227000400_controlled_accounting_year_transition.sql` | Defines `public.prepare_accounting_year_transition_v1(text,text,date,date)` | Function signature is absent from live `pg_proc` | Repository migration source is not reflected as this function in the live catalogue. Do not call or assume the controlled transition helper is available. |
| `20261227000500_opening_balance_register_foundation.sql` | Creates opening-balance batch/line tables, audit triggers and three staging RPCs | Neither `accounting_opening_balance_batches` nor `accounting_opening_balance_lines` appears in live `pg_class`; all three RPC signatures are absent from live `pg_proc` | This migration is not deployed in the live project. Its source is staging-only and explicitly does not post journals. Do not expose UI or depend on these objects until deployment is separately approved and tenant-scoped. |

## Security and tenant implications

1. The deployed QR withdrawal RPC authorises against a global active `staff_profiles` role and updates credentials by pupil ID. Before multi-school release, it must derive the active school membership server-side and verify the pupil and QR credential belong to that school.
2. The deployed private QR trigger function has no ordinary authenticated/anon execute grant, which is appropriate for a trigger-only function. Keep the private schema and credential-event table inaccessible directly to client roles.
3. The controlled accounting-year transition migration uses a global advisory lock key and globally selects the current year/period. If deployed unchanged in a multi-school design, one school's year transition could conflict with another school's state. Its locks, current-year selection, and overlap rules must become school-scoped.
4. The opening-balance migration uses globally unique batch references and global year/account lookups. It needs school ownership, same-school year/account validation, school-scoped uniqueness, and school-filtered reads before deployment.
5. Repository presence is not deployment evidence. Likewise, absence from this focused catalogue query is not proof that a migration was never applied and later altered; migration history and object state must both be reconciled.

## Next verification

- Completed: exact trigger-catalogue query confirmed the enabled withdrawal trigger on `public.students` targets `abla_private.auto_revoke_student_qr_credentials()`.
- Compare every remaining repository migration's created/altered objects against the live catalogue and migration history, recording source file, object signature, and deployment status separately.
- Reconcile the six-trigger historical count discrepancy using an exact historical trigger-name export if one can be recovered. Current live count remains the authoritative current snapshot: 101 enabled non-internal triggers (99 public, 2 private), 44 distinct trigger functions.
- Keep all tenant changes design-only until the ownership model and two-school negative tests are implemented and pass.

## Safety boundary

Read-only live catalogue checks only. No DDL, data writes, policy changes, function grants, deployments, or production configuration changes were made.
