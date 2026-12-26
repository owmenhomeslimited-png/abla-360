# ABLA 360 — final backup and schema-export runbook

This runbook is for the remaining operations that cannot be completed by the currently connected GitHub/Supabase tools.

## Current status

The live Supabase database was inspected read-only. Recovery evidence is committed on branch `recovery/live-schema-baseline-2026-12-26`.

The connected tools do not expose:
- a downloadable full database backup (schema + data),
- a Supabase CLI shell or container runtime,
- the database password / connection URI needed by `pg_dump`.

No backup has been claimed or fabricated. Do not treat the JSON catalogue snapshots as a restorable database backup.

## Required full backup\n\nThe linked Supabase organisation is confirmed on the **Free** plan. Supabase's current backup documentation says automatic daily database backups are provided for Pro, Team and Enterprise projects; Free projects should export their own backups using the CLI. Do not upgrade the plan just for this recovery without first comparing cost and alternatives.

A manually triggered GitHub Actions workflow has been prepared at `.github/workflows/abla-secure-db-backup.yml`. It uses the GitHub-hosted runner (Docker is available), runs the official Supabase declarative schema export, creates role/schema/data dumps, encrypts each output with OpenSSL, removes plaintext from the runner workspace, and uploads only encrypted files as a one-day artifact. It does not run automatically.\n\nBefore running it, add these two **repository Actions secrets** under GitHub → Settings → Secrets and variables → Actions:\n- `ABLA_DB_URL`: the PostgreSQL connection URI copied securely from Supabase Dashboard → ABLA-360 → Connect.\n- `ABLA_BACKUP_PASSPHRASE`: a randomly generated passphrase of at least 24 characters. Store it separately in a password manager; it is required to decrypt the backup.\n\nNever paste either secret into ChatGPT, commit them to the repository, or print them in workflow logs. The repository is public, so only the encrypted artifact is retained by Actions. Download it within 24 hours and move it to encrypted private storage. Do not leave it as the only backup copy.

1. Open Supabase Dashboard → ABLA-360 → Connect and copy a database connection string using a secure session.
2. Run the Supabase CLI dump commands from the repository root, storing output outside the public repository and encrypting it at rest:

```sh
supabase db dump --db-url "$SUPABASE_DB_URL" -f /secure-backup/abla-roles.sql --role-only
supabase db dump --db-url "$SUPABASE_DB_URL" -f /secure-backup/abla-schema.sql
supabase db dump --db-url "$SUPABASE_DB_URL" -f /secure-backup/abla-data.sql --use-copy --data-only
```

3. Keep all three files in encrypted, access-controlled storage. The data dump may contain pupil/guardian personal information and authentication-related records. Never commit it to GitHub.
4. Record backup date, Postgres version (17.12), file sizes and SHA-256 checksums in a private backup log.
5. Verify the files can be read and restore them only into an isolated test database, never over production.

## Declarative schema export

With the CLI authenticated and the project linked, from the repository root:

```sh
supabase db schema declarative generate --remote
```

This exports schema files under `supabase/schemas/`; it does not export table data and does not reconstruct the original historical migration sequence.

Commit the export to the recovery branch only after checking for secrets, unexpected data literals, and unintended changes. Do not run declarative `sync` against the incomplete historical migration chain.

## Historical migrations

The 21 missing migration versions are documented in `MIGRATION_RECOVERY_WORKLOG_2026-12-26.md`. The captured live object definitions can guide reconstruction, but they cannot prove the exact historical SQL or ordering. Any reconstructed migrations must be labelled as reconstructed and tested against a clean isolated Postgres/Supabase instance.

## Production safety

Do not run any of the following against production as part of recovery:
- `supabase db reset`
- `supabase db push`
- `supabase migration repair`
- reconstructed or guessed DDL
- a restore operation

Production migration history and school data must remain unchanged until a verified, backed-up, tested recovery plan exists.
