# Supabase Migration History Reconciliation

Snapshot date: 25 December 2026  
Project: `ffpxqqwtxfffmvmacweo`  
Purpose: read-only inventory to prevent unsafe migration repair or schema drift.

## Summary

- Live Supabase migration history: **31** entries.
- Migration SQL files present in repository `supabase/migrations`: **11**.
- Exact version-and-name matches: **7**.
- Live entries without an exact repository filename: **24**.
- Repository SQL files without an exact live version/name match: **4**.
- Same-name timestamp mismatches and possible renamed counterparts require source-level review.

This is a reconciliation blocker, not permission to modify migration history.

## Live migration history (read from Supabase)

| Version | Name |
|---|---|
| 20261217121208 | student_qr_withdrawal_revocation |
| 20261218072337 | add_staff_attendance_dashboard_summary_v1 |
| 20261218130822 | create_live_desk_message_registers |
| 20261218130832 | tighten_live_desk_message_grants |
| 20261218130849 | audit_live_desk_message_changes |
| 20261218142158 | create_academic_foundation_registers |
| 20261218142242 | allow_level_specific_subject_catalogue_entries |
| 20261218142254 | seed_ghana_curriculum_subject_catalogue |
| 20261218142308 | classify_kindergarten_pe_as_timetable_activity |
| 20261218142333 | create_teacher_allocation_and_timetable_registers |
| 20261218142345 | secure_timetable_read_scope_and_validate_assignments |
| 20261218150248 | make_timetable_periods_day_configurable_and_prevent_overlaps |
| 20261218155615 | link_timetable_lessons_to_class_teachers |
| 20261218165603 | allow_multiple_custom_timed_lessons_per_block |
| 20261218170304 | add_combined_class_timetable_sessions |
| 20261218170359 | prevent_overlapping_combined_class_sessions |
| 20261218170426 | enforce_combined_timetable_conflicts |
| 20261218194500 | create_academic_lesson_planning_foundation |
| 20261218194517 | secure_lesson_plan_submission_and_review |
| 20261218194536 | add_atomic_lesson_plan_review_action |
| 20261218194720 | allow_teachers_to_read_academic_terms |
| 20261218194735 | validate_lesson_plan_term_and_timetable_dates |
| 20261223214658 | create_primary_assessment_registers |
| 20261223223645 | add_secure_report_card_details |
| 20261223224455 | add_report_card_attendance_summary_rpc |
| 20261223224547 | secure_report_card_attendance_rpc |
| 20261224081212 | revoke_authenticated_execute_on_security_definer_triggers |
| 20261224081357 | restrict_internal_accounting_helper_execution |
| 20261224081638 | optimise_rls_auth_function_evaluation |
| 20261224083523 | consolidate_duplicate_academic_read_policies |
| 20261224084414 | remove_anon_access_to_public_tables_and_sequences |

## Repository migration files (read from GitHub main at snapshot)

| Filename |
|---|
| 20261217000100_student_qr_withdrawal_revocation.sql |
| 20261223214658_create_primary_assessment_registers.sql |
| 20261223223645_add_secure_report_card_details.sql |
| 20261223224455_add_report_card_attendance_summary_rpc.sql |
| 20261223224547_secure_report_card_attendance_rpc.sql |
| 20261224000100_harden_public_security_definer_execution.sql |
| 20261224000200_restrict_internal_accounting_helper.sql |
| 20261224081212_revoke_authenticated_execute_on_security_definer_triggers.sql |
| 20261224081638_optimise_rls_auth_function_evaluation.sql |
| 20261224083523_consolidate_duplicate_academic_read_policies.sql |
| 20261224090000_remove_anon_access_to_public_tables_and_sequences.sql |

## Known comparisons

Exact version-and-name matches (7):
- `20261223214658_create_primary_assessment_registers`
- `20261223223645_add_secure_report_card_details`
- `20261223224455_add_report_card_attendance_summary_rpc`
- `20261223224547_secure_report_card_attendance_rpc`
- `20261224081212_revoke_authenticated_execute_on_security_definer_triggers`
- `20261224081638_optimise_rls_auth_function_evaluation`
- `20261224083523_consolidate_duplicate_academic_read_policies`

Same-name, different-version cases requiring source comparison:
- Live `20261217121208_student_qr_withdrawal_revocation` vs repository `20261217000100_student_qr_withdrawal_revocation.sql`.
- Live `20261224084414_remove_anon_access_to_public_tables_and_sequences` vs repository `20261224090000_remove_anon_access_to_public_tables_and_sequences.sql`.

Potential renamed counterpart requiring source comparison:
- Live `20261224081357_restrict_internal_accounting_helper_execution` vs repository `20261224000200_restrict_internal_accounting_helper.sql`.

The repository also contains `20261224000100_harden_public_security_definer_execution.sql`; this inventory does not establish an exact live counterpart. Do not infer that it is safe to apply.

## Required reconciliation process

1. Recover the original migration sources from Git history, backups, CI artifacts or a trusted project export where available.
2. For every live migration, locate the exact original SQL and compare it with the repository file or live schema effects.
3. If original source cannot be recovered, create a reviewed schema baseline from the live database and document object-level provenance. A baseline must be tested on an isolated project.
4. Reconstruct the full chain in an isolated Supabase project/database and verify it creates the expected schema and security posture.
5. Compare reconstructed schema, functions, triggers, grants, RLS policies and extensions against live.
6. Obtain a reviewed recovery plan before any production migration operation.

## Prohibited shortcuts

- Do not edit `supabase_migrations.schema_migrations` directly.
- Do not use migration repair to mark unknown SQL as applied.
- Do not run `supabase db push` against production while this mismatch is unresolved.
- Do not fabricate missing historical migration files from migration names alone.
- Do not apply the Parent Web Push subscription migration until this gate is closed.

This document records observations only; no production database state was changed.

## Repository history recovery check (25 December 2026)

A read-only GitHub history review was performed after this inventory was drafted:

- Queried the complete commit history returned for `supabase/migrations` (8 commits affecting the current tracked migration directory).
- Checked the dedicated `chore/sync-latest-supabase-migrations` branch; it contains the same 11 tracked SQL files and did not restore the missing historical sources.
- Searched the repository code index for representative missing migration names covering the academic foundation, Live Desk registers, teacher/timetable registers and lesson-planning foundation; no source files were returned.
- Re-read the live Supabase migration list; it remains 31 entries, matching the inventory above.

Conclusion: the repository's accessible current history does not contain enough original SQL to reconstruct the missing migration chain. This does not prove that no external backup or export exists. The migration gate therefore remains **open**. Next safe recovery route is a trusted Supabase backup/project export or a carefully reviewed live-schema baseline, followed by isolated reconstruction and comparison. No production SQL, migration-history edits, branch creation or paid compute was used in this investigation.
