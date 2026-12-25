# Function Review Appendix — Remaining RPC Names and Trigger Attachments

**Review date:** 2026-12-25  
**Source:** Complete 131-function catalogue export and 101-trigger export.  
**Status:** Supplemental function inventory and grouped tenant-risk disposition. No database function or trigger was changed.

## Why this appendix exists

The function register contains all 131 database functions, their signatures, return types, language, SECURITY DEFINER status, ACL snapshot and trigger attachment status. The first review documents did not explicitly name every routine. This appendix names the remaining staff attendance, parent portal, staff communications, academic, finance reporting and trigger helper routines so the tenant migration review has no hidden function names.

A function being listed here is not a formal independent security certification. The catalogue remains the source of truth for exact function bodies and ACLs. Any routine not yet individually dispositioned must remain a release gate.

## Additional user-callable routines requiring school context

### Parent portal RPCs
- `parent_portal_mark_announcement_read(p_announcement_id uuid)`
- `parent_portal_my_announcements()`
- `parent_portal_my_message_threads()`
- `parent_portal_my_messages(p_thread_id uuid)`
- `parent_portal_my_notification_preferences()`
- `parent_portal_send_message(p_thread_id uuid, p_message_body text)`
- `parent_portal_set_notification_consent(p_channel text, p_opt_in boolean)`

These functions derive the guardian from `auth.uid()`, and message operations check that a thread belongs to the guardian. These are useful identity checks, but they are not school checks. Announcement, thread, read marker, preference, consent, guardian-school relationship and pupil/finance relationship must be scoped to the active school. Parent account deactivation in one school must not disable or grant access to another school's relationships.

### Attendance, gate and class assignment RPCs
- `staff_attendance_check_in_manual(p_student_id uuid, p_calendar_day_id uuid, p_reason text)`
- `staff_attendance_check_in_manual_gate_v1(p_student_id uuid, p_calendar_day_id uuid, p_station_id uuid, p_reason text)`
- `staff_attendance_check_out_manual_gate_v1(p_attendance_record_id uuid, p_station_id uuid, p_reason text)`
- `staff_attendance_dashboard_summary_v1()`
- `staff_attendance_discrepancy_report_v1(p_start_date date, p_end_date date)`
- `staff_attendance_gate_departure_list_v1(p_station_id uuid, p_search text)`
- `staff_attendance_station_operator_assign_v1(p_station_id uuid, p_staff_user_id uuid)`
- `staff_attendance_station_operator_revoke_v1(p_assignment_id uuid, p_reason text)`
- `staff_attendance_station_operators_list_v1(p_station_id uuid)`
- `staff_class_assignment_create_v1(p_class_name text, p_staff_user_id uuid, p_effective_from date, p_effective_to date)`
- `staff_class_assignment_revoke_v1(p_assignment_id uuid, p_reason text)`
- `staff_class_assignments_list_v1(p_include_history boolean)`
- `staff_class_attendance_confirm_v1(p_student_id uuid, p_classroom_status text, p_classroom_notes text, p_reason text)`
- `staff_class_attendance_roster_v1()`
- `staff_get_attendance_settings()`
- `staff_register_attendance_station(p_station_name text, p_assigned_staff_user_id uuid)`
- `staff_update_attendance_settings(p_start_time time, p_late_after_minutes smallint, p_end_time time)`

These routines validate active staff profiles, role, pupil IDs, station IDs, operator assignments, calendar days or class assignments using the current global ABLA model. The manual attendance and gate routines must verify the pupil, attendance record, calendar day, station, operator and acting membership all belong to the same school. Dashboard, discrepancy and departure reports must aggregate only that school. Settings and station configuration are school-owned singleton/configuration records. Legacy `abla_private.class_teacher_assignments` must be mapped to ABLA without breaking its history or merging it with public academic assignments prematurely.

### Staff communications RPCs
- `staff_portal_announcement_history()`
- `staff_portal_announcement_readership(p_announcement_id uuid)`
- `staff_portal_message_inbox()`
- `staff_portal_my_messages(p_thread_id uuid)`
- `staff_portal_parent_directory()`
- `staff_portal_preview_announcement_notifications(p_announcement_id uuid, p_channels text[])`
- `staff_portal_publish_announcement(p_title text, p_body text, p_audience text, p_guardian_ids uuid[])`
- `staff_portal_queue_announcement_notifications(p_announcement_id uuid, p_channels text[])`
- `staff_portal_record_notification_consent(p_guardian_id uuid, p_channel text, p_opt_in boolean, p_evidence_note text)`
- `staff_portal_send_message(p_thread_id uuid, p_message_body text)`
- `staff_portal_start_parent_thread(p_guardian_id uuid, p_subject text, p_message_body text)`

Leadership checks currently use global `has_staff_role()`. Guardian existence checks and recipient lists are global. Each routine must verify active membership for the announcement/thread/guardian's school; notification preview and queue must revalidate same-school recipient eligibility and consent at dispatch. Do not allow a school administrator to query a global guardian directory.

### Academic visibility and workflow routines
- `can_view_class_timetable(p_timetable_id uuid)`
- `can_view_class_timetable_entry(p_entry_id uuid)`
- `can_view_combined_class_session(p_session_id uuid)`
- `create_combined_class_timetable_session(...)`
- `review_lesson_plan(p_lesson_plan_id uuid, p_decision text, p_feedback text)`
- `set_combined_class_timetable_session_status(p_session_id uuid, p_status text)`
- `set_current_academic_term(p_term_id uuid)`

These preserve useful assignment, leadership, workflow and conflict checks, but class, teacher, term, period, timetable, lesson plan and review authority must all be school-consistent. The current term and combined timetable state are per-school settings/data, not global.

### Finance reporting helper
- `get_balance_sheet_as_at(p_as_of_date date)`

This is SECURITY INVOKER, so its access depends on the underlying table/view grants and RLS. It reads the global finance view model and must return only the selected school's journals, chart accounts and periods after tenant migration. Keep `security_invoker=true` on the underlying views.

## Trigger function attachment map

The catalogue contains 101 non-internal triggers using 44 distinct trigger functions. The functions below must remain attached and be regression-tested when tenant columns, composite FKs, policies or school context are introduced.

### Attendance and QR
- `prevent_attendance_event_mutation` → `abla_private.attendance_record_events`
- `auto_revoke_student_qr_credentials` → `public.students`

Preserve attendance event immutability and automatic QR credential revocation when a pupil is withdrawn. QR revocation must target only credentials owned by the same school as the pupil.

### Academic, timetable and lesson plans
- `audit_academic_register_change` → academic classes, staff assignments, class subjects, timetable entries/timetables, curriculum frameworks/subjects and timetable periods
- `enforce_lesson_plan_workflow` → `public.lesson_plans`
- `validate_lesson_plan_scope` → `public.lesson_plans`
- `validate_class_timetable_entry` → `public.class_timetable_entries`
- `validate_timetable_entry_period_day` → `public.class_timetable_entries`
- `validate_combined_session_against_class_timetable` → `public.class_timetable_entries`
- `validate_combined_class_timetable_membership` → `public.combined_class_timetable_classes`
- `validate_combined_session_before_publish` → `public.combined_class_timetable_sessions`
- `validate_school_timetable_period` → `public.school_timetable_periods`

Preserve lesson-plan state transitions, teacher/class/subject scope, timetable overlap and combined-class validation. Every referenced class, teacher, subject, term, period and session must belong to the same school.

### Calendar and Live Desk
- `audit_school_calendar_change` → school calendar days, events and confirmations
- `validate_calendar_day_confirmation` → calendar day confirmations
- `validate_school_calendar_day` → calendar days
- `validate_school_calendar_event` → calendar events
- `set_calendar_updated_at` → calendar days/events
- `audit_live_desk_message_change` → system and management messages

Preserve calendar validity and audit history. Calendar and Live Desk records must carry school identity; platform notices must use a separate platform-to-school delivery model.

### Finance and accounting
- `audit_abla_invoice_records` → invoices and invoice items
- `prevent_abla_invoice_changes` → invoices and invoice items
- `validate_abla_invoice_item` → invoice items
- `capture_accounting_event` → fee charges/adjustments, payments/allocations/reversals and school expenses
- `record_financial_audit` → finance tables
- `prevent_accounting_source_exclusion_changes` → accounting source exclusions
- `prevent_fee_charge_deletion` → fee charges
- `prevent_financial_record_changes` → bank statement/reconciliation, fee adjustment, payment allocation/reversal and expense records
- `prevent_journal_entry_deletion` → journal entries
- `prevent_tuition_recognition_snapshot_changes` → tuition recognition snapshots
- `validate_accounting_period` → accounting periods
- `validate_accounting_year` → accounting years
- `validate_allocation_reversal` → payment allocation reversals
- `validate_bank_reconciliation_match` → bank reconciliation matches
- `validate_chart_account_structure` → chart of accounts
- `validate_fee_charge_adjustment` → fee charge adjustments
- `validate_journal_entry` → journal entries
- `validate_journal_line` → journal lines
- `validate_journal_reversal_target` → journal entries
- `validate_payment_allocation` → payment allocations
- `validate_payment_deposit_account` → payments
- `validate_payment_purpose` → payments
- `validate_payment_reversal` → payment reversals
- `validate_school_expense_accounts` → school expenses
- `create_tuition_recognition_snapshots` → school calendar day confirmations
- `validate_tuition_income_recognition_ledger` → tuition recognition ledger

Preserve immutability, balanced journals, amount ceilings, same-pupil guardian validation, payment/account type validation, audit provenance, event idempotency and tuition recognition logic. Add school consistency to every source/target chain; do not bypass these triggers to make tenant migration easier.

### Generic timestamp helper
- `set_updated_at` → academic, guardian, Live Desk, timetable and pupil records

This helper is not itself an authorisation boundary. Preserve timestamp behaviour and ensure tenant ownership cannot be changed through an update path.

## ACL and execution-context note

The register captures 109 SECURITY DEFINER functions. The current Supabase security advisor reports 75 public SECURITY DEFINER functions callable by authenticated. The private `abla_private.auto_revoke_student_qr_credentials()` trigger has inherited default PUBLIC EXECUTE; the private schema denies anon USAGE but grants authenticated USAGE. PostgreSQL trigger-returning functions are not ordinary RPC endpoints. Explicitly narrow the trigger ACL in a controlled migration and regression-test the trigger.

Several trigger functions have no direct client grants or are executable only by owner/service-role. Do not infer that a trigger is safe merely because it is not a PostgREST RPC: SECURITY DEFINER triggers can bypass ordinary RLS and must derive tenant identity from trusted source rows.

## Remaining disposition

The function register currently records:
- 131 total functions;
- 109 SECURITY DEFINER functions;
- 44 distinct trigger-bound functions;
- 70 function names already explicitly named in the four initial targeted review documents;
- 61 names not yet explicitly named there.

This appendix names the remaining function groups and maps trigger attachments. It does not certify every routine as safe. Before tenant migration, each register row must receive a final disposition: keep as RPC with membership validation, internal-only helper, trigger-only with reviewed ACL, SECURITY INVOKER reporting function, or remove/replace after application dependency analysis.


## Trigger review register reconciliation

A generated trigger register now records every one of the 101 trigger definitions, its target table, trigger function, function security mode, function configuration, ACL and selected static indicators:

- [`trigger-review-register-2026-12-25.json`](trigger-review-register-2026-12-25.json)
- [`function-review-register-2026-12-25.json`](function-review-register-2026-12-25.json)

The trigger register reconciles:
- 101 non-internal triggers;
- 44 distinct trigger functions;
- 29 SECURITY DEFINER trigger functions;
- all 44 trigger functions have an explicit `search_path` configuration;
- 15 trigger functions reference `auth.uid()`;
- 8 trigger functions call the current global `has_staff_role()`;
- 0 trigger function definitions contains a `school_id` or `tenant_id` reference.

The zero school-key result is expected in the current single-school schema, but it means every tenant-sensitive trigger must be reviewed and updated as part of the ownership migration. The 29 SECURITY DEFINER trigger functions have a fixed search path in the snapshot; preserve that hardening. The remaining trigger functions also have explicit search-path configuration. Do not blanket-change execution modes.

The register is a dependency inventory, not proof that each trigger is independently safe. The final per-trigger disposition must confirm whether the function is a business invariant, audit writer, immutability guard, timestamp helper or tenant boundary check, and must include a regression test for the source table.
