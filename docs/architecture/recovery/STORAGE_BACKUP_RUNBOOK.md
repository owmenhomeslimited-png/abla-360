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


## Verified encrypted Storage backup — 27 December 2026

The manual Storage backup workflow completed successfully:

- Workflow run: [52126769954](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52126769954)
- Job: `storage-backup` — all steps succeeded.
- Encrypted artifact: `abla-360-encrypted-storage-backup`
- Artifact ID: `17984105322`
- Artifact size: 308,783 bytes
- SHA-256 digest reported by GitHub: `def823db4feab3b95b117d6fc063eb25a87b8736d9a2f8dd961a660e544da03b`
- Created: 27 December 2026 15:15:47 UTC
- Expires: 3 January 2027 15:15:46 UTC
- Source inventory: private `student-photos` bucket; 2 objects; 308,657 bytes.

The workflow verified that the encrypted payload could be decrypted and its tar archive was readable before upload. The backup did not modify Storage. The artifact is still encrypted and has a seven-day retention window; retain a separate secure copy before expiry.

**Outstanding:** perform an isolated Storage restore rehearsal into a disposable local Supabase stack, verify the restored object count and byte totals, and compare file checksums. A successful encrypted backup is not yet proof of a successful restore. Never use the production bucket as a restore target.


## Isolated Storage restore rehearsal added — 28 December 2026

PR #161 added a second job, `storage-restore-rehearsal`, to the existing manual encrypted Storage backup workflow. It runs automatically after a successful backup in the same workflow run.

The restore job:

- downloads the encrypted artifact from that run and verifies its SHA-256 manifest;
- decrypts it only on the ephemeral GitHub runner;
- rejects absolute/traversal paths, symlinks and hard links during archive extraction;
- starts a disposable local Supabase stack and creates a private test bucket;
- uploads each object, downloads it again, compares per-object SHA-256 checksums, and checks the restored object count and total bytes against the backup job's recorded totals;
- stops the local stack and removes temporary plaintext on exit.

### Run the combined backup and restore rehearsal

1. Open the repository's **Actions** tab.
2. Select **ABLA 360 encrypted Storage file backup**.
3. Select branch `main` and choose **Run workflow**.
4. Enter the exact confirmation `BACKUP-STORAGE` and start the run.
5. Confirm both `storage-backup` and `storage-restore-rehearsal` jobs succeed.

The workflow still requires the existing `SUPABASE_ACCESS_TOKEN` and `ABLA_BACKUP_PASSPHRASE` GitHub repository secrets. Never paste either secret into chat or workflow inputs. The new restore job uses no production URL, access token or bucket credentials.

**Status at documentation time:** workflow code merged; first end-to-end Storage restore run is still pending. Do not mark Storage restore readiness complete until both jobs pass. The previous verified artifact from run 52126769954 remains available until 3 January 2027 15:15:46 UTC.
