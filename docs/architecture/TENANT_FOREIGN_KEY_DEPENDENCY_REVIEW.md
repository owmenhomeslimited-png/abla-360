# Tenant Review: Foreign-Key Dependency Graph and Migration Order

**Review date:** 2026-12-25  
**Source:** Live PostgreSQL foreign-key catalogue export and proposed 70-table ownership map.  
**Status:** Dependency analysis only. No constraints, indexes, tables or data were changed.

## Verified foreign-key baseline

The live database contains 170 foreign keys:
- 147 originate from public tables;
- 23 originate from private attendance/QR tables;
- 57 point to `auth.users` as global actor/identity references;
- 93 connect tables in the same refined proposed ownership domain;
- 20 cross-domain relationships remain for explicit same-school or intentionally global decisions.

The ownership map has since been refined: `staff_profiles`, `guardians`, `guardian_accounts` and `audit_logs` are now classified as school-owned records, with global Auth identity and platform audit kept separate. `curriculum_frameworks` and `curriculum_subjects` remain hybrid because the live data includes both the Ghana NaCCA reference framework and an ABLA-specific ECD framework.

The complete register records source/target schemas, tables and columns, delete/update actions, constraint definitions and refined proposed ownership classes:

[`foreign-key-tenant-dependency-register-2026-12-25.json`](foreign-key-tenant-dependency-register-2026-12-25.json)

The ownership classifications are first-pass labels, not approved migration specifications. In particular, `staff_profiles`, `guardians` and some curriculum references require an explicit global-identity versus school-profile decision.

## High-priority dependency groups

### 1. Global Auth identity versus school-specific staff profile
The current `staff_profiles.user_id` is unique and references `auth.users(id)`. Multiple attendance and QR tables reference `staff_profiles(user_id)`; academic assignments and lesson-plan records reference `staff_profiles(id)`. The function review also finds many global role checks against the profile.

The target model may allow one Auth user to work at several schools, but the existing one-profile-per-user constraint and all dependent FKs must be redesigned together. Do not drop the unique constraint on `staff_profiles.user_id` until every dependent reference has been migrated to a school-specific profile or membership key and all application/Edge Function call sites have been updated.

Actor audit references to `auth.users(id)` can remain global identity references where that is intentional. They must still record the school and the acting membership/profile used for the operation.

### 2. Guardian identity versus school relationship
Guardian references appear in:
- `student_guardians`;
- payments;
- announcement recipients and readership;
- parent message threads;
- guardian notification preferences and consent events;
- notification deliveries.

The current `guardians` table is classified as needing review because it is a global-looking contact/profile record. Do not simply add `school_id` to `students` and leave guardian relationships global. Decide whether guardian contact/profile records become school-specific or are split into global person identity plus school-specific guardian profiles. Then make every pupil link, payment, thread, announcement, consent and delivery relationship same-school enforceable.

### 3. Private attendance and QR dependencies
Private attendance and QR records reference:
- public pupils;
- public calendar days;
- public staff profiles/user IDs;
- private attendance stations and station operators;
- private attendance records and event history.

These 23 private-source foreign keys must be migrated with the pupil, staff membership/profile, calendar and station model. Keep QR credentials private and encrypted. A station operator and pupil must resolve to the same school as the station and attendance event.

### 4. Academic and timetable dependencies
Academic assessment, report-card, subject-result, class-teacher, subject-teacher, class-subject, timetable, combined-class and lesson-plan records connect pupils, classes, terms, curriculum subjects, staff profiles and user identities.

Every school-owned reference must be school-consistent. Shared curriculum reference tables may remain platform-wide only if they are immutable/reference-only and are deliberately classified as such. A school-specific class/subject assignment must not be able to attach a record from another school merely because the referenced UUID exists.

### 5. Finance and accounting dependency chains
Finance foreign keys connect:
- fee charges, invoices and invoice items to pupils and academic terms;
- payments to guardians and deposit accounts;
- payment allocations to payments and fee charges;
- reversals and adjustments to original allocations/payments/charges;
- journals and journal lines to accounts, periods, years and source records;
- bank statement imports/transactions/reconciliation matches to accounts and journal lines;
- tuition recognition snapshots/ledger to charges, adjustments, calendar days, confirmations, terms and journals.

These chains require same-school composite keys or equivalent enforced validation. Keep existing accounting invariants and referential actions; do not weaken historical financial integrity to simplify tenantisation.

## Composite-key design requirement

For each school-owned table, establish a stable unique key that includes school ownership, such as `(school_id, id)`. For every school-owned child relationship, use a composite foreign key such as `(school_id, parent_id) REFERENCES parent_table(school_id, id)` where the relationship is intended to remain within one school.

The exact constraint list must be designed per table; do not blindly convert every FK:
- Global Auth identity references are not school-owned parents.
- Explicitly shared immutable curriculum reference data may remain global if the product design approves it.
- Platform registry and subscription records belong to the platform control plane.
- School-owned staff profiles, guardian profiles, pupils, terms, finance records, attendance stations, communications and reports require school-aware relationships.

Create the supporting composite unique indexes and child-side FK indexes as part of the migration plan. The Supabase performance advisor currently reports 95 unindexed foreign keys, so index design must be workload-aware and coordinated with the new composite keys.

## Recommended migration dependency order

1. **Resolve identity and ownership decisions.** Finalise the school registry, staff membership/profile model, guardian-school model and curriculum-reference ownership.
2. **Create platform registry.** Add organisation and school control-plane records; map ABLA as the first school. Keep platform records separate from school-owned operational data.
3. **Create staff membership/profile bridge.** Preserve current Auth IDs and staff profile IDs. Add ABLA memberships and a compatibility bridge. Do not drop global uniqueness or change role checks yet.
4. **Create guardian-school bridge.** Map current guardians, active guardian accounts and pupil links to ABLA; preserve every current guardian-pupil relationship and consent history.
5. **Backfill pupil and academic ownership.** Add school ownership to pupils, classes, terms, curriculum assignments, assessment, report cards, timetables, lesson plans and calendar.
6. **Backfill finance ownership.** Scope fee charges, invoices, payments, allocations, reversals, journals, chart of accounts, years, periods, expenses, bank imports/reconciliation, settings, numbering, source exclusions, queues and recognition records.
7. **Backfill private attendance/QR.** Scope attendance records/events, stations, operators, settings, legacy class assignments and QR credentials to the same ABLA school.
8. **Backfill communications and audit.** Scope announcements, recipients, parent threads/messages, reads, notification consent/deliveries/attempts and school audit events.
9. **Add composite constraints and indexes.** Add/validate same-school unique keys and foreign keys in dependency order; keep legacy FKs until the new constraints are validated and all code paths use them.
10. **Replace authorisation paths.** Update RLS, SECURITY DEFINER RPCs, triggers, views, storage, Edge Functions, application direct writes and worker claims.
11. **Run synthetic two-school tests.** Prove cross-school IDs fail at every direct table, RPC, view, storage, Edge Function and worker boundary.
12. **Reconcile ABLA.** Compare row counts, FK validity, pupil/guardian links, balances, invoices, payments, journals, QR credentials, attendance and audit history before any second tenant is enabled.

## Migration safety rules

- Use additive migrations first; do not drop old constraints or columns in the same step that introduces replacements.
- Backfill ABLA ownership deterministically; do not infer from names, phone numbers or client state.
- Add composite constraints as `NOT VALID` where appropriate, validate after data reconciliation, then remove obsolete constraints in a later release.
- Keep migration history forward-only; do not edit already-applied migration files.
- Design indexes with new composite FKs and tenant filters, avoiding duplicate/unused indexes.
- Use a synthetic second school and rollback/containment plan before changing production.
- Keep all existing ABLA IDs and financial/audit history intact.

## Release gate

The 170-FK dependency graph is now versioned, but the final school ownership of global-looking staff profiles, guardians and curriculum references must be approved in the architecture design before writing production DDL. No tenant migration should proceed until every cross-domain relationship has a documented same-school or intentionally global rationale.
