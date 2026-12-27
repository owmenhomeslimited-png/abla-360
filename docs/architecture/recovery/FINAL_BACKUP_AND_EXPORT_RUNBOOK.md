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
- Supabase-managed Auth and Storage content is not included in these database dump commands. Separate recovery arrangements are required for Auth users/settings and Storage objects.
- The data-only dump emitted circular foreign-key warnings for `chart_of_accounts` and `journal_entries`. A restore rehearsal must explicitly handle those dependencies, for example by using a controlled restore sequence and trigger handling in a disposable test database.
- Plaintext dumps were removed from the GitHub runner after encryption.
- The workflow did not execute SQL writes, migrations, resets or restores against production.

## Safe restore rehearsal — not yet completed

1. Download the encrypted artifact from the Actions run above.
2. Verify the ZIP SHA-256 against the value recorded above.
3. In a private working directory, extract the ZIP and verify each encrypted file against `SHA256SUMS.txt`.
4. Decrypt the files using the separate `ABLA_BACKUP_PASSPHRASE` stored in the password manager. Never put the passphrase in shell history, logs or Git.
5. Start a disposable PostgreSQL/Supabase test environment that matches PostgreSQL 17.12 and the required extensions. Do not use the production project.
6. Restore roles and schema into the disposable environment first. Resolve any platform-specific dependencies such as Supabase Auth functions/extensions using the local Supabase stack rather than copying production Auth data.
7. Restore data using a documented method that handles circular foreign keys in `chart_of_accounts` and `journal_entries`. Do not assume a simple data-only replay will work.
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
