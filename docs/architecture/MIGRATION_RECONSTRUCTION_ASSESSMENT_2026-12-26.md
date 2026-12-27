# ABLA 360 — missing migration reconstruction assessment

Date: 2026-12-26  
Project: Supabase `ffpxqqwtxfffmvmacweo`  
Recovery branch: `recovery/live-schema-baseline-2026-12-26`

## Executive result

The 21 missing migration versions have been reconciled against the live catalogue evidence. The live database contains the end-state objects associated with the feature groups, including the Live Desk registers, curriculum and timetable registers, combined-class sessions, lesson planning, and the staff attendance dashboard summary function.

**The original 21 SQL files have not been recovered.** The catalogue snapshot records current definitions, not the historical SQL statements or the exact intermediate states at each migration boundary. Therefore, recreating 21 files and presenting them as originals would be misleading and could create an unsafe rebuild.

The defensible recovery route is:
1. preserve the encrypted schema-and-data export;
2. obtain a private, reviewable declarative schema source from that export;
3. build a separately labelled current-state baseline on an isolated Supabase/Postgres test environment;
4. reconcile the baseline against the 15 migration files already in source control;
5. validate data restoration, RLS, grants, triggers, functions and Edge Function dependencies;
6. retain the 21 original migration-history identifiers as historical evidence, not as guessed SQL.

## Per-version evidence map

| Missing version | Feature represented | Current-state evidence found | Reconstruction assessment |
|---|---|---|---|
| `20261218072337_add_staff_attendance_dashboard_summary_v1` | Staff attendance dashboard summary | `abla_private.staff_report_card_attendance_summary_v1` and `public.staff_attendance_dashboard_summary_v1` are present in the function catalogue. | Function definition can be recovered from the catalogue; exact original grants, caller contract and intermediate implementation still require review. |
| `20261218130822_create_live_desk_message_registers` | Live Desk message registers | `public.live_desk_system_messages`, `public.live_desk_management_messages`, their indexes, policies and updated-at/audit triggers are present. | Current table/object definitions are evidenced; original table creation sequence and any seed rows are not preserved by catalogue metadata. |
| `20261218130832_tighten_live_desk_message_grants` | Live Desk grants | Live Desk RLS policies and the captured table-grant inventory are available. | Exact historical grant delta cannot be inferred solely from final grants. |
| `20261218130849_audit_live_desk_message_changes` | Live Desk audit trail | `public.audit_live_desk_message_change()` and audit/update triggers on both Live Desk tables are present. | Current trigger/function definitions are evidenced; original migration text and prior trigger state are not. |
| `20261218142158_create_academic_foundation_registers` | Academic foundation | `academic_terms`, `academic_classes`, `academic_assessment_configs`, and academic audit/update triggers are present. | Current objects are evidenced; the precise object subset introduced in this migration is not recoverable from end-state alone. |
| `20261218142242_allow_level_specific_subject_catalogue_entries` | Level-specific subject catalogue | `curriculum_frameworks`, `curriculum_subjects`, and `class_subjects` are present with associated constraints and indexes. | Final constraints/columns can be reviewed; the historical constraint alteration and data conversion sequence cannot be proven. |
| `20261218142254_seed_ghana_curriculum_subject_catalogue` | Ghana curriculum seed data | Curriculum framework and subject tables exist. | Seed rows and their exact ordering/content must be extracted from the encrypted data export or a verified source. Do not invent seed values. |
| `20261218142308_classify_kindergarten_pe_as_timetable_activity` | Kindergarten PE timetable classification | Curriculum/subject catalogue and timetable registers are present. | Requires verified subject-row values and the exact classification rule; catalogue metadata alone is insufficient. |
| `20261218142333_create_teacher_allocation_and_timetable_registers` | Teacher allocation and timetable registers | `academic_class_teacher_assignments`, `academic_subject_teacher_assignments`, `school_timetable_periods`, `class_timetables`, and `class_timetable_entries` are present. | Current definitions are captured; historical creation order and initial seed/configuration are not. |
| `20261218142345_secure_timetable_read_scope_and_validate_assignments` | Timetable read scope and assignment validation | `can_view_class_timetable`, `can_view_class_timetable_entry`, timetable RLS policies and validation functions are present. | Current policy/function definitions are evidenced; exact earlier policy states are not. |
| `20261218150248_make_timetable_periods_day_configurable_and_prevent_overlaps` | Day-configurable timetable periods and overlap prevention | `validate_school_timetable_period()`, overlap trigger and period indexes/constraints are present. | Current validation is evidenced; original alteration sequence is not. |
| `20261218155615_link_timetable_lessons_to_class_teachers` | Link lessons to class teachers | Timetable entries, teacher assignment registers and timetable access functions are present. | Current relationships are evidenced; exact migration delta needs source comparison. |
| `20261218165603_allow_multiple_custom_timed_lessons_per_block` | Multiple custom lesson times per timetable block | Timetable entry validation functions and time fields are present. | Current time validation can be reviewed; earlier single-slot schema and conversion steps are unknown. |
| `20261218170304_add_combined_class_timetable_sessions` | Combined-class timetable sessions | `combined_class_timetable_sessions` and `combined_class_timetable_classes` are present with supporting functions. | Current object definitions are captured; original session creation SQL and initial data are not. |
| `20261218170359_prevent_overlapping_combined_class_sessions` | Prevent overlapping combined sessions | Combined-class validation functions and membership-overlap trigger are present. | Current safeguards are evidenced; historical implementation order is not. |
| `20261218170426_enforce_combined_timetable_conflicts` | Enforce combined timetable conflicts | `validate_combined_session_against_class_timetable`, `validate_combined_session_before_publish`, and entry conflict triggers are present. | Current conflict checks are evidenced; exact prior-to-final change cannot be reconstructed without migration source. |
| `20261218194500_create_academic_lesson_planning_foundation` | Lesson-planning foundation | `lesson_plans`, `lesson_plan_reviews`, indexes, policies and validation/workflow functions are present. | Current definitions are captured; initial schema and any seed/configuration history are not. |
| `20261218194517_secure_lesson_plan_submission_and_review` | Secure lesson-plan submission/review | Lesson-plan RLS policies, `validate_lesson_plan_scope()`, and `enforce_lesson_plan_workflow()` are present. | Current security rules are evidenced; original grant/policy delta is not. |
| `20261218194536_add_atomic_lesson_plan_review_action` | Atomic lesson-plan review action | `public.review_lesson_plan()` is present in the function catalogue. | Current function definition is recoverable; original transaction/error contract and grants require source-level review. |
| `20261218194720_allow_teachers_to_read_academic_terms` | Teacher access to academic terms | `academic_terms_authenticated_read` policy is present. | Final policy is evidenced; previous policy/grant state is not. |
| `20261218194735_validate_lesson_plan_term_and_timetable_dates` | Validate lesson-plan term and timetable dates | `validate_lesson_plan_scope()`, lesson-plan indexes and timetable/term registers are present. | Current validation is evidenced; exact original constraint/trigger evolution is not. |

## Filename/version mismatches

In addition to the 21 live versions with no exact matching SQL filename, the repository inventory contains these similarly named files whose timestamps or names do not exactly match the live migration history:

| Repository file | Live history entry | Treatment |
|---|---|---|
| `20261217000100_student_qr_withdrawal_revocation.sql` | `20261217121208_student_qr_withdrawal_revocation` | Possible counterpart only. Compare SQL contents and live objects before deciding whether this is a renamed/rebased migration. |
| `20261224090000_remove_anon_access_to_public_tables_and_sequences.sql` | `20261224084414_remove_anon_access_to_public_tables_and_sequences` | Possible counterpart only. Do not change timestamps or mark either version repaired without verifying SQL equivalence. |
| `20261226000100_add_two_parent_registration.sql` | `20261226153204_add_two_parent_registration` | Possible counterpart only. Compare exact DDL and historical state before reconciliation. |
| `20261224000200_restrict_internal_accounting_helper.sql` | `20261224081357_restrict_internal_accounting_helper_execution` | Related name, but the live version may contain a distinct execution-scope change. Verify exact SQL before treating as equivalent. |

The repository also contains `20261224000100_harden_public_security_definer_execution.sql`, which does not have an exact same-name live migration entry in the inventory reviewed. Keep it under separate review rather than deleting or renaming it.

These are candidate relationships, not proven equivalences. A filename similarity is not sufficient to rewrite migration history.

## Validation warnings

- A current catalogue cannot reveal every historical `ALTER TABLE`, replaced function body, grant revocation, policy replacement, or temporary intermediate state.
- The Ghana curriculum seed migration is data-bearing. Do not reconstruct it from subject names inferred from memory or curriculum expectations.
- Current-state DDL must be reconciled with existing migrations before it can be used as a clean-install baseline; blindly replaying a full schema dump after earlier migrations can create duplicate objects or incompatible definitions.
- The successful encrypted dump warned of circular foreign-key constraints involving `chart_of_accounts` and `journal_entries`. A restore rehearsal must explicitly handle these dependencies.
- The backup does not include Supabase-managed Auth or Storage contents.
- No restore or migration test has yet been run against an isolated database.

## Security and provenance

- The repository is currently public. The recovery branch contains detailed schema, RLS, grants, function definitions and Edge Function source. These are not pupil row data or credentials, but they disclose internal application architecture. Review repository visibility and the contents of PR #109 before making the recovery evidence more widely available.
- Never place database passwords, backup passphrases, service-role keys, guardian/student data, or decrypted data dumps in Git.
- The encrypted backup remains the protected source for the full data export. Its passphrase must remain separate.

## Decision

Do not fabricate the 21 historical SQL files. The next safe deliverable is a separately labelled, current-state rebuild baseline derived from a reviewed declarative export, tested in isolation. Keep PR #109 as a draft until the baseline and restore rehearsal pass.


## Final recovery disposition — 2026-12-27

This section supersedes the earlier "Decision" and validation statements above where they describe restore or baseline rehearsals as pending.

### Verified outcomes

- Encrypted database backup: downloaded, checksum-verified and retained as a protected recovery artifact.
- Encrypted Storage file backup: downloaded, checksum-verified and decrypted in a controlled verification; the private `student-photos` bucket's two files were included.
- Isolated SQL restore rehearsal: PASS on a disposable local Supabase stack, including foreign-key orphan checks.
- Declarative archive inspection: PASS.
- Declarative current-state clean-install baseline rehearsal: PASS on a disposable local Supabase stack; generated baseline applied successfully and key object counts matched the independent SQL restore rehearsal.
- No production database connection, schema write, data write or migration-history change was made by these rehearsals.

### What remains unresolved

- The original SQL for 21 historical migration versions has not been recovered.
- Four filename/version relationships remain candidates only; none is accepted as equivalent without exact SQL and live-object verification.
- The Ghana curriculum seed migration remains data-bearing and must be reconciled against verified backup rows or another trusted source.
- The current-state baseline is not a reconstruction of historical migration order and has not been applied to production.
- Production forward-migration compatibility is not certified by a clean-install test.

### Approved-safe operating route for future schema changes

1. Preserve all 36 existing production migration-history records and the historical identifiers. Do not fabricate, rename, delete or repair missing versions.
2. Treat the generated declarative baseline as a clean-install reference for a new isolated environment only. Do not apply it to the existing production project.
3. For each future change, author a new, forward-only migration with a new timestamp/version. Do not rewrite old migrations.
4. Test that migration against a disposable database restored from the latest protected backup, and separately against a clean-install environment built from the tested baseline. Compare schema, RLS, grants, triggers, functions and application behaviour relevant to the change.
5. Review the exact SQL and its rollback/recovery implications. Take and verify a fresh encrypted backup before any production application.
6. Apply to production only through an explicitly authorised, controlled release after the test evidence and target project have been checked. If a faithful staging/restore target is unavailable, stop before production and keep the change pending.
7. Recover the curriculum seed data separately from verified source rows; never infer or invent seed records.

### Closure decision

The backup, isolated restore and current-state clean-install baseline evidence phase is complete. Historical migration reconstruction and production forward-migration execution remain deliberately deferred because their source equivalence and production safety are not yet proven. This is a documented safety boundary, not a failed restore and not permission to run `db push`, `db reset` or `migration repair` on production.
