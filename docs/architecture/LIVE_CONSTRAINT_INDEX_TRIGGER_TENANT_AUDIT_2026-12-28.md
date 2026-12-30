# ABLA 360 — Live Constraint, Index and Trigger Dependency Audit

**Review date:** 28 December 2026  
**Environment:** Read-only live PostgreSQL catalogue; schemas `public` and `abla_private`.  
**Purpose:** Identify integrity constraints that tenant migration must preserve, scope or redesign.  
**No production changes:** No DDL, DML, function invocation, policy update or index change was performed.

## 1. Verified catalogue totals

| Object | `public` | `abla_private` | Total |
|---|---:|---:|---:|
| Primary-key constraints | 61 | 9 | **70** |
| Foreign-key constraints | 147 | 23 | **170** |
| Unique constraints | 45 | 6 | **51** |
| Check constraints | 159 | 29 | **188** |
| Exclusion constraints | 2 | 0 | **2** |
| **All constraints** | **414** | **67** | **481** |
| Indexes | 193 | 24 | **217** |
| Unique indexes (includes primary indexes) | 114 | 18 | **132** |
| Primary indexes | 61 | 9 | **70** |
| Invalid indexes | 0 | 0 | **0** |
| Partial indexes | 9 | 3 | **12** |
| Non-internal triggers | 99 | 2 | **101** |
| Tables with non-internal triggers | 40 | 1 | **41** |

The trigger catalogue currently returns 101 non-internal triggers (99 public and 2 private). An earlier architecture note recorded 95 triggers. Treat 101 as the latest live catalogue count and reconcile the six-trigger difference against the earlier snapshot before claiming a complete trigger-body review. Trigger counts are not a substitute for reviewing each function body and its caller.

## 2. Tenant-critical uniqueness and global-key candidates

The following live unique constraints are especially important because they currently enforce global uniqueness without a school key. Most should become school-scoped after ownership is added. Some remain globally unique by design (e.g. QR token hash, Auth identity) and should not be changed blindly.

| Table | Current key | Tenant migration decision |
|---|---|---|
| `academic_classes` | `class_code`, `class_name`, `display_order` | Scope by school; repeated class names/order across schools are expected. |
| `academic_terms` | `(academic_year, sequence_number)`, `(academic_year, term_name)` | Scope by school; current-term lifecycle must be independent. |
| `academic_assessment_configs` | `(academic_term_id, education_stage)` | Retain term-stage uniqueness; term itself must be school-owned. |
| `academic_class_teacher_assignments` | `(class_id, staff_profile_id, academic_year)` | Retain or refine with school membership and assignment lifecycle. |
| `academic_subject_teacher_assignments` | `(class_subject_id, staff_profile_id, academic_year)` | Retain or refine with school membership. |
| `academic_subject_results` | `(academic_term_id, student_id, class_subject_id)` | Retain; add same-school composite references. |
| `academic_report_card_details` | `(academic_term_id, student_id)` | Retain; add school ownership and same-school references. |
| `class_subjects` | `(class_id, subject_id, academic_year)` | Retain after class/subject ownership is explicit. |
| `class_timetables` | `(class_id, academic_term_id, version_number)` | Retain; all referenced records must share school. |
| `school_calendar_days` | `calendar_date` | Change to school/date uniqueness. |
| `school_timetable_periods` | `(academic_year, period_code)`, `(academic_year, period_order)` | Scope by school and academic year. |
| `class_master` (private legacy) | `class_name`, `display_order` | Scope by school if still used; otherwise migrate callers before retirement. |
| `attendance_stations` | `station_name` | Scope by school; identical gate names are valid in different schools. |
| `attendance_records` | `(student_id, calendar_day_id)` | Preserve one attendance record per pupil/day; both IDs must be same-school. |
| `attendance_records` | `record_reference` | Decide global UUID/reference policy; do not weaken collision protection. |
| `student_qr_credentials` | `token_hash` | Keep globally unique; credential token hash is a security identifier. |
| `staff_profiles` | `user_id` | Replace one-profile-per-user assumption with global identity plus school-specific membership/employment; preserve Auth identity uniqueness at the identity layer. |
| `guardian_accounts` | `guardian_id`, `user_id` | Redesign explicitly for shared guardian identity and school-scoped guardian profiles; preserve account ownership checks. |
| `invoices` | `invoice_number` | Scope by school; keep existing invoice IDs and numbers. |
| `payments` | `receipt_number` | Scope by school; preserve historical receipt references. |
| `fee_charge_batches` | `batch_reference` | Scope by school. |
| `chart_of_accounts` | `account_code` | Scope to each school's chart or use copied templates; do not share posting accounts. |
| `accounting_years` | `year_code` plus no-overlap exclusion | Scope year code and date exclusion by school. |
| `accounting_periods` | `period_code` plus no-overlap exclusion | Scope period code and date exclusion by school. |
| `bank_statement_imports` | `(account_id, statement_reference)` | Retain; account must be school-owned. |
| `bank_statement_transactions` | `(statement_import_id, line_number)` | Retain; import must be school-owned. |
| `bank_reconciliation_matches` | unique `journal_line_id` and `statement_transaction_id` | Preserve one-to-one matching and same-school constraints. |
| `accounting_event_queue` | `(source_schema, source_table, source_record_id, event_type)` | Preserve idempotency; add trusted school context and same-school source validation. |
| `accounting_source_exclusions` | `(source_schema, source_table, source_record_id)` | Preserve one exclusion per source; derive school from source row. |
| `payment_allocations` | `(payment_id, charge_id)` | Retain; enforce payment, guardian, pupil and charge same-school. |
| `announcement_notification_deliveries` | `(announcement_id, guardian_id, channel)` | Retain; announcement and guardian must share school. |
| `announcement_notification_attempts` | `(delivery_id, attempt_number)` | Retain retry idempotency. |
| `tuition_income_recognition_snapshots` | `(charge_id, confirmation_id)`, `(charge_id, calendar_day_id)` | Retain exactly-once source semantics; all sources same-school. |
| `tuition_income_recognition_ledger` | unique `journal_entry_id`, `(charge_id, calendar_day_id)` | Retain exactly-once recognition and journal linkage. |
| `journal_lines` | `(journal_entry_id, line_number)` | Retain; journal and chart account same-school. |
| `student_guardians` | `(student_id, guardian_id)` | Retain; both parties must share school. |
| `curriculum_frameworks` | `framework_code` | Decide platform-reference vs school-owned provenance before scoping. |
| `curriculum_subjects` | `(framework_id, subject_code)` | Retain within a governed framework/version. |

Other unique constraints observed: combined session/class membership `(session_id,class_id)`; invoice item unique fee charge; journal number; tuition ledger and snapshot idempotency keys. Their uniqueness must be preserved while adding school ownership.

## 3. Exclusion constraints require a school dimension

Two live GiST exclusion constraints prevent overlapping date ranges:
- `accounting_years_no_overlap`: date range overlap is prohibited across the table.
- `accounting_periods_no_overlap`: date range overlap is prohibited across the table.

For multiple schools, overlap should normally be prohibited **within the same school**, not across unrelated schools. The tenant migration must redesign each exclusion constraint to include the school equality dimension (with the appropriate GiST operator class/extension support) and rehearse the constraint on a disposable database. Do not simply drop the exclusions.

## 4. Foreign-key integrity: preserve and strengthen

The live catalogue contains 170 foreign-key constraints: 147 public and 23 private. Existing FKs are predominantly single-column UUID relationships. These prove that a referenced row exists, but do not prove that the referencing and referenced rows belong to the same school.

The migration should:
1. retain current primary keys and UUIDs;
2. add a school ownership key to both sides of each school-owned relationship;
3. add a matching unique key on the referenced side where needed, such as `(school_id,id)`;
4. add composite foreign keys such as `(school_id,student_id)` → `students(school_id,id)`;
5. use deferred validation / `NOT VALID` then `VALIDATE CONSTRAINT` where appropriate for a low-risk expand phase;
6. only make ownership non-null and remove legacy single-column relationships after all data and callers are verified.

Actor references need special care. Current records often point to `staff_profiles.user_id` or Auth users. The new model must reference a school membership or a stable global identity plus a validated school membership. Do not infer school ownership from an actor's current role.

## 5. Check constraints worth preserving

The 188 live CHECK constraints include operational controls that must not be lost during table rebuilds or ownership changes. Examples:
- attendance arrival/departure field consistency, valid statuses, departure-after-arrival and mandatory reasons;
- QR credential token hash length (32 bytes), AES-GCM nonce length (12 bytes), encrypted payload minimum length, positive key version and revocation chronology;
- assessment weighting totals and raw-score limits;
- report-card attendance bounds, promotion outcomes and comment length;
- financial positive/non-zero amounts, allocation/reversal limits and source validation;
- journal line/accounting period and posted-entry lifecycle rules;
- notification attempt/channel and consent state validation;
- staff assignment date and revocation consistency.

The full check-constraint definitions were retrieved from the live catalogue; this summary is not a replacement for preserving each exact expression in the migration source.

## 6. Index findings

- 217 indexes total; 132 are unique (including the 70 primary indexes).
- No invalid indexes were reported in either schema.
- 12 partial indexes exist (9 public, 3 private).
- Indexes must be reviewed after adding school_id: many hot lookups will need `(school_id, ...)` leading columns, especially student/admission, guardian links, term/class results, charges/invoices/payments, attendance/day, announcements/deliveries and queue workers.
- Do not automatically prepend school_id to every index. Preserve global cryptographic uniqueness (e.g. QR token hash), primary-key lookup performance and partial-index predicates.
- Earlier advisory snapshot noted 95 unindexed foreign keys and 30 unused indexes. Those advisory findings are not revalidated by this index-count query; rerun advisors after a tenant migration rehearsal and inspect workload before adding/dropping indexes.

## 7. Trigger count discrepancy and required follow-up

Current live trigger count: 101 non-internal triggers over 41 tables (99 public, 2 private). Earlier notes recorded 95. Before tenant DDL:
- diff the current `pg_trigger` names, tables, enabled state, trigger definition and `pg_get_functiondef` bodies against the earlier saved trigger register;
- determine whether six triggers were added, whether the earlier query filtered trigger types or schema differently, or whether the catalogue changed;
- review each trigger body for school derivation, actor validation, cross-school FKs, audit scope and side effects;
- preserve append-only/immutability and accounting event-capture semantics.

No trigger body was changed or invoked in this review.

## 8. Implementation gates

Do not write or apply the first tenant migration until:
- authoritative migration source reconciliation is resolved;
- all 170 FK relationships are classified as school-owned, global identity, governed platform reference or explicit platform operation;
- all 51 unique constraints and 2 exclusions have a documented keep/scope/redesign decision;
- all 188 checks are preserved or deliberately superseded with an equivalent tested rule;
- all 101 current triggers are reconciled and their function bodies reviewed;
- all 217 indexes are mapped to query paths and migration needs;
- a disposable database rehearsal proves existing ABLA counts, financial totals, QR cryptographic material and historical audit records are preserved;
- two-school adversarial tests pass for direct Data API, RPC, Edge Functions, Storage and background workers.

**Current release status: BASELINE_CONFIRMED_SINGLE_SCHOOL_NOT_TENANT_READY.**
