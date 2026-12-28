# ABLA 360 — Live 70-Table Ownership and Backfill Register

**Review date:** 28 December 2026  
**Source:** Read-only live PostgreSQL `information_schema.columns` catalogue for `public` and `abla_private`.  
**Scope:** All 70 base tables in those schemas. This is a structural ownership inventory, not a row-level data audit.

## 1. Verified baseline

- Total base tables: **70** (61 in `public`, 9 in `abla_private`).
- Tables with a `school_id` column: **0**.
- Tables with a `tenant_id` column: **0**.
- Tables with an explicit organisation/school control-plane ownership model: none identified in the current catalogue.
- All 70 tables were previously confirmed RLS-enabled. RLS alone does not establish school ownership.
- The nine private-schema tables are still operationally school-owned or school-scoped, even though they are intentionally not directly exposed through the Data API.

No row-level pupil, guardian, financial, message, photo or QR credential content was queried for this inventory.

## 2. Complete table register

The proposed owner labels below are target ownership classifications, not claims that a school owner is currently stored in the table. “ABLA-owned” means the existing operational records must be assigned to ABLA only after the backfill evidence checks in section 4. “Platform reference candidate” means the record may be shared only after governance and provenance are confirmed; it must not be made globally readable by default.

### A. Identity, pupils and family relationships

| Schema.table | Target ownership | Backfill / design requirement |
|---|---|---|
| `public.staff_profiles` | School membership/employment (identity remains global) | Split global Auth identity from school-specific membership and role. Preserve user/profile UUID relationships and dependent FKs. |
| `public.students` | School-owned | Assign school from verified existing ABLA enrolment; admission numbers become school-scoped unique keys. |
| `public.guardians` | School guardian profile or governed shared person identity | Do not merge duplicate names/phones by guess. Preserve each explicit pupil relationship and account mapping. |
| `public.guardian_accounts` | School-scoped guardian account link | Reconcile unique guardian/user assumptions before allowing one user to represent multiple schools. |
| `public.student_guardians` | School-owned relationship | Enforce student and guardian same-school composite relationship. |
| `public.audit_logs` | Platform or school audit event, with explicit scope | Add event scope/organisation/school context and actor membership snapshot; do not infer historical school from actor role alone. |

### B. Academic structure, teaching and curriculum

| Schema.table | Target ownership | Backfill / design requirement |
|---|---|---|
| `public.academic_classes` | School-owned | Class codes/names are not globally unique; preserve existing class IDs. |
| `public.academic_terms` | School-owned | Current-term state must be independent per school. |
| `public.academic_assessment_configs` | School-owned override or versioned default + school override | Existing weighting belongs to ABLA; never apply changes globally. |
| `public.class_subjects` | School-owned | Same-school class and subject references. |
| `public.academic_class_teacher_assignments` | School-scoped staff assignment | Same-school class and staff membership; preserve effective dates. |
| `public.academic_subject_teacher_assignments` | School-scoped staff assignment | Same-school class-subject and staff membership. |
| `public.academic_subject_results` | School-owned pupil result | Same-school pupil, class-subject and term; preserve approval/publish history. |
| `public.academic_report_card_details` | School-owned pupil report | Same-school pupil, class and term; protect report cohort calculations. |
| `public.lesson_plans` | School-owned teaching record | Same-school author, class, subject, term and timetable references. |
| `public.lesson_plan_reviews` | School-owned review | Reviewer membership and reviewed lesson plan must share school. |
| `public.class_timetables` | School-owned | School-specific class/term and version lifecycle. |
| `public.class_timetable_entries` | School-owned | Same-school timetable, period, subject and teacher assignments. |
| `public.school_timetable_periods` | School-owned | Period definitions and days-of-week are school-specific. |
| `public.combined_class_timetable_sessions` | School-owned | Same-school term, period, staff and combined classes. |
| `public.combined_class_timetable_classes` | School-owned relationship | Session and class must share school. |
| `public.school_calendar_days` | School-owned | Calendar date and term must share school; uniqueness is school/date. |
| `public.school_calendar_day_confirmations` | School-owned | Calendar day, submitter and reviewer membership must share school. |
| `public.curriculum_frameworks` | Platform reference candidate or school-owned framework | Confirm provenance/licensing and versioning; do not assume every framework is platform-global. |
| `public.curriculum_subjects` | Platform reference candidate or school-owned curriculum | Framework and subject provenance must be explicit; ABLA-authored material stays ABLA-owned. |

### C. Fees, payments and family finance

| Schema.table | Target ownership | Backfill / design requirement |
|---|---|---|
| `public.fee_charge_batches` | School-owned | Batch reference uniqueness becomes school-scoped. |
| `public.fee_charges` | School-owned pupil charge | Same-school pupil and batch; preserve amounts and due dates. |
| `public.fee_charge_adjustments` | School-owned charge adjustment | Derive school from charge; preserve authorisation and immutable history. |
| `public.invoices` | School-owned | Same-school pupil; invoice number uniqueness per school. |
| `public.invoice_items` | School-owned invoice/charge link | Invoice and fee charge must share school. |
| `public.payments` | School-owned receipt/payment | Guardian and deposit account must share school; receipt number unique per school. |
| `public.payment_allocations` | School-owned allocation | Payment, fee charge, pupil and guardian relationship must share school. |
| `public.payment_reversals` | School-owned reversal | Derive school from payment; preserve reversal limits. |
| `public.payment_allocation_reversals` | School-owned allocation reversal | Derive school from original allocation and enforce same-school chain. |

### D. Accounting, cash, bank and financial controls

| Schema.table | Target ownership | Backfill / design requirement |
|---|---|---|
| `public.chart_of_accounts` | School-owned chart or governed template copied into school | Do not share live posting accounts across schools; preserve account codes and hierarchy per school. |
| `public.school_expenses` | School-owned expense | Same-school expense and paid-from accounts; actor from authenticated membership, not client payload. |
| `public.accounting_years` | School-owned | Year code/current/lock lifecycle unique and independent per school. |
| `public.accounting_periods` | School-owned | Same-school accounting year and academic term; current period per school. |
| `public.journal_entries` | School-owned immutable accounting record | Same-school year/period, source record, reversal target and journal lines. |
| `public.journal_lines` | School-owned journal detail | Same-school journal and chart account. |
| `public.accounting_event_queue` | School-scoped background work | Derive school from trusted source record; preserve queue locking/idempotency/retry semantics. |
| `public.accounting_source_exclusions` | School-scoped control record | Bind exclusion to school-owned source row and authorised school approver. |
| `public.financial_system_settings` | School-owned settings | Replace singleton/global assumptions with one settings record per school. |
| `public.bank_statement_imports` | School-owned bank import | Same-school bank account and importing membership. |
| `public.bank_statement_transactions` | School-owned statement line | Same-school statement import; preserve line uniqueness. |
| `public.bank_reconciliation_matches` | School-owned reconciliation link | Statement transaction, journal line, account and matcher must share school. |
| `public.tuition_income_recognition_snapshots` | School-owned recognition snapshot | Same-school fee charge, term, calendar day, teaching confirmation, adjustment. |
| `public.tuition_income_recognition_ledger` | School-owned recognition ledger | Same-school snapshot/source, charge, term, calendar day and journal. |

### E. Communications, parent portal and operational messages

| Schema.table | Target ownership | Backfill / design requirement |
|---|---|---|
| `public.school_announcements` | School-owned announcement | Audience and publication are school-scoped; platform notices use a separate explicit scope. |
| `public.announcement_recipients` | School-owned recipient link | Announcement and guardian must share school. |
| `public.parent_announcement_reads` | School-owned read receipt | Read receipt must match the announcement and guardian's school membership. |
| `public.announcement_notification_deliveries` | School-owned delivery | Same-school announcement, guardian, consent and channel. |
| `public.announcement_notification_attempts` | School-owned delivery attempt | Derive school through delivery; preserve retry/provider evidence. |
| `public.guardian_notification_preferences` | School-specific preference or channel consent | Avoid one school's opt-in authorising another school's messages. |
| `public.guardian_notification_consent_events` | School-specific consent evidence | Preserve evidence and actor; consent is scoped to school/channel/purpose. |
| `public.parent_message_threads` | School-owned guardian thread | Same-school guardian and staff participant. |
| `public.parent_messages` | School-owned message | Derive school through thread and validate sender membership. |
| `public.parent_message_reads` | School-owned read receipt | Derive school through message/thread and authenticated reader. |
| `public.live_desk_management_messages` | School-owned management message unless explicitly platform-wide | Audience, author, start/expiry and enabled state must have explicit scope. |
| `public.live_desk_system_messages` | Explicit platform or school scope | Distinguish product-wide system notices from school-specific notices. |
| `public.school_calendar_events` | School-owned event | Parent visibility and approval remain within school. |

### F. Sales and inventory — catalogue result

No base table with a sales or inventory name appears in the live `public` or `abla_private` base-table catalogue returned for this review. A source migration exists on `main` at `supabase/migrations/20261227000300_school_sales_inventory_foundation.sql`; it defines `school_products`, `school_sales`, `school_sale_items` and `school_stock_movements`, plus two invoker views and two SECURITY DEFINER RPCs. However, a read-only live check found neither a matching `202612270003` entry in `supabase_migrations.schema_migrations` nor any of those four base tables in the live schemas. Treat this as **repository-defined but not live-deployed** functionality, not an active production persistence layer. The migration itself uses global `has_staff_role()` checks and has no school ownership key; it must be tenant-designed before it is deployed to a multi-school environment. The UI/persistence caller path still needs verification. Do not count these four tables in the current 70-table live catalogue.

### G. Private attendance and QR records

| Schema.table | Target ownership | Backfill / design requirement |
|---|---|---|
| `abla_private.attendance_records` | School-owned attendance | Same-school pupil, calendar day, station and staff actors; retain private schema. |
| `abla_private.attendance_record_events` | School-owned immutable audit event | Derive school from attendance record; preserve append-only history. |
| `abla_private.attendance_settings` | School-owned settings | Replace singleton row with one settings record per school. |
| `abla_private.attendance_stations` | School-owned station | Same-school assigned staff membership; retain private schema. |
| `abla_private.attendance_station_operators` | School-owned operator grant | Same-school station and staff membership; retain revocation history. |
| `abla_private.student_qr_credentials` | School-owned credential | Same-school pupil; preserve token hashes, ciphertext, nonce, key version and revocation state. |
| `abla_private.student_qr_credential_events` | School-owned credential audit | Derive school from credential/pupil; preserve event history. |
| `abla_private.class_master` | Legacy school-owned class catalogue | Determine whether still used; map to canonical academic class without deleting IDs prematurely. |
| `abla_private.class_teacher_assignments` | Legacy school-scoped staff assignment | Determine active callers; map staff user/class to school membership; do not infer by class label alone. |

**Correction to earlier summary:** The current live 70-table column inventory does not contain the previously assumed sales/inventory table names in the 61 public tables. Sales/inventory tables must be located and counted only if they exist in another schema, are views, or are represented under different names. The four rows in section F are domain placeholders, not verified current base tables, and are excluded from the 70-table count.

## 3. Special design findings from the catalogue

- There are two class models: `public.academic_classes` and legacy `abla_private.class_master`. They require a usage/caller and data-mapping decision before consolidation.
- There are two class-teacher assignment models: `public.academic_class_teacher_assignments` and legacy `abla_private.class_teacher_assignments`. Keep their history until all callers and routines are migrated.
- `abla_private.attendance_settings` uses a boolean singleton key; it cannot represent independent school settings without a schema redesign.
- `public.financial_system_settings` includes a singleton key and must be checked for global assumptions.
- `public.academic_terms.is_current` and `public.accounting_periods.is_current` need school-specific uniqueness and mutation logic.
- `public.staff_profiles.user_id` is currently unique. This conflicts with multiple school-specific employment/membership records unless global identity is separated from school membership.
- `public.guardian_accounts` has existing uniqueness assumptions on guardian/user links. These must be redesigned deliberately to support shared family identities without cross-school access.
- `public.audit_logs` lacks an explicit school field; historical audit events require careful attribution and must not be assigned from current role alone.
- QR credential hashes and encrypted token material are sensitive operational secrets; migration must preserve cryptographic bytes and key-version semantics without exposing plaintext.

## 4. Safe ABLA backfill rules

The current deployment is ABLA-only, but a production backfill must still be evidence-driven.

1. Create the organisation and school control-plane records first. The school row must represent the legal/operational ABLA school identity and its lifecycle.
2. Build an explicit, reviewed mapping from each existing root record to the ABLA school. Root records include pupils, staff memberships, guardians, classes, terms, accounts, calendar and other independently owned objects.
3. Propagate ownership to dependent rows through verified parent relationships (e.g. invoice from pupil; invoice item from invoice/charge; payment allocation from payment and charge; attendance event from attendance record).
4. Where a dependent row points to parents that resolve to different schools, stop and report the conflict. Do not choose one parent or silently rewrite the relationship.
5. Where a row has no reliable parent or actor provenance (e.g. global audit event, platform notice, orphaned source exclusion), quarantine it for explicit classification rather than guessing.
6. Do not infer ownership from role names, class labels, admission-number prefixes, phone numbers, guardian names, user metadata, JWT claims, local storage or browser-selected school.
7. Preserve all existing UUIDs, financial references, audit history, QR credential cryptographic fields and immutable record semantics.
8. Add nullable ownership columns and backfill in small idempotent batches; validate counts, nulls, duplicates, cross-school references and totals before enforcing NOT NULL/composite constraints.
9. Make school-scoped business keys explicit: admission number, receipt number, invoice number, batch reference, account code, academic year/term code and calendar date.
10. Keep backups and a tested rollback path; no destructive contract phase until all application and worker callers are cut over and the two-school test suite passes.

## 5. Required next evidence

Before writing an executable migration:
- rerun the exact 70-table inventory and retain exact names (especially sales/inventory discrepancy above);
- enumerate all FK, unique, exclusion, check and primary-key constraints;
- map each table to every view, RPC, trigger, Edge Function, Storage policy and browser caller;
- determine whether legacy private class tables are still active;
- verify root ownership evidence without reading unnecessary sensitive columns;
- identify and classify platform-wide reference/system data;
- reconcile missing historical migration source files.

## 6. Non-actions and release status

This is documentation only. No row data was queried, no production schema or policy was changed, no backfill was run, and no table was renamed or dropped.

**Current release status: BASELINE_CONFIRMED_SINGLE_SCHOOL_NOT_TENANT_READY.**
