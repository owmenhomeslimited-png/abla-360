# ABLA 360 migration-history reconciliation — 26 December 2026

## Current verified position

Read-only comparison of the live Supabase migration list and the `main` branch migration directory after PR #106 was merged.

| Measure | Count |
|---|---:|
| Live applied migration entries | 36 |
| SQL migration files on `main` | 16 |
| Exact version-and-name matches | 11 |
| Live entries without an exact repository file | 25 |
| Same-name/version mismatches | 3 |
| Possible differently named counterpart | 1 |
| Live entries with no repository candidate | 21 |
| Repository files not present by exact version in live history | 5 |

The newly applied family-link security migration is now synchronised exactly:
`20261226164654_restrict_student_guardian_link_writes.sql`.
PR #106 was merged after both the two-parent registration validation and QR release validation passed.

## Remaining live migrations without exact repository files

### No repository candidate (21)

```text
20261218072337_add_staff_attendance_dashboard_summary_v1
20261218130822_create_live_desk_message_registers
20261218130832_tighten_live_desk_message_grants
20261218130849_audit_live_desk_message_changes
20261218142158_create_academic_foundation_registers
20261218142242_allow_level_specific_subject_catalogue_entries
20261218142254_seed_ghana_curriculum_subject_catalogue
20261218142308_classify_kindergarten_pe_as_timetable_activity
20261218142333_create_teacher_allocation_and_timetable_registers
20261218142345_secure_timetable_read_scope_and_validate_assignments
20261218150248_make_timetable_periods_day_configurable_and_prevent_overlaps
20261218155615_link_timetable_lessons_to_class_teachers
20261218165603_allow_multiple_custom_timed_lessons_per_block
20261218170304_add_combined_class_timetable_sessions
20261218170359_prevent_overlapping_combined_class_sessions
20261218170426_enforce_combined_timetable_conflicts
20261218194500_create_academic_lesson_planning_foundation
20261218194517_secure_lesson_plan_submission_and_review
20261218194536_add_atomic_lesson_plan_review_action
20261218194720_allow_teachers_to_read_academic_terms
20261218194735_validate_lesson_plan_term_and_timetable_dates
```

These are the missing attendance, Live Desk, academic catalogue, timetable, combined-class and lesson-planning migrations. Exact SQL was not found in the relevant accessible GitHub branch tips checked during this refresh. Do not recreate these files from guessed SQL.

### Same-name timestamp mismatches (3)

| Live applied version | Repository candidate |
|---|---|
| `20261217121208_student_qr_withdrawal_revocation` | `20261217000100_student_qr_withdrawal_revocation.sql` |
| `20261224084414_remove_anon_access_to_public_tables_and_sequences` | `20261224090000_remove_anon_access_to_public_tables_and_sequences.sql` |
| `20261226153204_add_two_parent_registration` | `20261226000100_add_two_parent_registration.sql` |

Names suggest possible counterparts, but the original SQL/version relationship has not been verified. Do not rename or mark these as reconciled solely because names match.

### Possible differently named counterpart (1)

- Live: `20261224081357_restrict_internal_accounting_helper_execution`
- Repository candidate: `20261224000200_restrict_internal_accounting_helper.sql`

The candidate revokes execution on `public.is_accounting_source_excluded(text, uuid)`, and the live ACL currently denies `anon` and `authenticated` execution. This supports a possible semantic relationship, not proof that the checked-in SQL is the exact historical migration.

## Repository-only migration files (5)

- `20261217000100_student_qr_withdrawal_revocation.sql`
- `20261224000100_harden_public_security_definer_execution.sql`
- `20261224000200_restrict_internal_accounting_helper.sql`
- `20261224090000_remove_anon_access_to_public_tables_and_sequences.sql`
- `20261226000100_add_two_parent_registration.sql`

The first, third, fourth and fifth have candidate live counterparts described above. The hardening migration has no exact live version in the current migration register; compare effective live ACLs before deciding whether it was superseded, applied by another mechanism, or remains repository-only.

## Recovery work performed

- Re-read the live Supabase migration list: 36 entries.
- Re-enumerated `main`: 16 SQL migration files.
- Reconfirmed 11 exact matches and classified the remaining 25 live entries.
- Inspected relevant academic, timetable, attendance, Live Desk, security and recovery branch tips. The 21 December 18 SQL files were not recovered.
- Reviewed the three repository candidate SQL files for QR withdrawal, accounting helper restriction and anonymous public-table grants. Their contents do not establish exact historical equivalence.
- Confirmed PR #106 merged and both relevant GitHub Actions validations passed.
- Confirmed the family-link correction remains applied in production; existing pupil–guardian links and guardian accounts were not modified.

## Safe next steps

1. Request an authoritative copy of the original migration directory from the developer workstation, local clone, deployment workspace, external backup or archived release.
2. Compare recovered SQL byte-for-byte and semantically with the exact live migration version/name and current database catalogue.
3. For files that cannot be recovered, design a reviewed schema-baseline approach from a live schema export. A catalogue inventory is not itself an executable migration.
4. Test the reconstructed history against an isolated local PostgreSQL/Supabase environment, including a clean rebuild and schema-diff review.
5. Only after the rebuild is reproducible should a separate migration release process be considered.

## Production safeguards

- Do not run `supabase migration repair`, `supabase db push`, `db reset` or any bulk history rewrite against production to silence the mismatch.
- Do not fabricate historical migration SQL from current schema objects.
- Do not create a Supabase development branch without explicit cost approval; the user prefers to avoid additional Supabase spend.
- Do not change existing production data or family links during migration-history recovery.

**Status:** The family-link security correction is live and repository-synchronised. Historical migration recovery remains incomplete because the original December 18 SQL is not present in the currently accessible GitHub sources.


## Live reconciliation refresh — 28 December 2026

A fresh read-only comparison was performed against the live Supabase migration register and the current `main` branch migration directory on 28 December 2026. No migration or schema changes were made.

| Measure | Current count |
|---|---:|
| Live applied migration entries | 37 |
| SQL migration files on `main` | 21 |
| Exact version-and-name matches | 11 |
| Live entries without an exact repository file | 26 |
| Same-name timestamp/version candidates (unverified) | 4 |
| Live entries without an exact-name repository candidate | 22 |
| Repository-only migration files | 10 |

The 22 live entries without an exact-name repository candidate are the 21 December 18 historical migrations listed above, plus:

- `20261224081357_restrict_internal_accounting_helper_execution`

The repository contains a differently named candidate, `20261224000200_restrict_internal_accounting_helper.sql`. Its relationship remains unproven; do not rename it or mark it as the original migration.

The four same-name candidates with version mismatches are:

| Live applied version | Repository candidate |
|---|---|
| `20261217121208_student_qr_withdrawal_revocation` | `20261217000100_student_qr_withdrawal_revocation.sql` |
| `20261224084414_remove_anon_access_to_public_tables_and_sequences` | `20261224090000_remove_anon_access_to_public_tables_and_sequences.sql` |
| `20261226153204_add_two_parent_registration` | `20261226000100_add_two_parent_registration.sql` |
| `20261227204111_restrict_class_assignments_to_teaching_roles` | `20261227000100_restrict_class_assignments_to_teaching_roles.sql` |

Matching names are not proof of byte-for-byte or semantic equivalence. Preserve the live migration register unchanged until each candidate is verified against authoritative source and the deployed database state.

The ten repository-only migration files at this refresh are:

- `20261217000100_student_qr_withdrawal_revocation.sql`
- `20261224000100_harden_public_security_definer_execution.sql`
- `20261224000200_restrict_internal_accounting_helper.sql`
- `20261224090000_remove_anon_access_to_public_tables_and_sequences.sql`
- `20261226000100_add_two_parent_registration.sql`
- `20261227000100_restrict_class_assignments_to_teaching_roles.sql`
- `20261227000300_school_sales_inventory_foundation.sql`
- `20261227000400_controlled_accounting_year_transition.sql`
- `20261227000500_opening_balance_register_foundation.sql`
- `20261227000600_verified_fee_health_summary.sql`

**Disposition:** 37 live history entries are preserved. No historical SQL was fabricated, no migration was renamed, no migration repair was run, and no production schema or data was changed. Continue source recovery and isolated clean-install validation only.
