# Supabase Migration History Reconciliation

**Review date:** 2026-12-25  
**Project:** ABLA-360 (`ffpxqqwtxfffmvmacweo`)  
**Status:** Reconciliation required. All checks in this document are read-only; no migration history, schema or data was changed.

## Executive finding

The live Supabase migration history and the repository's migration directory do not currently match.

| Measure | Count |
|---|---:|
| Migrations recorded as applied in live Supabase | 31 |
| SQL migration files in the repository branch | 11 |
| Exact version-and-name matches | 7 |
| Live applied migrations with no exact repository filename | 24 |
| Same-name timestamp mismatches | 2 |
| Repository migration files not present in live history | 4 |

The 31-entry live list was freshly retrieved using Supabase's migration-list operation on 2026-12-25. This is a release and rebuild blocker: a clean environment cannot currently be assumed to reproduce production from the checked-in migration directory.

## Live applied migrations missing an exact repository file

The following 24 entries are recorded as applied in live Supabase but do not have an exact version-and-name file in the feature branch:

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

## Same-name timestamp mismatches

| Live applied migration | Repository file |
|---|---|
| `20261217121208_student_qr_withdrawal_revocation` | `20261217000100_student_qr_withdrawal_revocation.sql` |
| `20261224084414_remove_anon_access_to_public_tables_and_sequences` | `20261224090000_remove_anon_access_to_public_tables_and_sequences.sql` |

The names match but the version timestamps differ. SQL equivalence has not been established. Do not rename, replace or treat these files as exact applied history until the original SQL and resulting schema effects are verified.

## Repository files not recorded as applied in live history

- `20261217000100_student_qr_withdrawal_revocation.sql`
- `20261224000100_harden_public_security_definer_execution.sql`
- `20261224000200_restrict_internal_accounting_helper.sql`
- `20261224090000_remove_anon_access_to_public_tables_and_sequences.sql`

The repository-only migration `20261224000100_harden_public_security_definer_execution.sql` is not present in live migration history. Its effects must not be assumed to have been applied merely because the file exists. The live ACL catalogue remains the source of truth for effective privileges.

The repository file `20261224000200_restrict_internal_accounting_helper.sql` may be related to live migration `20261224081357_restrict_internal_accounting_helper_execution`, but the version and name differ. The checked-in SQL revokes execution from `public.is_accounting_source_excluded(text, uuid)`; this is suggestive, not proof of exact historical equivalence. Compare the original applied SQL and live ACL before classifying it as a counterpart.

### Read-only live-state cross-check (2026-12-25)

A targeted read-only query inspected the current definitions and effective privileges of the relevant functions:

- `public.is_accounting_source_excluded(text, uuid)` currently denies both `anon` and `authenticated` execution; its ACL grants execution only to the database owner and `service_role`. This matches the intended effect of the repository helper-restriction file, but does not prove which migration or manual operation produced the state.
- `public.generate_abla_invoice_number()` currently has the proprietor/administrator/finance role check and denies anon execution; its body is semantically consistent with the repository-only hardening file.
- `public.set_updated_at()` currently has `search_path=pg_catalog`, also consistent with that repository-only file.
- `public.staff_revoke_student_qr_credential(uuid, text)` currently matches the checked-in QR revocation routine's core body and grants authenticated execution while denying anon.
- `abla_private.auto_revoke_student_qr_credentials()` currently has a null explicit ACL and effective anon/authenticated EXECUTE according to PostgreSQL privilege checks. The private schema's usage restrictions and trigger-only return type limit ordinary invocation, but explicit ACL hardening remains outstanding.

These checks establish current-state facts only. They do not recover the exact historical SQL, prove the original migration version, or justify migration-history repair.

## Git branch and commit recovery search

A read-only search was made across the migration-sync branch and relevant feature, release and security branch tips:

- `chore/sync-latest-supabase-migrations` contains 10 migration files. Its three sync commits add the three 2026-12-24 migrations that are already exact matches in the current repository inventory; it does not recover the 24 missing historical files.
- `security/revoke-anon-public-table-access` contains the same 11 migration files present in the current security branch inventory; it does not contain the missing historical migrations.
- Relevant academic/timetable, lesson-planning, Live Desk and attendance feature/release branch tips were inspected. They contain at most the earlier withdrawal-revocation file, not the missing 2026-12-18 SQL migration set.
- GitHub commit search for several distinctive missing migration names and the phrase `Sync applied Supabase migration` did not locate the missing SQL files.

This was a targeted search of relevant branch tips and commit history, not proof that no external backup exists. Continue recovery from developer workspaces, local backups, release archives and any other authoritative source. Do not reconstruct historical SQL by guessing from the current schema.

### Exhaustive repository branch-tip and path-history check (2026-12-25)

The GitHub repository currently exposes 51 branches. The migration directory at the tip of every branch was inspected, including branches not in the earlier targeted search.

- None of the 51 branch tips contains the missing 2026-12-18 migration set.
- The only additional migration files found on other branch tips are copies of the already-known 2026-12-17 QR revocation migration, the assessment/report-card migrations, and the 2026-12-24 security migrations already listed in the repository inventory.
- The `fix/restrict-internal-accounting-helper` branch contains the two repository-only 2026-12-24 security migration files; it does not contain the live-timestamp accounting helper migration.
- GitHub path-history queries were also run for all 24 live applied filenames lacking an exact repository file, including the two same-name timestamp mismatches. Every queried path returned zero commits.

This exhausts the current 51 branch tips and the GitHub commit history for the 24 exact live filenames. It does not cover deleted repositories, inaccessible forks, developer local clones, external archives, or database-provider backups. The conclusion is therefore that the missing SQL is not recoverable from the currently accessible repository branches/path history, not that no backup exists anywhere.

The repository-wide GitHub Actions artifact listing also returned only two unexpired `github-pages` build artifacts (both from 2026-12-24); no migration or database backup artifact was present. This artifact check does not include external CI systems or manually downloaded archives.

## Why this matters

Supabase tracks applied migration versions in `supabase_migrations.schema_migrations`; Git tracks SQL files. These are separate records. The live schema catalogue export is a valuable snapshot of current objects, but it is not a substitute for the exact historical migration SQL.

- [Supabase database migrations and deployment](https://supabase.com/docs/guides/deployment/database-migrations)
- [Supabase local database migrations](https://supabase.com/docs/guides/local-development/database-migrations)

## Safe recovery plan

1. Preserve the live `supabase_migrations.schema_migrations` table unchanged.
2. Search authoritative developer backups, prior local workspaces, GitHub Actions artifacts, release archives and other branches for exact missing SQL.
3. Recover and compare each file against the live applied version/name and current catalogue state.
4. Verify both timestamp mismatches at SQL level before creating canonical repository copies under the exact live version/name.
5. Determine whether the repository-only `harden_public_security_definer_execution` migration was intentionally never applied, applied through a different script, or superseded. Compare actual function ACLs and migration records.
6. Investigate the possible accounting-helper counterpart without assuming equivalence.
7. If historical SQL cannot be recovered, design a reviewed baseline/snapshot strategy from the live schema using Supabase's supported pull/diff workflow. Test the baseline on an isolated database before changing local migration history.
8. Run migration-list and clean local reset/rebuild checks against the reconstructed directory. Confirm a fresh database reproduces the expected schema and security posture.
9. Only after rebuild and schema-diff checks are clean should a separate migration release workflow be designed. Never run `db push` or `migration repair` against production merely to silence a mismatch.

## Important safeguards

- Do not invent missing migration contents from the current schema alone.
- Do not delete or rewrite already-applied migration history.
- Do not use `supabase migration repair` to mark unknown SQL as applied.
- Do not run `supabase db push` against production until local/remote history is reconciled.
- Do not use the catalogue export as an executable migration without dependency and safety review.
- Keep database migration deployment separate from Edge Function deployment. The QR deployment workflow on this feature branch no longer runs `supabase db push`.

## Current status

- Live migration list retrieved read-only on 2026-12-25: 31 entries.
- Repository migration directory enumerated: 11 files.
- Exact matches and discrepancies identified: 7 exact matches, 24 live entries without exact files, 4 repository-only files.
- Targeted Git branch/commit recovery search completed; missing historical migration SQL was not recovered.
- No migration repair, database pull/push, DDL or data operation performed.
- No Supabase development branch was created. Branch creation may incur hourly compute charges and requires explicit cost agreement.
- No local PostgreSQL/Supabase runtime is available in the current execution environment, so a clean `supabase db reset` has not been run.
- GitHub deployment workflow files were statically inspected and YAML parsed, but no production workflow was dispatched.

**Release gate:** recover or safely baseline migration history, then pass a fresh local rebuild before authoring or deploying tenant migrations.

## 2026-12-26 verification refresh

A fresh read-only comparison was repeated against the live Supabase migration list and the current `main` branch migration directory.

| Measure | Refreshed result |
|---|---:|
| Live project status | `ACTIVE_HEALTHY` |
| Live applied migration entries | 31 |
| SQL files on current `main` | 11 |
| Exact version-and-name matches | 7 |
| Live entries without an exact repository file | 24 |
| Same-name timestamp mismatches | 2 |
| Possible differently named accounting-helper counterpart | 1 |
| Live entries with no repository candidate | 21 |
| Repository files not present by exact version in live history | 4 |

The refreshed comparison confirms the same underlying mismatch. The seven exact matches are the four assessment/report-card migrations and the three 2026-12-24 security/performance migrations at versions `20261224081212`, `20261224081638` and `20261224083523`.

The two same-name timestamp mismatches remain:
- Live `20261217121208_student_qr_withdrawal_revocation` versus repository `20261217000100_student_qr_withdrawal_revocation.sql`.
- Live `20261224084414_remove_anon_access_to_public_tables_and_sequences` versus repository `20261224090000_remove_anon_access_to_public_tables_and_sequences.sql`.

The possible accounting-helper counterpart remains unverified:
- Live `20261224081357_restrict_internal_accounting_helper_execution`.
- Repository `20261224000200_restrict_internal_accounting_helper.sql`.

The four repository files whose version does not appear in live history are the two QR/anonymous-access timestamp candidates above, plus `20261224000100_harden_public_security_definer_execution.sql` and `20261224000200_restrict_internal_accounting_helper.sql`. The latter may correspond semantically to the live accounting-helper migration, but this is not established by the version/name register.

The current project remains healthy and queryable. No supported Supabase backup/export operation is exposed in the connected project tools, and no Supabase development branch was created because branch compute may incur charges and the user has chosen to avoid additional Supabase spend. The repository branch/path recovery work already documented above remains the limit of the currently accessible GitHub recovery search.

### Next safe action

Obtain the original migration SQL from a trusted developer local clone, archived deployment workspace, external backup or Supabase support/export route. If none exists, create a schema-baseline recovery plan from a reviewed live catalogue export and test it in a separately provisioned local PostgreSQL environment before touching the production migration register. Do not change production history or apply new DDL to work around this discrepancy.

**Status after refresh:** still blocked for production schema migrations; read-only inventory only. No data, schema, function definitions or migration records were changed by this verification.
