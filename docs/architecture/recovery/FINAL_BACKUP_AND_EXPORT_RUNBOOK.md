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

This inventory is a planning aid, not proof that the encrypted dump has been decrypted or restored. The installed-extension list is not the same as every extension available on the Supabase platform; the isolated environment must create only the extensions actually required by the dump and supported by its runtime.


### Supabase dump scope correction — 2026-12-27

The current Supabase guide distinguishes managed schema definitions from their data: the schema dump excludes the managed `auth` and `storage` schemas, while the data dump includes rows from `auth.users` and Storage tables/metadata. The SQL backup does not include the binary contents of Storage objects. The restore rehearsal must verify Auth user rows against the local Supabase Auth schema and separately record that Storage file bodies are not restored. See https://supabase.com/docs/guides/self-hosting/restore-from-platform.


## Guarded isolated restore workflow — 2026-12-27

PR #110 added and merged the manual workflow to `main`:
https://github.com/owmenhomeslimited-png/abla-360/pull/110

Workflow: **ABLA 360 isolated restore rehearsal**  
File: `.github/workflows/abla-backup-decrypt-inspection.yml`

To run it, an authorised repository user opens GitHub Actions, selects **ABLA 360 isolated restore rehearsal**, chooses **Run workflow** on branch `main`, and enters the exact confirmation `RESTORE-ISOLATED`. The workflow uses the existing `ABLA_BACKUP_PASSPHRASE` repository secret; never paste the passphrase into chat or workflow inputs.

The job downloads the verified artifact, checks hashes, decrypts it only on an ephemeral runner, starts a disposable local Supabase stack, restores roles/schema/data, and checks foreign-key orphan references. It uses no production database URL or credentials, uploads no plaintext, and reports only aggregate counts. It cleans up temporary plaintext and the local stack on exit.

**Status: workflow merged, not yet dispatched, and no restore has yet been declared successful.** A successful SQL restore will still not restore the binary contents of Storage objects, which are not included in this SQL artifact. Auth user rows and Storage metadata are included in the data dump and are checked during the rehearsal.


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

### Current-state migration baseline — still pending

The successful restore rehearsal validates recovery of the database dump in an isolated local Supabase stack; it does not generate or validate a clean-install migration baseline.

The encrypted database artifact contains `declarative-schema.tar.gz.enc`, but its contents have not yet been extracted into a reviewed migration baseline. The next controlled step is to inspect that declarative archive privately on an ephemeral runner, inventory its SQL files/dependency ordering without printing SQL bodies or uploading plaintext, then build a separately labelled baseline on a disposable clean Supabase stack. The baseline must be reconciled against all source-controlled migrations and the live 36-entry migration register.

The 21 missing historical migration files remain unrecovered. Do not recreate them as if they were originals, do not rewrite the production migration register, and do not run migration repair, db push or reset against production. The Ghana curriculum seed data must be sourced from verified backup rows or another trusted source, never guessed.

