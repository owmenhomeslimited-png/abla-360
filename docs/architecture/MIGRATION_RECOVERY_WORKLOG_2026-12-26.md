# ABLA 360 — migration recovery worklog

Date: 2026-12-26  
Project: Supabase `ffpxqqwtxfffmvmacweo`  
Recovery branch: `recovery/live-schema-baseline-2026-12-26`  
Production impact: **None. Read-only database inspection only.**

## Purpose

Recover source control for the live ABLA 360 database without resetting, changing, or re-seeding production. This document records verified evidence and separates original migration history from any future reconstructed baseline.

## Verified production state

- Supabase project status: ACTIVE_HEALTHY.
- PostgreSQL: 17.12.
- Migration history: 36 entries remain present in Supabase.
- Previous verified inventory (PR #108): 70 tables, all RLS enabled; 118 RLS policies; 101 non-internal triggers; 481 constraints; 129 public functions and 3 abla_private functions.
- A read-only catalog query on 2026-12-26 returned 983 columns in public and 90 columns in abla_private; 86 public relations and 9 private relations (information_schema.tables includes views).
- A read-only function-definition inspection confirmed live academic/timetable/lesson-plan and Live Desk functions exist in the database. This inspection did not change them.\n- Live Edge Function source was retrieved for `staff-management` (v5), `attendance-qr` (v8), and `lesson-plan-ai` (v1). `attendance-qr` already matched the recovery branch; the other two sources were refreshed from the live deployment on this branch. No function was redeployed.\n- A verbose Supabase catalogue snapshot was committed at `docs/architecture/recovery/live-catalog-2026-12-26.json` (70 tables, columns, primary keys, foreign keys and RLS flags; table row counts are metadata only).\n- Generated TypeScript database definitions for `public` and `abla_private` were committed at `docs/architecture/recovery/Database.types.2026-12-26.ts` (200,156 characters). This is a type snapshot, not executable DDL.\n- Read-only catalogue exports were committed for all 118 RLS policies, 101 non-internal triggers, 132 functions (129 public + 3 private), 481 constraints, 217 indexes, 25 views, 95 custom/composite/domain types, 1,619 table grants, 2 explicit sequences and 5 extensions.\n- Table-column DDL drafts for all 70 tables were generated from PostgreSQL catalog metadata and committed. Constraints, indexes, policies, triggers, functions, views and types are separately captured. These pieces are a substantial recovery reference, but have not been proven to form a complete, dependency-correct executable schema dump.

## Repository-history findings

- GitHub feature PRs #10, #13, #14, #16, #18, #19, #20 and #21 were inspected for the relevant Live Desk, academic curriculum/timetable and lesson-planning work.
- The changed-file lists and patches for the relevant feature PRs do not contain the missing historical SQL migration files.
- Exact-name GitHub commit searches for the Live Desk, academic foundation, lesson-planning foundation and curriculum catalogue migrations returned no matching commits.
- The uploaded `ABLA_360_GitHub_Upload(1).zip` contained only `index.html`; it did not contain the missing migration directory.
- This establishes that the SQL files are not currently recoverable from the inspected repository paths. It does **not** establish the exact date they went missing or prove that they were deleted. They may have been applied directly to Supabase and never committed.

## Missing historical migration source files

The following 21 migration versions are recorded in Supabase but have no exact matching SQL file in the repository inventory reconciled in PR #107:

1. `20261218072337_add_staff_attendance_dashboard_summary_v1`
2. `20261218130822_create_live_desk_message_registers`
3. `20261218130832_tighten_live_desk_message_grants`
4. `20261218130849_audit_live_desk_message_changes`
5. `20261218142158_create_academic_foundation_registers`
6. `20261218142242_allow_level_specific_subject_catalogue_entries`
7. `20261218142254_seed_ghana_curriculum_subject_catalogue`
8. `20261218142308_classify_kindergarten_pe_as_timetable_activity`
9. `20261218142333_create_teacher_allocation_and_timetable_registers`
10. `20261218142345_secure_timetable_read_scope_and_validate_assignments`
11. `20261218150248_make_timetable_periods_day_configurable_and_prevent_overlaps`
12. `20261218155615_link_timetable_lessons_to_class_teachers`
13. `20261218165603_allow_multiple_custom_timed_lessons_per_block`
14. `20261218170304_add_combined_class_timetable_sessions`
15. `20261218170359_prevent_overlapping_combined_class_sessions`
16. `20261218170426_enforce_combined_timetable_conflicts`
17. `20261218194500_create_academic_lesson_planning_foundation`
18. `20261218194517_secure_lesson_plan_submission_and_review`
19. `20261218194536_add_atomic_lesson_plan_review_action`
20. `20261218194720_allow_teachers_to_read_academic_terms`
21. `20261218194735_validate_lesson_plan_term_and_timetable_dates`

## Recovery rules

1. Keep all 36 existing production migration-history records intact.
2. Do not run `db reset`, `db push`, migration repair, or guessed/reconstructed SQL against production.
3. Do not treat a schema inventory as a data backup. Obtain a separate full backup of schema and data before any restoration or migration-history operation.
4. Export a declarative schema snapshot from the live database into a separate recovery artefact. This snapshot describes current state; it is not the original historical migration sequence.
5. Reconstruct individual historical migrations only where necessary and label each file clearly as reconstructed, with its evidence and limitations. Do not assign a reconstructed file an original timestamp/name in a way that implies provenance.
6. Validate the baseline and reconstructed files against an isolated local/test database before considering any production change.
7. Keep future schema changes in version-controlled migration files and verify them before deployment.

## Review handoff\n\n- Draft PR #109 opened against `main`: https://github.com/owmenhomeslimited-png/abla-360/pull/109. It is intentionally unmerged and clearly labels the captured schema artefacts as evidence rather than a complete restorable backup or original migration history.\n- Secret-pattern scan of the captured database function definitions and three live Edge Function source files found no obvious embedded API keys or private-key blocks. This is a heuristic scan, not a guarantee that every secret format is absent.\n\n## Backup evidence — 2026-12-26

- GitHub Actions workflow `Secure ABLA 360 database backup` completed successfully on retry; run: https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52008178689.
- Encrypted artifact: `abla-360-encrypted-database-backup` (artifact ID `17936663236`, 2,550,775 bytes; expiry 2027-01-02 21:45:37 UTC).
- Contents: `roles.sql.enc`, `schema.sql.enc`, `data.sql.enc`, `declarative-schema.tar.gz.enc`, and `SHA256SUMS.txt`. Plaintext dump files were removed from the GitHub runner workspace after encryption.
- The backup is encrypted with the repository secret `ABLA_BACKUP_PASSPHRASE`; retain that passphrase separately and securely. The artifact must be downloaded before expiry and stored in a second secure location.
- Scope limitation (clarified 2026-12-27): the standard CLI SQL dumps exclude the managed Auth and Storage schema definitions, but the data-only dump includes rows from `auth.users` and Storage tables/metadata. The SQL artifact does **not** contain the binary contents of Storage objects. A local Supabase stack must provide the managed schemas/services; Storage file payloads and other platform configuration require separate recovery arrangements.
- Restore caution: `pg_dump` reported circular foreign-key constraints in `chart_of_accounts` and `journal_entries` for the data-only dump. A restore rehearsal must account for these constraints; no restore has been attempted.
- The successful backup workflow only read/exported production data; it did not run migrations or alter school records.

## Backup evidence — verified 2026-12-26

- Workflow `Secure ABLA 360 database backup` run `52008178689`; latest job ID `160819768822`, conclusion `success`.
- Artifact `abla-360-encrypted-database-backup`, ID `17936663236`, size 2,550,775 bytes; retention 7 days, expiry 2027-01-02.
- Encrypted files: `roles.sql.enc`, `schema.sql.enc`, `data.sql.enc`, `declarative-schema.tar.gz.enc`, plus `SHA256SUMS.txt`.
- Downloaded ZIP SHA-256: `1e14bd38e2c48c5052a2078bb52fdac1ac70fcdb11d54258e2dddaf4f38dac37`, matching the digest reported by GitHub Actions. Each encrypted payload hash also matches the included manifest.
- Data dump warnings: circular foreign-key constraints on `chart_of_accounts` and `journal_entries`; restore testing must explicitly handle these.
- Scope limitation: managed Auth/Storage schema definitions are excluded; `data.sql` includes Auth user rows and Storage metadata, but not binary Storage object contents.
- Plaintext dump files were removed from the GitHub runner after encryption. No production database writes occurred.

## Repository visibility caution

The repository is currently public. The recovery branch and draft PR expose detailed schema, RLS, grants, function definitions and Edge Function source. They do not include pupil row data or database credentials, but they disclose internal application architecture. Review repository visibility and PR contents before making further recovery evidence public. Do not commit passwords, service-role keys, backup passphrases or decrypted database dumps.

## Additional recovery documentation and checks

- Added `docs/architecture/MIGRATION_RECONSTRUCTION_ASSESSMENT_2026-12-26.md`, mapping all 21 missing migration versions to current catalogue evidence and recording four filename/version mismatch candidates.
- Corrected `docs/architecture/recovery/FINAL_BACKUP_AND_EXPORT_RUNBOOK.md` to reflect the successful 7-day backup artifact, its verified checksums, restore limitations and safe isolated restore procedure.
- Updated draft PR #109 with the successful backup evidence, exact artifact expiry, restore warnings and repository confidentiality caution. PR remains open, draft and unmerged.
- Architecture-register validation workflow run `52014148387` completed successfully for commit `59f78fe276a0ca35e1d8c054e768021bb441ef32`. Subsequent changes are documentation-only; no SQL or production changes were introduced.


## Additional source-recovery and restore-safety checks — 2026-12-26 22:20 UTC

- Rechecked the recovery branch and PR #109: branch exists at `b70b651d7d7b3cddab45da5cb1cdcb7c6709bede`; PR #109 remains open, draft and unmerged.
- Re-ran exact-name GitHub code searches for representative missing migration filenames (staff attendance summary, Live Desk registers, academic foundation, lesson-planning foundation); no indexed matches were returned.
- Inspected relevant feature branches for academic/timetable, lesson planning, Live Desk, combined-class timetable and attendance QR. The exact missing SQL filenames were not present at the expected `supabase/migrations/` paths in the feature branches checked. Comparisons against `main` show those feature branches do not provide the missing migration SQL in their current diffs. This is not proof that no historical commit or external copy exists; it means these obvious branch recovery paths did not recover the files.
- Reviewed restore-test execution safety. A workflow that decrypts the backup using repository secrets must not run from an untrusted public pull-request context. The repository is public, and the draft recovery PR is not a suitable place to expose the backup passphrase to arbitrary workflow code. No restore workflow was added or run. Use a controlled, trusted runner or private repository/environment with narrowly scoped secrets and an isolated disposable PostgreSQL target.
- No database writes, migrations, branch resets, restores, or production changes were performed during these checks.

## Current status

- [x] Confirmed production project is healthy and 36 migration records remain.
- [x] Reconciled migration history against repository files (PR #107).
- [x] Added verified live-schema inventory (PR #108).
- [x] Inspected relevant feature PR file lists and patches.
- [x] Searched exact migration names in GitHub commit history.
- [x] Captured the verbose live table catalogue and generated database TypeScript types in the recovery branch.
- [x] Export a declarative schema snapshot from the live database using Supabase CLI strict-coverage generation (captured in the encrypted backup artifact; not yet committed as plaintext to this recovery branch).
- [x] Obtain an encrypted schema-and-data database backup artifact (GitHub Actions run `52008178689`, artifact `17936663236`, created 2026-12-26, 2,550,775 bytes, expires 2027-01-02 21:45:37 UTC).
- [ ] Produce and commit a reviewed declarative schema export to this recovery branch.
- [ ] Compare the exported schema against existing migration files and PR source.
- [x] Complete an evidence-based reconstruction assessment for all 21 missing versions and four candidate filename/version mismatches. The assessment concludes that exact historical SQL cannot safely be inferred from end-state catalogue data alone; see `docs/architecture/MIGRATION_RECONSTRUCTION_ASSESSMENT_2026-12-26.md`.
- [ ] Build a separately labelled current-state baseline from the encrypted declarative export; do not fabricate the 21 original historical files.
- [ ] Validate a clean rebuild and data restore in an isolated environment, including circular-FK handling.
- [ ] Establish and document the forward migration workflow.

**This branch is a recovery work area. It must not be merged into `main` until the schema export, reconstruction review and isolated rebuild validation are complete.**


## Historical feature-PR patch inspection — 2026-12-27

- Inspected the merged GitHub pull-request file lists for the original feature work: PRs #10 and #11 (Live Desk), #13–#16 and #18–#19 (curriculum/timetable), and #20 (lesson planning).
- These PR patches contain application HTML/service-worker changes, but no `supabase/migrations/*.sql` files. Therefore, the original feature PRs do not provide the missing migration SQL as merged patch content.
- This narrows the likely source gap: the features were merged into the app without their corresponding migration source being preserved in those PRs. Live production schema and Supabase's 36-entry migration history remain evidence of deployed state, but neither recovers the exact SQL text.
- No PR was merged, no migration was run, and no production data or schema was changed.


## Fresh live-history verification and expanded branch review — 2026-12-27

- Re-read the Supabase project status using the connected Supabase account: project `ffpxqqwtxfffmvmacweo` remains `ACTIVE_HEALTHY`, PostgreSQL 17.12, region `eu-west-1`.
- Re-read the live migration register. It still contains exactly 36 applied entries. The 21 missing December 18 migration files remain recorded as applied in the live register; no migration-history repair was attempted.
- Re-enumerated GitHub branches: 111 branches are currently exposed across the two API pages. Inspected migration-directory trees on the second page (including `main`, the recovery branch, and available security/release branches). These branch tips contain the already-known QR, assessment/report-card and security migration files, but not the missing December 18 feature SQL set. This supplements, but does not replace, the earlier broad branch/path-history review recorded in the reconciliation document.
- Reconfirmed that the live database is healthy and migration register is unchanged. No SQL was applied, no migration repair was run, no branch was merged, and no production records were changed.

## Restore-validation design decision

- Do not use a public pull-request workflow to decrypt the backup. The backup passphrase must only be available to trusted, reviewed workflow code on the protected default branch or to a private controlled runner.
- A restore rehearsal must run against a disposable local PostgreSQL/Supabase-compatible instance, never the production project. The rehearsal must test role handling, schema restore, data restore, the circular foreign-key warnings for `chart_of_accounts` and `journal_entries`, and post-restore integrity checks. Managed Auth/Storage schema definitions and Storage binary object contents are outside the SQL artifact; Auth user rows and Storage metadata are included in the data dump.
- No automated restore workflow has been executed or declared successful. The encrypted artifact remains the only verified backup deliverable until a restore rehearsal passes.


## Isolated Supabase restore rehearsal workflow merged — 2026-12-27

- PR #110 was reviewed and merged into the default branch `main`: https://github.com/owmenhomeslimited-png/abla-360/pull/110
- Merge commit: `0f7331359040ae1b74d96a51d1ac0b5fe23a4a75`.
- Workflow: `.github/workflows/abla-backup-decrypt-inspection.yml`, displayed in GitHub Actions as **ABLA 360 isolated restore rehearsal**.
- The workflow is manual-only and will run only from `main` with the exact input `RESTORE-ISOLATED`. It uses only `ABLA_BACKUP_PASSPHRASE`; it never receives `ABLA_DB_URL`, a production DB password, a service-role key, or a production Supabase URL.
- It downloads the verified artifact (run `52008178689`, artifact `17936663236`), checks hashes, decrypts in a restrictive temporary directory, starts a disposable local Supabase stack with pinned CLI `3.8.0`, restores roles/schema/data, and checks foreign-key orphan references.
- It emits aggregate counts only, does not upload plaintext, and removes temporary files and local containers during cleanup. The workflow uses a pinned `actions/download-artifact` commit.
- The SQL dump includes Auth user rows and Storage metadata; the workflow checks these against the local managed schemas. Binary Storage object contents remain a separate backup gap.
- **The workflow has not yet been run.** An authorised repository user must open Actions → **ABLA 360 isolated restore rehearsal** → Run workflow, select `main`, and enter `RESTORE-ISOLATED`. The backup passphrase remains in GitHub Secrets and must never be pasted into chat.

## Read-only foreign-key dependency audit — 2026-12-27

A fresh catalogue query was run against production using SELECT-only metadata reads. It did not inspect or export pupil/guardian row contents and made no changes.

- PostgreSQL currently reports 200 foreign-key constraints in total.
- 67 foreign keys reference Supabase-managed `auth.users`; a faithful application restore therefore depends on the Supabase Auth schema/runtime and compatible user identities, not just plain PostgreSQL tables.
- 90 foreign keys connect tables within the `public` schema.
- None of the 200 foreign keys is declared DEFERRABLE. A restore plan must therefore not rely on deferred constraint checking to solve insertion-order dependencies.
- The finance dependency query confirms self-references in `chart_of_accounts` (parent-account hierarchy) and `journal_entries` (reversal-of-journal relation), alongside `journal_lines` linking journal entries to chart accounts. The exact data-only dump warnings still require validation against decrypted dump content in the isolated rehearsal; do not assume a simple single-pass import will succeed.

The restore test is now prepared as a guarded manual workflow on `main`, but still awaits an authorised dispatch. No production SQL writes, migration repairs, resets, or restores were performed.


## Restore-scope and live security-advisor review — 2026-12-27

### Supabase Auth dependency check (SELECT-only)

- The live project has 4 Auth users.
- There are 67 foreign-key columns referencing `auth.users`; 28 of those columns are NOT NULL and 39 are nullable.
- Supabase CLI database dumps exclude managed Auth/Storage schema definitions, but the `--data-only` dump includes rows from `auth.users` and Storage tables/metadata. The local Supabase stack supplies the managed schemas/services, so the restore rehearsal should test whether the four Auth user rows and related data restore successfully. The SQL artifact does **not** include binary Storage object contents, so Storage files still need a separate backup/export. This remains a database restore rehearsal, not a complete Supabase project recovery.
- Several application tables have NOT NULL references to `auth.users` (including staff, guardian, finance and audit-related records). The restore test must verify that the four Auth user rows are restored before declaring the application data relationship checks successful.

### Current Supabase CLI restore guidance

- Reviewed the current Supabase changelog and CLI v3 documentation. CLI v3 is local by default for database commands; hosted targets require explicit `--remote`. Keep restore rehearsals on a local Supabase stack and never point a restore command at the production URL.
- Supabase documentation confirms `db dump` excludes managed Auth/Storage schema definitions while the data dump includes Auth and Storage table data; binary Storage object payloads and platform settings need separate handling. The guide also warns that default privileges on a new target can be broader than the source. Restore rehearsal must therefore explicitly handle target default privileges before applying the schema, and verify grants/RLS after restore.
- Supabase local stack requires a container runtime. GitHub-hosted runners can be considered for ephemeral validation, but the workflow must be pinned/reviewed, use only the backup decryption secret, and never receive `ABLA_DB_URL`.

### Supabase project advisor snapshot (read-only)

The project issue/advisor checks completed for security, performance and health. Warning-level findings returned:

- Leaked password protection disabled: 1 finding.
- Authenticated users can execute SECURITY DEFINER functions: 75 findings. These may be intentionally role-guarded, so each function must be reviewed for internal authorization checks before any grant is changed.
- Multiple permissive RLS policies: 21 findings. These can be intentional OR-combined access rules; do not consolidate them without checking policy semantics.

The all-severity report also identified informational performance findings including unindexed foreign keys (95) and unused indexes (30). These are review candidates, not automatic deletion or DDL tasks. No advisor findings were auto-remediated.

No production writes, policy changes, password-setting changes, grants, migrations, resets, or data changes were performed during this review.

- A separate critical-severity advisor query completed for security, performance and health with **0 critical findings**; all three advisor categories reported complete. Warning-level items above remain open for careful review.


### Correction to backup scope — 2026-12-27

An earlier note in this worklog incorrectly stated that Auth and Storage contents were wholly excluded from the SQL dump. The current Supabase restore guide clarifies the distinction: the CLI dump excludes managed `auth` and `storage` schema definitions, but the data dump includes Auth user rows (including `auth.users`) and Storage table metadata. Binary Storage object contents are not included in the SQL dump. The isolated rehearsal must therefore restore against a local Supabase stack, verify Auth user row restoration, and report Storage metadata separately from missing binary file payloads. This correction supersedes the earlier scope wording.

Documentation checked: https://supabase.com/docs/guides/self-hosting/restore-from-platform


## Final phase status — 2026-12-27

This entry supersedes earlier pending-status notes in this worklog for the database restore rehearsal and declarative baseline rehearsal.

- Encrypted database backup: verified.
- Encrypted Storage file backup: verified.
- Disposable local Supabase SQL restore rehearsal: PASS, including foreign-key orphan checks.
- Declarative archive integrity/decryption: PASS.
- Disposable local Supabase declarative clean-install baseline rehearsal: PASS; generated migration applied successfully and key object counts matched the SQL restore rehearsal.
- Production database writes and migration-history changes: NONE.

The recovery-evidence phase is complete. The original SQL for 21 historical migration versions remains unrecovered, four filename/version candidates remain unverified, and curriculum seed provenance remains a separate data-recovery task. Preserve the 36 production migration-history records. Use only new forward-only migrations for future schema changes, tested on a disposable restored copy and a clean-install baseline; do not apply the current-state baseline or run `db push`, `db reset` or `migration repair` against production.

PR #109 remains a draft and unmerged. The recovery branch contains detailed internal schema and security architecture in a currently public repository; repository visibility and final PR review remain owner decisions. The application Edge Function source in this PR was inspected for hard-coded credential patterns; no credential value was found in the inspected files. This source inspection is not a substitute for a complete security review or deployment test.


## Focused Edge Function and recovery workflow review — 2026-12-27

- Static review completed for the `staff-management` and `lesson-plan-ai` Edge Functions.
- Verified in source: Bearer-token validation; active staff-profile checks; proprietor-only staff administration; restricted assignable roles; protected proprietor account; lesson-planning role allowlist; input field allowlist and bounds; server-side provider/service secrets.
- No hard-coded credential value was identified in the reviewed Edge Function or recovery workflow files.
- Added explicit `verify_jwt = true` source configuration for both functions. This applies to subsequent deployments; no function was deployed and no live configuration change is claimed.
- Pinned `actions/download-artifact` by full commit SHA in the archive-inventory and backup-decrypt-inspection workflows.
- Added focused review record at `docs/security/EDGE_FUNCTION_AND_RECOVERY_WORKFLOW_REVIEW_2026-12-27.md`.

Follow-up hardening remains: restrict wildcard CORS to required ABLA origins, add durable school-level audit events for staff administration, review per-proprietor throttling, and run deployed endpoint/role-matrix tests before wider rollout. This was a static source review, not a penetration test or security certification.

PR #109 remains draft and unmerged. Repository visibility remains an owner decision because the public repository exposes internal schema and application architecture. No production deployment, database change or live function update was performed.


## Live security posture verification — 2026-12-27

Read-only Supabase inspection confirmed the three deployed Edge Functions are active and all have platform JWT verification enabled: `staff-management` v6, `lesson-plan-ai` v2 and `attendance-qr` v9.

The existing `public.audit_logs` table contains 582 rows and a leadership-read policy. The inspection found no staff_profiles audit trigger and no staff_profiles audit entries; the staff-management function does not explicitly write those events yet. This is a follow-up feature, not evidence that audit logging is absent throughout ABLA 360.

Security advisor findings: 20 RLS-enabled tables have no policies. A separate read-only privilege check confirmed none of those tables grants direct access to anon or authenticated roles. The advisor also reports 75 authenticated-executable SECURITY DEFINER functions; each needs a function-specific authorization review, not blanket revocation. Auth leaked-password protection is disabled and must be enabled in the Supabase Dashboard.

No production changes were made during these checks.
