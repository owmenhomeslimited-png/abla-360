# Supabase Security, Performance and Health Advisor Review

**Review date:** 2026-12-25  
**Project:** ABLA 360 / Supabase PostgreSQL 17.12  
**Status:** Read-only advisor review; no Auth, database, index, policy or deployment settings were changed.

## Current project status

The Supabase project is reported as `ACTIVE_HEALTHY`. The health advisor returned no issues in the inspected snapshot. This is a project health result, not a statement that the application is secure or multi-tenant ready.

## Security findings

### SEC-ADV-01 — Leaked password protection disabled
Supabase Auth reports leaked-password protection disabled. Enable the Have I Been Pwned password check as part of a planned Auth hardening release. Test sign-in, password reset, password update and staff onboarding before enabling it for existing users. This setting is not changed by this review.

### SEC-ADV-02 — 75 public SECURITY DEFINER functions are callable by authenticated
The security advisor reports 75 public SECURITY DEFINER functions callable by signed-in users. This is a warning requiring individual endpoint review, not proof that all 75 functions are vulnerable. Some are intentional application RPCs with role checks. Preserve intentional workflows, but each routine must have a documented caller, least-privilege ACL, identity check, same-school record validation and negative cross-tenant test. Do not blanket revoke all 75 or switch all functions to SECURITY INVOKER.

### SEC-ADV-03 — 20 RLS-enabled tables have no policies
The advisor reports 20 tables with RLS enabled and no policies:
- 9 private attendance/QR tables;
- 11 public guardian/parent communications tables.

These currently fail closed for direct table access and are intentionally accessed through restricted privileged functions. Do not add blanket policies to remove the warning. Review and tenant-scope every privileged access path before multi-school use.

## Performance findings

### PERF-01 — 21 multiple-permissive-policy warnings
The advisor reports 21 table/action combinations with multiple permissive policies for `authenticated`. They include:
- academic assessment configurations, class and subject assignments, academic classes and subject results;
- class subjects, timetables, timetable entries and combined-class sessions;
- curriculum frameworks and subjects;
- lesson plans;
- Live Desk system and management messages;
- school calendar events.

Many pairs appear to represent deliberate leadership-manage plus staff/teacher-read or teacher-write rules. PostgreSQL combines permissive policies with OR semantics. Do not consolidate them mechanically: first prove that the resulting access set is identical, especially teacher assignment and lesson-plan ownership rules. During tenant migration, design a small number of clear school-scoped policies per table and compare their truth tables against the current intended access model.

**Correction to earlier preliminary note:** the latest complete advisor report lists 21 multiple-permissive-policy warnings, not only the school-calendar-events case. The wider list is recorded here and supersedes the earlier preliminary count.

### PERF-02 — 95 foreign keys reported without covering indexes
The advisor reports 95 unindexed foreign keys. This can increase parent delete/update checks and join costs as the school dataset grows. Do not add 95 indexes blindly. Review each FK's cardinality, query workload, existing composite indexes and expected tenant query pattern. Tenant migration will introduce additional composite same-school foreign keys; design covering indexes with those constraints so a second redundant index is not created.

### PERF-03 — 30 indexes reported unused
The advisor reports 30 indexes with no recorded use in the advisor's statistics window. Unused does not mean unnecessary: some indexes support rare reporting, FK checks, integrity operations or low-frequency year-end workflows. Do not drop them solely from this warning. Compare index definitions, constraints, query plans, workload duration and `pg_stat_user_indexes` reset time before any removal.

## Health findings

The health advisor returned no issues in the captured snapshot. Continue monitoring database availability, Edge Function errors, backup/restore readiness and resource usage during the eventual multi-school pilot.

## Remediation order

1. Complete tenant security architecture and synthetic two-school tests first.
2. Review all 75 authenticated SECURITY DEFINER endpoints by actual caller and required capability.
3. Preserve the 20 fail-closed no-policy tables and add only purpose-built server-side or RLS access.
4. Resolve the 21 permissive-policy warnings while preserving intended teacher/leadership access.
5. Design indexes alongside tenant composite FKs and high-volume school filters.
6. Investigate the 30 unused-index warnings with query plans and stats-reset context; remove only proven redundant indexes.
7. Enable leaked-password protection in a controlled Auth hardening release.
8. Re-run all advisors after each relevant migration and retain a before/after report.

## Release gate

The project is operationally healthy in this snapshot, but its security and performance advisor findings require controlled remediation. They do not justify blanket revokes, broad RLS policies or indiscriminate index changes. No live setting or schema change was made.
