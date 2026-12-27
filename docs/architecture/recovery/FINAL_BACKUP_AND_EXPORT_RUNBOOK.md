# ABLA 360 — backup, restore rehearsal and migration recovery runbook

Date: 2026-12-26  
Project: Supabase `ffpxqqwtxfffmvmacweo`  
Recovery branch: `recovery/live-schema-baseline-2026-12-26`

## Verified encrypted database backup

The manually triggered GitHub Actions workflow completed successfully.

- Workflow: `Secure ABLA 360 database backup`
- Run: https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52008178689
- Artifact: `abla-360-encrypted-database-backup`
- Artifact ID: `17936663236`
- Size: 2,550,775 bytes
- Expiry: 2027-01-02 (7-day retention)
- Contents: `roles.sql.enc`, `schema.sql.enc`, `data.sql.enc`, `declarative-schema.tar.gz.enc`, `SHA256SUMS.txt`

The ZIP was downloaded and inspected. Its SHA-256 is:

`1e14bd38e2c48c5052a2078bb52fdac1ac70fcdb11d54258e2dddaf4f38dac37`

This matches the GitHub Actions upload digest. Each encrypted payload also matches the SHA-256 manifest inside the ZIP.

**The repository owner should download the artifact before expiry and retain it in a second, private, encrypted location.** Keep the database password and backup encryption passphrase separate in a password manager. Do not paste either secret into chat or commit them.

## Backup scope and cautions

- The workflow exports database roles, schema, data and a Supabase CLI declarative schema snapshot.
- The CLI schema dump excludes the managed Auth and Storage schema definitions, but the data-only dump includes Auth user rows (including `auth.users`) and Storage table metadata. The local Supabase stack supplies the managed schemas/services during restore. The SQL artifact does not include binary Storage object contents, so Storage files still need a separate backup/export. Auth provider settings, JWT/API secrets, SMTP configuration, custom Auth/Storage policies and triggers, Edge Functions, Vault secrets, and other platform configuration may also need separate recreation.
- The data-only dump emitted circular foreign-key warnings for `chart_of_accounts` and `journal_entries`. A restore rehearsal must explicitly handle those dependencies, for example by using a controlled restore sequence and trigger handling in a disposable test database.
- Plaintext dumps were removed from the GitHub runner after encryption.
- The workflow did not execute SQL writes, migrations, resets or restores against production.

## Safe restore rehearsal — not yet completed

1. Download the encrypted artifact from the Actions run above.
2. Verify the ZIP SHA-256 against the value recorded above.
3. In a private working directory, extract the ZIP and verify each encrypted file against `SHA256SUMS.txt`.
4. Decrypt the files using the separate `ABLA_BACKUP_PASSPHRASE` stored in the password manager. Never put the passphrase in shell history, logs or Git.
5. Start a disposable PostgreSQL/Supabase test environment that matches PostgreSQL 17.12 and the required extensions. Do not use the production project.
6. Restore roles and schema into the disposable environment first. Use a local Supabase stack so its managed Auth and Storage schemas/services exist; restore the included Auth user rows and Storage metadata from `data.sql`. Do not copy managed schema definitions from production. The backup does not contain binary Storage object contents.
7. Reset target default privileges before restoring. Restore roles, schema and data using the documented `session_replication_role = replica` approach to handle the circular foreign keys in `chart_of_accounts` and `journal_entries`; then run explicit integrity checks across all foreign keys. Do not assume a successful COPY alone proves referential integrity.
8. Compare object counts and definitions against the committed catalogue evidence: tables, views, functions, policies, triggers, constraints, indexes, grants, sequences and extensions.
9. Run application-level smoke tests for staff sign-in, Student Registry read access, attendance QR flows, timetable, lesson plans, family/guardian access and finance read-only views.
10. Record test results, unresolved gaps and checksums. Destroy the disposable environment after the rehearsal.

No restore has yet been attempted. A successful encrypted upload is not proof that the database can be restored.

## Declarative schema and migration recovery

The encrypted archive contains the Supabase CLI declarative schema output. It represents current schema state; it does not reproduce the historical sequence of migrations.

The 21 missing historical versions and four candidate filename mismatches are assessed in `docs/architecture/MIGRATION_RECONSTRUCTION_ASSESSMENT_2026-12-26.md`.

Do not fabricate original SQL from final-state metadata. Build a separately labelled current-state baseline only after the declarative export has been privately decrypted, reviewed, reconciled with the existing migrations and tested in isolation. The Ghana curriculum seed migration requires verified row data; do not invent subject rows.

## Production safety

Do not run any of the following against production as part of this recovery:
- `supabase db reset`
- `supabase db push`
- `supabase migration repair`
- reconstructed or guessed DDL
- restore operations

Keep all 36 existing production migration-history records intact until a fully reviewed, backed-up and tested recovery plan exists.

## Repository confidentiality

The GitHub repository is currently public. The recovery branch and draft PR expose detailed schema, RLS policies, grants, database function definitions and Edge Function source. They do not include pupil row data or credentials, but they disclose internal application architecture. Do not commit decrypted dumps, student/guardian records, database passwords, service-role keys or backup passphrases. Review repository visibility and the recovery PR contents before further publication.


## Fresh platform inventory for restore planning — 2026-12-27

A fresh read-only inspection of the live project confirmed the following restore-relevant facts:

- PostgreSQL is 17.12 and the project remains `ACTIVE_HEALTHY`.
- The inspected application schemas contain 70 tables: 61 in `public` and 9 in `abla_private`.
- Five extensions are currently installed: `pg_stat_statements` 1.11, `supabase_vault` 0.3.2, `pgcrypto` 1.3, `plpgsql` 1.0 and `uuid-ossp` 1.1.
- Application foreign keys reference Supabase-managed `auth.users`. A plain PostgreSQL test database without the Supabase Auth schema cannot provide a faithful application restore. Prefer a disposable Supabase local stack or explicitly label any Auth stubs as a limited SQL rehearsal, not a full restore.
- The live migration register still reports 36 entries. This inspection was read-only; no production DDL or data was changed.

At the time this inventory was first recorded, it was a planning aid rather than proof of a successful restore. That limitation is superseded by the verified isolated restore results below. The installed-extension list is not the same as every extension available on the Supabase platform; an isolated environment must create only the extensions actually required by the dump and supported by its runtime.


### Supabase dump scope correction — 2026-12-27

The current Supabase guide distinguishes managed schema definitions from their data: the schema dump excludes the managed `auth` and `storage` schemas, while the data dump includes rows from `auth.users` and Storage tables/metadata. The SQL backup does not include the binary contents of Storage objects. The restore rehearsal must verify Auth user rows against the local Supabase Auth schema and separately record that Storage file bodies are not restored. See https://supabase.com/docs/guides/self-hosting/restore-from-platform.


## Guarded isolated restore workflow — 2026-12-27

PR #110 added and merged the manual workflow to `main`:
https://github.com/owmenhomeslimited-png/abla-360/pull/110

Workflow: **ABLA 360 isolated restore rehearsal**  
File: `.github/workflows/abla-backup-decrypt-inspection.yml`

To run it, an authorised repository user opens GitHub Actions, selects **ABLA 360 isolated restore rehearsal**, chooses **Run workflow** on branch `main`, and enters the exact confirmation `RESTORE-ISOLATED`. The workflow uses the existing `ABLA_BACKUP_PASSPHRASE` repository secret; never paste the passphrase into chat or workflow inputs.

The job downloads the verified artifact, checks hashes, decrypts it only on an ephemeral runner, starts a disposable local Supabase stack, restores roles/schema/data, and checks foreign-key orphan references. It uses no production database URL or credentials, uploads no plaintext, and reports only aggregate counts. It cleans up temporary plaintext and the local stack on exit.

**Historical status note:** when this section was first written, the workflow had not yet been dispatched. The successful run and its verified results are recorded in the section below. A SQL restore still does not restore the binary contents of Storage objects, which are covered by the separate encrypted Storage backup.


## Verified recovery results — 2026-12-27 (supersedes earlier pending-status notes)

### Database restore rehearsal

The isolated restore rehearsal completed successfully on 2026-12-27.

- Workflow run: https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52114151387
- The encrypted database artifact passed checksum verification and all four encrypted payloads decrypted on the ephemeral runner.
- Roles, schema and SQL data restore: PASS.
- Foreign-key orphan check across the restored database: PASS.
- Aggregate restored counts: 4 Auth users, 1 Storage bucket, 2 Storage object metadata rows, 70 application tables, 118 application policies and 101 application triggers.
- The local Supabase stack and plaintext working files were removed by runner cleanup.
- No production database URL or credentials were supplied to the workflow. No production database changes were made.

This is a successful isolated database restore rehearsal. It does not restore project-level Auth provider settings, SMTP/JWT/API secrets, Vault secrets, Edge Functions or other platform configuration. The SQL dump contains Storage metadata, not binary Storage object contents.

### Separate encrypted Storage file backup

The private `student-photos` bucket was backed up separately after the scoped read-only Supabase access token was saved in the GitHub `SUPABASE_ACCESS_TOKEN` repository secret.

- Workflow run: https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52126769954
- Artifact: `abla-360-encrypted-storage-backup`
- Artifact ID: `17984105322`
- GitHub artifact size: approximately 302 KB.
- GitHub digest: `sha256:def823db4feab3b95b117d6fc063eb25a87b8736d9a2f8dd961a660e544da03b`
- Actual files downloaded: 2; total downloaded bytes: 308,657.
- Encryption, decryption and archive readability verification: PASS.
- Encrypted artifact was downloaded and its local ZIP digest matched GitHub's artifact digest.
- The workflow used read-only access and did not modify production Storage objects.

The database and Storage ZIP files were downloaded separately. Keep both encrypted files in a second private location, and keep the existing `ABLA_BACKUP_PASSPHRASE` separate. Never commit either ZIP or any decrypted content to this public repository. The Storage artifact has seven-day retention and is expected to expire on 2027-01-03; the database artifact is expected to expire on 2027-01-02.

### Current-state migration baseline — archive verified; clean-install rehearsal pending

The declarative archive inspection completed successfully.

- Workflow run: https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52132382077
- All four encrypted backup payloads passed checksum verification and decryption on an ephemeral runner.
- Declarative archive integrity: PASS; 250 archive members were inventoried by filename only.
- No SQL was executed, no production database connection was made, and no plaintext artifact was uploaded or retained.

A second guarded workflow has been added on the recovery branch:

- File: `.github/workflows/abla-declarative-baseline-rehearsal.yml`
- Branch: `recovery/live-schema-baseline-2026-12-26`
- Commit: `7a2bceb8fbd953398d6db18dd5e39d476a150ebc`
- Manual confirmation: `BASELINE-ISOLATED`

This workflow decrypts only the declarative archive on an ephemeral runner, validates archive paths, generates a separately labelled clean-install migration with pg-delta and a destructive-change guard, then applies it only to a disposable local Supabase stack. It checks that the rebuilt application table, policy and trigger counts match the successful SQL restore rehearsal (70 / 118 / 101). It does not use the production database URL, alter production migration history, upload plaintext or commit the generated migration. **Status: workflow created and statically checked; isolated run still pending.**

The declarative export is a current-state snapshot, not recovered historical migration source. The 21 missing historical migration files remain unrecovered. Do not recreate them as if they were originals, rewrite the production migration register, or run migration repair, db push or reset against production. The Ghana curriculum seed data must be sourced from verified backup rows or another trusted source, never guessed.

## Declarative baseline isolated rehearsal — PASS (2026-12-27)

The guarded current-state baseline rehearsal has now completed successfully.

- Workflow: **ABLA 360 declarative baseline isolated rehearsal**
- Run: [#2](https://github.com/owmenhomeslimited-png/abla-360/actions/workflows/abla-declarative-baseline-rehearsal.yml) on `recovery/live-schema-baseline-2026-12-26`
- Commit: `904499c8608cd9f198b2e868f30149179b752a56`
- Duration: 2m 31s
- Encrypted backup checksum verification: PASS.
- Declarative archive decryption and safe extraction: PASS; 250 archive members and 237 schema files.
- Baseline generation with destructive-change guard: PASS; exactly one generated migration (1,842,006 bytes).
- Disposable local Supabase stack startup and clean-install migration application: PASS.
- Aggregate application counts: 70 tables, 118 policies, 101 triggers, 132 functions and 25 views.
- The table, policy and trigger counts match the independent isolated SQL restore rehearsal.
- Production database connection: NONE. Production migration history changes: NONE. Plaintext artifact upload: NONE.
- Temporary plaintext and the disposable local stack were removed by runner cleanup.

The generated baseline migration was tested but not committed or applied to production. This result validates a clean-install current-state schema baseline in the tested local environment; it does not recover the missing historical migration SQL or prove production forward-migration compatibility. The 21 missing historical versions and four unverified filename/version mismatch candidates remain unresolved. Keep production migration history intact and do not run `db push`, `db reset` or `migration repair` against production.

The workflow emitted a Node.js 20 deprecation warning for the pinned `actions/download-artifact` action being forced to Node.js 24 by GitHub. The run itself succeeded; track the action/runtime compatibility update separately rather than changing a passing recovery workflow without testing.


## Final recovery disposition and forward-migration boundary — 2026-12-27

The successful isolated SQL restore and declarative clean-install baseline rehearsals recorded above complete the recovery-evidence phase. Earlier sections that say either rehearsal is pending are historical notes and are superseded by the verified results above.

The clean-install baseline is a separately labelled current-state schema reference. It is not the missing historical migration sequence and is not a production deployment package.

For future schema work, preserve the 36 existing production migration-history records. Create only new forward-only migrations with new versions; test each against both a disposable restored copy and a clean-install environment based on the tested baseline. Review SQL, RLS, grants, triggers, functions and relevant application behaviour. Take and verify a fresh encrypted backup before any authorised production release. If a faithful staging/restore target or adequate test evidence is unavailable, do not apply the migration to production.

The 21 missing historical SQL files, four unverified filename/version candidates and Ghana curriculum seed provenance remain unresolved. Do not fabricate historical SQL, rename or repair migration history, or run `supabase db push`, `supabase db reset` or `supabase migration repair` against production as part of this recovery.

**Phase status: recovery backup, isolated restore and current-state clean-install baseline evidence complete. Historical migration recovery and production forward-migration execution remain deferred pending verified source and controlled release evidence.**


## Live security checks — 2026-12-27

The active ABLA Supabase project was inspected read-only. The deployed `staff-management` (v6), `lesson-plan-ai` (v2) and `attendance-qr` (v9) functions are ACTIVE and have platform JWT verification enabled.

The existing `public.audit_logs` table has 582 rows and a leadership-read policy, but no staff_profiles audit trigger or staff_profiles audit entries were found. Staff-administration audit events should be added in a separate tested change.

The security advisor reports 20 RLS-enabled tables without policies. A privilege check confirmed none grants direct table access to anon or authenticated roles. It also reports 75 authenticated-executable SECURITY DEFINER functions; review individually rather than revoking in bulk. Auth leaked-password protection is disabled and needs to be enabled in the Dashboard.

No production database, function deployment or Auth setting was changed by this inspection.
