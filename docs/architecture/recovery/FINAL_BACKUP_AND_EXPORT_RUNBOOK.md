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

Use a trusted computer or secured CI runner with Supabase CLI installed and authenticated. Do not paste the database password, connection string, service-role key, or backup contents into ChatGPT or a public GitHub repository.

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
