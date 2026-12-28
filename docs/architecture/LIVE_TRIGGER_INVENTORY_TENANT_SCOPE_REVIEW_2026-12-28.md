# ABLA 360 — Live Trigger Inventory and Tenant-Scope Review

**Review date:** 28 December 2026  
**Source:** Live PostgreSQL `pg_trigger`, `pg_proc`, `pg_get_triggerdef` and selected `pg_get_functiondef` outputs for `public` and `abla_private`.  
**Scope:** All non-internal triggers were enumerated; selected trigger functions were read in this pass and cross-referenced with the previously documented finance, academic, attendance and communications reviews.  
**Safety:** Read-only. No trigger was disabled, changed or invoked.

## 1. Current live inventory and reconciliation

Current catalogue:
- **101 non-internal triggers**: 99 in `public`, 2 in `abla_private`.
- **41 tables** with non-internal triggers: 40 public tables and 1 private table.
- The triggers call **44 distinct trigger functions** (43 public and 1 private), as reconciled in section 7.
- All 101 triggers are enabled in the live catalogue.
- Trigger functions use empty `search_path` settings where inspected; the two private attendance-event immutability triggers are SECURITY INVOKER, while many validation/audit functions are SECURITY DEFINER.

An earlier project note recorded 95 triggers. This is not silently reconciled: the current live count is 101. The earlier number may reflect a different snapshot or filter. The exact live inventory below is the working baseline for the next migration phase.

## 2. Trigger-function inventory by responsibility

| Responsibility | Trigger functions / sites | Tenant migration requirement |
|---|---|---|
| Academic audit | `audit_academic_register_change` (9 sites) | Add explicit school context to audit events. Preserve old/new snapshots and actor. |
| Academic updated timestamps | `set_updated_at` (13 sites) | Retain; timestamps do not replace ownership validation. |
| Invoice audit | `audit_abla_invoice_records` (2 sites) | Add school attribution to audit records; preserve invoice/item audit trail. |
| Invoice immutability | `prevent_abla_invoice_changes` (2 sites) | Keep immutable invoice and item controls; corrections through authorised process. |
| Invoice item validation | `validate_abla_invoice_item` (1 site) | Existing same-pupil and same-year/term validation must be extended to same-school invoice/charge/pupil references. |
| Financial audit | `record_financial_audit` (17 sites) | Include immutable school scope and membership actor context; preserve full audit evidence. |
| Accounting event capture | `capture_accounting_event` (7 sites) | Derive school from trusted source row, add school to queue, preserve idempotency and worker locking. |
| Financial immutability | `prevent_financial_record_changes` (9 sites), `prevent_fee_charge_deletion`, `prevent_journal_entry_deletion`, `prevent_accounting_source_exclusion_changes`, `prevent_tuition_recognition_snapshot_changes` | Preserve protection and authorised correction/reversal pathways. |
| Payment / bank / journal validation | `validate_payment_allocation`, `validate_payment_reversal`, `validate_allocation_reversal`, `validate_bank_reconciliation_match`, `validate_journal_entry`, `validate_journal_line`, `validate_journal_reversal_target`, `validate_payment_deposit_account`, `validate_payment_purpose` | Enforce same-school party, source, account, journal, period and actor relationships. Keep locks, balancing and reversal ceilings. |
| Fee adjustments / expense accounts | `validate_fee_charge_adjustment`, `validate_school_expense_accounts` | Derive school from source charge/expense; bind actor to authenticated school membership; keep account-type and active-posting checks. |
| Accounting year / period / chart | `validate_accounting_year`, `validate_accounting_period`, `validate_chart_account_structure` | Scope current-year/current-period, date overlap, account hierarchy and audit attribution by school. |
| Tuition recognition | `create_tuition_recognition_snapshots`, `validate_tuition_income_recognition_ledger` | Keep exactly-once snapshot/ledger semantics and same-school source-to-journal linkage. |
| Calendar | `audit_school_calendar_change`, `set_calendar_updated_at`, `validate_calendar_day_confirmation`, `validate_school_calendar_day`, `validate_school_calendar_event` | Validate calendar day, term, submitter, reviewer and event creator within the same school; scope audit rows. |
| Timetable | `validate_school_timetable_period`, `validate_class_timetable_entry`, `validate_timetable_entry_period_day`, `validate_combined_class_timetable_membership`, `validate_combined_session_against_class_timetable`, `validate_combined_session_before_publish` | Preserve conflict detection but restrict every comparison to the same school. |
| Lesson plans | `validate_lesson_plan_scope`, `enforce_lesson_plan_workflow` | Validate author/reviewer membership, class, subject, timetable, combined session and term within one school. |
| QR lifecycle | `auto_revoke_student_qr_credentials` | Keep automatic credential revocation on pupil withdrawal/status change; school-scope the pupil, credential and event. |
| Private attendance immutability | `abla_private.prevent_attendance_event_mutation` (2 sites) | Keep append-only event history; do not expose private event table or permit update/delete. |
| Live Desk messages | `audit_live_desk_message_change` (2 sites) | Give each message an explicit platform-wide or school scope; add that scope to audit events. |

## 3. Selected trigger-body findings

### 3.1 Academic register audit

`audit_academic_register_change` records INSERT/UPDATE/DELETE, actor `auth.uid()`, table, record UUID and old/new JSON. It does not currently attach a school identifier or school membership snapshot. The same issue applies to the invoice, calendar, Live Desk and financial audit trigger families.

**Migration requirement:** audit rows must record the trusted school scope at the time of the event, actor identity plus the relevant membership, and retain immutable historical scope even if that membership later changes.

### 3.2 Invoice controls

- `prevent_abla_invoice_changes` rejects edits/deletes and directs corrections through an authorised process.
- `validate_abla_invoice_item` verifies invoice and charge exist, belong to the same pupil, and have matching academic year and term.
- Invoice/item audit triggers record the new row with `auth.uid()`.

**Gap:** no school identifier is compared because the live invoice, charge and pupil schema has no school ownership key. Add same-school composite references/validation while preserving the immutable invoice correction path.

### 3.3 Calendar controls

- `validate_calendar_day_confirmation` checks that the submitter equals `auth.uid()` and has a permitted global staff role.
- `validate_school_calendar_event` checks creator identity, allowed global roles, event category restrictions and approval lifecycle.
- Calendar audit triggers record old/new row content and actor.

**Gap:** the role checks are global and no school membership is verified. A calendar event or confirmation must be bound to the school, term/day and active staff membership that owns it. Approval must be a school-specific capability.

### 3.4 Lesson-plan controls

`validate_lesson_plan_scope` checks academic year against term, lesson date within term, subject assignment to class, timetable entry class/term/day, and combined session term/day. `enforce_lesson_plan_workflow` restricts submission to the author and approval/return to global proprietor/administrator roles.

**Gap:** class, subject, term, timetable entry, combined session, author and reviewer are not checked for a common school. Preserve the current workflow state machine and add school-membership authorisation and same-school reference checks.

### 3.5 Timetable controls

Selected functions validate:
- period start/end order and no overlapping active periods for intersecting weekdays within an academic year;
- timetable entry subject/class/year, active period/year, lesson time within period, and active teacher assignment;
- combined class membership conflicts for the same term/day/time;
- no class or teacher timetable clash before publishing a combined session.

**Gap:** these queries compare global classes, terms, timetable entries, periods, assignments and staff. After migration, conflict checks must filter and validate school ownership consistently. Overlap in School A must not block a valid timetable in School B.

### 3.6 Finance controls

Earlier finance routine and trigger reviews inspected payment allocation/reversal, bank reconciliation, journal validation, financial immutability, tuition recognition and accounting event capture. Preserve:
- row locks around allocations and bank matching;
- reversal ceilings;
- same-account bank reconciliation checks;
- balanced journal validation and immutable posted history;
- source-event idempotency and worker locking;
- immutable tuition-recognition snapshots and ledger uniqueness.

**Gap:** existing routines use global role checks and single-ID links; school scope must be carried through each source, actor, account, period, queue row and journal. Do not weaken protections to make the schema fit.

### 3.7 QR and attendance controls

`auto_revoke_student_qr_credentials` revokes active QR credentials when a student's enrolment status changes from Active to another status and writes a revocation event. Private attendance record events have BEFORE UPDATE and BEFORE DELETE triggers that reject mutation.

**Migration requirement:** retain revocation and append-only controls; ensure only the owning school's authorised operator can initiate or administer the lifecycle. Keep QR secrets and private attendance tables out of public API access.

## 4. SECURITY DEFINER and search-path notes

Many validation and audit triggers are SECURITY DEFINER and set an empty search path. This is a positive hardening measure against object-shadowing, but it does not itself establish tenant authorisation. A trigger that calls global `has_staff_role()` or compares global IDs can still cross school boundaries.

Do not blanket-change SECURITY DEFINER to INVOKER or revoke execution as a shortcut. Review each trigger in its owning transaction context, qualify object names, preserve empty search path, and test its effective permissions and RLS interaction in a disposable database.

## 5. Trigger migration checklist

For every trigger function:
1. Identify its source table, timing, event, enabled state and all callers/side effects.
2. Identify the authoritative school source (root row or validated parent chain).
3. Reject conflicting parent schools; never select an arbitrary parent.
4. Verify actor's active membership and capability where the operation is actor-driven.
5. Enforce same-school relationships through composite FKs where possible and trigger checks where needed.
6. Stamp audit and queue records with the trusted school at event time.
7. Preserve locking, idempotency, append-only history, immutable records and correction/reversal paths.
8. Ensure conflict detection and uniqueness are school-scoped.
9. Add positive and negative School A/School B trigger tests.
10. Verify rollback and ensure no trigger is disabled during cutover.

## 6. Remaining evidence before executable migration

The live trigger list and trigger-to-function map are complete for the two inspected schemas. This pass reads selected trigger function bodies and cross-references prior reviews; it is **not yet a signed-off line-by-line semantic review of every body among the 44 distinct functions**. Remaining semantic regression tests and the six-trigger historical discrepancy must be reconciled before the migration is considered ready.

The next audit should finish all remaining function bodies, enumerate function grants and callers, and cross-check trigger dependencies against the exact authoritative migration source files. No production migration should begin before that evidence is complete.

**Current release status: BASELINE_CONFIRMED_SINGLE_SCHOOL_NOT_TENANT_READY.**


## 7. Follow-up live function privilege and enablement reconciliation

A second read-only catalogue query reconciled the function-level security counts:
- 101/101 non-internal triggers enabled; 0 disabled.
- 44 distinct trigger functions, not 45: 43 public and 1 private.
- 29 SECURITY DEFINER; 15 SECURITY INVOKER.
- All 44 have a function-level search_path setting. Forty-three pin the path to the empty string; `public.set_updated_at()` pins it to `pg_catalog`.
- 13 trigger functions have PUBLIC execute privilege in the ACL snapshot. None of the SECURITY DEFINER trigger functions is executable by `anon` or `authenticated`. These are trigger-returning functions; they are not ordinary RPC endpoints.
- The private append-only attendance-event mutation guard is SECURITY INVOKER and rejects UPDATE/DELETE.
- The QR auto-revocation function is SECURITY DEFINER with empty search_path and only owner/service-role function ACL.

**Interpretation:** empty search_path is consistently configured, and no privileged trigger function is currently exposed to anon/authenticated execution. This does not solve tenant isolation: the trigger bodies still contain no school/tenant key checks. The 13 PUBLIC grants on trigger-only functions are recorded as catalogue evidence, not treated as a public RPC vulnerability. Avoid blanket ACL changes without a trigger-specific execution-path test.

## 8. Historical 95-versus-101 count

The current catalogue is authoritative for this review date: 99 public + 2 private = 101. The earlier 95-trigger figure is not supported by a retained exact trigger-name list or timestamped catalogue export in the reviewed project documents. Therefore the six-trigger difference cannot yet be attributed to specific additions/removals. It remains **unresolved**, not evidence of six newly created triggers. The next reconciliation input must be a dated prior catalogue export, backup schema snapshot, or exact migration history containing trigger DDL. The current 101-name inventory should be retained as the new comparison baseline.


## 9. Trigger-body static scan

A catalogue-wide source scan was run across all 44 trigger functions:
- 15 bodies explicitly reference `auth.uid()`.
- 8 bodies call the global `has_staff_role()` helper.
- 8 bodies contain explicit `FOR UPDATE` row-locking.
- 0 bodies contain dynamic SQL `EXECUTE`.
- 0 bodies reference `school_id` or `tenant_id`.
- 29 functions are SECURITY DEFINER and 15 are SECURITY INVOKER (confirmed independently by the ACL query).

This is a static source scan, not proof that every called helper or data relationship is safe. In particular, trigger bodies that delegate to global role helpers remain tenant-sensitive even if they do not themselves contain a school column. The eight locking paths must retain their lock order and transactional semantics during any refactor.

**Review boundary:** the catalogue, function metadata, grants, and source-pattern scan cover all 44 trigger functions. The detailed semantic body review is strongest for the invoice, QR, attendance immutability, calendar, lesson-plan, timetable, accounting event, tuition recognition, financial audit, payment/reversal and journal-control families. Less complex timestamp and immutable-record guards were inspected directly. The long financial validators still require line-by-line regression tests in a disposable database before executable migration approval.

## 10. Repository migration-source cross-check (21 SQL files on `main`)

The 21 migration files currently present in `supabase/migrations` were fetched and scanned for explicit trigger DDL. Within that repository subset:
- `20261217000100_student_qr_withdrawal_revocation.sql` defines `students_auto_revoke_qr_on_withdrawal`; the live catalogue confirms that trigger is attached to `public.students` and enabled.
- `20261227000500_opening_balance_register_foundation.sql` defines two additional audit triggers, `opening_balance_batches_audit` and `opening_balance_lines_audit`. The live catalogue query did not find either trigger, and the corresponding opening-balance tables were also absent from the live 70-table catalogue.
- The opening-balance migration therefore appears to be repository-defined but not deployed to the inspected live project. Its two trigger definitions must not be counted as members of the live 101-trigger inventory.
- The QR withdrawal migration source and live attachment agree for the trigger named above.

This is a cross-check of the 21 SQL files currently retained on `main`, not a complete historical DDL reconstruction. Earlier migration sources missing from the repository may define most of the live trigger inventory. The 95-versus-101 historical discrepancy remains unresolved until an authoritative prior catalogue/schema snapshot or missing migration sources are recovered. No migration was applied and no production object was changed.

## 11. Additional direct body inspection — integrity guards and helper triggers

A further read-only `pg_get_functiondef` pass inspected the remaining simpler guards and selected cross-domain validators:

- `prevent_abla_invoice_changes`, `prevent_financial_record_changes`, `prevent_fee_charge_deletion`, `prevent_journal_entry_deletion`, `prevent_accounting_source_exclusion_changes` and `prevent_tuition_recognition_snapshot_changes` reject the protected mutation rather than attempting an in-place repair. Preserve these immutable-record controls and their documented correction/reversal routes.
- `abla_private.prevent_attendance_event_mutation` rejects both UPDATE and DELETE, preserving append-only attendance event history.
- `set_updated_at` and `set_calendar_updated_at` only stamp `NEW.updated_at` and return the row. They are not authorisation controls; school membership and ownership must be enforced elsewhere.
- `validate_chart_account_structure` trims required account labels, checks parent existence and account type, requires an active non-posting parent, prevents circular hierarchy, and prevents a parent with children from becoming a posting account. Its parent/child lookups are global today; after tenant ownership is added, both sides must be constrained to the same school.
- `validate_timetable_entry_period_day` requires an active period configured for the selected weekday. It currently resolves the period by ID without a school comparison; the timetable entry and period must be proven to belong to the same school.
- `validate_payment_allocation` checks payment availability after allocation reversals and the adjusted charge ceiling. Its payment, allocation and fee-charge calculations currently operate on globally keyed records; same-school source validation must be added without weakening reversal arithmetic or existing transaction controls.
- `validate_payment_purpose` limits the payment purpose to the supported unallocated / advance-fees values. Retain this domain check; it does not establish school ownership.
- `enforce_lesson_plan_workflow` allows an active author to submit draft/returned work and allows proprietor/administrator roles to approve or return submitted work. The author check is identity-aware, but the review role check is global; both author and reviewer must hold an active membership in the lesson plan's school.

These functions reinforce the migration rule: preserve the current integrity and lifecycle behaviour, then add school ownership and school-specific authorisation as separate, testable conditions. This review did not modify or invoke any trigger function.
