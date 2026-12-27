# ABLA 360 Storage file backup runbook

## Scope

The database backup contains Storage bucket/object metadata, not the binary files stored by the Storage API. The live project currently has one private bucket, `student-photos`, with 2 objects and approximately 308,657 bytes recorded in object metadata. This inventory was obtained from aggregate metadata only; object names and file contents were not inspected.

## Workflow

Workflow: `.github/workflows/abla-storage-backup.yml`

- Manual dispatch only, from `main`.
- Requires the exact input `BACKUP-STORAGE`.
- Uses Supabase CLI 3.8.0 and the documented remote Storage copy command.
- Downloads the private bucket to an ephemeral GitHub runner.
- Encrypts the archive using AES-256-CBC with PBKDF2 (200,000 iterations), using the existing `ABLA_BACKUP_PASSPHRASE` secret.
- Verifies that the encrypted archive decrypts and that the tar archive is readable.
- Uploads only the encrypted archive and checksum as a GitHub Actions artifact with 7-day retention.
- Does not upload plaintext files or print object paths.
- Does not modify Storage objects, bucket settings, policies, or database rows.

## Required GitHub secret

The workflow requires a repository Actions secret named `SUPABASE_ACCESS_TOKEN`. It is not possible to read or infer its value from the repository.

Create a dedicated Supabase personal access token in the Supabase account dashboard, then add it to GitHub:

1. Open the Supabase account dashboard and create a personal access token.
2. Copy it once; do not send it in ChatGPT or commit it to the repository.
3. In GitHub, open Settings → Secrets and variables → Actions → New repository secret.
4. Name it exactly `SUPABASE_ACCESS_TOKEN` and paste the token as its value.
5. Keep the existing `ABLA_BACKUP_PASSPHRASE` secret unchanged.

A Supabase personal access token grants account-level Management API access. Treat it as highly sensitive, use a dedicated token for this backup job, and revoke it when it is no longer required. Never place it in a workflow file, issue, commit, or chat message.

## Run

Open the Actions tab, choose **ABLA 360 encrypted Storage file backup**, select branch `main`, enter `BACKUP-STORAGE`, and run the workflow. Do not share either secret.

After the run succeeds, verify the encrypted artifact is present and retain an independent copy. GitHub artifact retention is only 7 days; it is not a permanent archive.

## Restore

The encrypted file archive must be decrypted with the same backup passphrase and restored to the matching bucket only after its bucket configuration and policies have been recreated or verified. Do not restore into production as a test. The next phase is to add an isolated local Storage restore rehearsal and compare restored object count/byte totals against the backup inventory.

## Limitations

- This is a manual one-time workflow, not a scheduled backup.
- The backup artifact expires after 7 days unless downloaded and retained elsewhere.
- The GitHub repository is public; only encrypted files may be uploaded as workflow artifacts.
- The Storage API backup does not replace the database metadata backup. Both are required for a complete Storage recovery.
- The project’s bucket is private. Keep it private; do not change its visibility to simplify backup.
