# Supabase Migration History Reconciliation

**Review date:** 2026-12-25  
**Project:** ABLA-360 (`ffpxqqwtxfffmvmacweo`)  
**Status:** Reconciliation required. No migration history, schema or data was changed.

## Executive finding

The live Supabase migration history and the Git repository do not currently match.

| Measure | Count |
|---|---:|
| Migrations recorded as applied in live Supabase | 31 |
| SQL migration files in the repository branch | 11 |
| Exact version-and-name matches | 7 |
| Live applied migrations with no exact repository filename | 24 |
| Same migration name but different version timestamp | 2 |
| Live migrations with no same-name repository file | 22 |
| Repository migration files not present in live history | 4 |

This is a release and rebuild blocker. A fresh environment cannot be assumed to reproduce the current production schema from the repository's migration directory.

## Live applied migrations missing an exact repository file

- `20261217121208_student_qr_withdrawal_revocation`
- `20261218072337_add_staff_attendance_dashboard_summary_v1`
- `20261218130822_create_live_desk_message_registers`
- `20261218130832_tighten_live_desk_message_grants`
- `20261218130849_audit_live_desk_message_changes`
- `20261218142158_create_academic_foundation_registers`
- `20261218142242_allow_level_specific_subject_catalogue_entries`
- `20261218142254_seed_ghana_curriculum_subject_catalogue`
- `20261218142308_classify_kindergarten_pe_as_timetable_activity`
- `20261218142333_create_teacher_allocation_and_timetable_registers`
- `20261218142345_secure_timetable_read_scope_and_validate_assignments`
- `20261218150248_make_timetable_periods_day_configurable_and_prevent_overlaps`
- `20261218155615_link_timetable_lessons_to_class_teachers`
- `20261218165603_allow_multiple_custom_timed_lessons_per_block`
- `20261218170304_add_combined_class_timetable_sessions`
- `20261218170359_prevent_overlapping_combined_class_sessions`
- `20261218170426_enforce_combined_timetable_conflicts`
- `20261218194500_create_academic_lesson_planning_foundation`
- `20261218194517_secure_lesson_plan_submission_and_review`
- `20261218194536_add_atomic_lesson_plan_review_action`
- `20261218194720_allow_teachers_to_read_academic_terms`
- `20261218194735_validate_lesson_plan_term_and_timetable_dates`
- `20261224081357_restrict_internal_accounting_helper_execution`
- `20261224084414_remove_anon_access_to_public_tables_and_sequences`

### Same-name timestamp mismatches

| Live applied migration | Repository file |
|---|---|
| `20261217121208_student_qr_withdrawal_revocation` | `20261217000100_student_qr_withdrawal_revocation` |
| `20261224084414_remove_anon_access_to_public_tables_and_sequences` | `20261224090000_remove_anon_access_to_public_tables_and_sequences` |

These may be equivalent SQL, but equivalence has not been proven. Do not rename or replace applied migration files until the exact SQL content and resulting schema effect are verified.

## Repository files not recorded as applied in live history

- `20261217000100_student_qr_withdrawal_revocation`
- `20261224000100_harden_public_security_definer_execution`
- `20261224000200_restrict_internal_accounting_helper`
- `20261224090000_remove_anon_access_to_public_tables_and_sequences`

The repository-only migration `20261224000100_harden_public_security_definer_execution` is not present in the live migration history. Its effects must not be assumed to have been applied merely because the file exists. The live ACL catalogue is the current truth for effective privileges.

The three same-name timestamp mismatch files are also not exact applied history records. They must be reconciled against the live versions, not treated as deployed solely by name.

## Why this matters

Supabase tracks applied migration versions in `supabase_migrations.schema_migrations`; Git tracks the SQL files. These are separate records. The Supabase deployment guide explains that local migration files and remote migration history must stay aligned, and that remote schema changes outside migrations cause sync errors:

- [Supabase database migrations and deployment](https://supabase.com/docs/guides/deployment/database-migrations)
- [Supabase local database migrations](https://supabase.com/docs/guides/local-development/database-migrations)

The current repository does contain a full read-only catalogue export of the live schema, including tables, columns, constraints, RLS policies, views, function bodies/ACLs, triggers, indexes, grants and storage metadata. That is a valuable schema snapshot, but it is not a substitute for the exact historical migration SQL.

## Safe recovery plan

1. Preserve the live `supabase_migrations.schema_migrations` table unchanged.
2. Search authoritative developer backups, prior local workspaces, GitHub Actions artifacts, release archives and other branches for the exact missing migration SQL.
3. Recover and compare each file against the live applied version/name and current catalogue state.
4. For the three timestamp mismatches, verify SQL equivalence before creating a canonical repository copy under the exact live version/name. Do not alter the live migration history to match a guessed filename.
5. Determine whether the repository-only `harden_public_security_definer_execution` migration was intentionally never applied, applied through a different script, or superseded. Compare actual function ACLs and migration records.
6. If historical SQL cannot be recovered, build a reviewed baseline/snapshot strategy from the live schema using Supabase's supported `db pull` / diff workflow. Test that baseline on an isolated database before changing local history.
7. Run `supabase migration list` and a local reset/rebuild against the reconstructed migration directory. Confirm that a fresh database reproduces the expected schema and advisors.
8. Only after local rebuild and schema diff are clean should a separate migration release workflow be designed. Never run `db push` or `migration repair` against production merely to silence a mismatch.

## Important safeguards

- Do not invent the missing migration contents from current schema alone.
- Do not delete or rewrite already-applied migration history.
- Do not use `supabase migration repair` to mark unknown SQL as applied.
- Do not run `supabase db push` against production until the exact local/remote history is reconciled.
- Do not use the catalogue export as an executable migration without review; it contains definitions, not necessarily safe dependency-ordered CREATE statements.
- Keep database migration deployment separate from Edge Function deployment. The QR deployment workflow on this feature branch no longer runs `supabase db push`.

## Current status

- Live migration list retrieved read-only.
- Repository migration directory enumerated.
- Exact matches and discrepancies identified.
- No migration repair, db pull, db push, DDL or data operation performed.

**Release gate:** the migration history must be recovered or safely baselined and a fresh local rebuild must pass before any tenant migration is authored or deployed.


### Additional possible logical counterpart requiring verification

The live history contains `20261224081357_restrict_internal_accounting_helper_execution`, while the repository contains `20261224000200_restrict_internal_accounting_helper`. Their names and versions both differ. The repository SQL revokes authenticated/PUBLIC/anon execution from `public.is_accounting_source_excluded(text, uuid)`; this appears related to the live migration's purpose, but exact historical equivalence is unproven. Keep both records as a discrepancy until the applied function ACL and original migration SQL are independently verified.


## Test environment readiness

- Supabase development branch listing returned no existing branches for this project.
- No local PostgreSQL/Supabase runtime is available in the current execution environment, so a clean `supabase db reset` has not been run.
- Creating a Supabase development branch can incur hourly compute charges. No branch was created; cost must be quoted and explicitly agreed before creating one.
- GitHub Actions deployment workflows were statically inspected and their YAML parsed, but no production workflow was dispatched.
