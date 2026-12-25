# Function ACL and Execution-Context Review

**Review date:** 2026-12-25  
**Source:** Live `pg_proc` privilege checks reconciled with the full function-definition export.  
**Status:** Read-only review. No function ACL or execution mode was changed.

## Verified execution baseline

| Measure | Count |
|---|---:|
| Total functions in `public` and `abla_private` | 131 |
| SECURITY DEFINER functions | 109 |
| Public SECURITY DEFINER functions executable by authenticated | 75 |
| Private SECURITY DEFINER functions executable by authenticated | 2 |
| Private SECURITY DEFINER functions with effective anon EXECUTE | 1 |
| Trigger-returning functions | 44 |
| SECURITY DEFINER trigger functions | 29 |
| Functions referencing `auth.uid()` | 89 |
| Functions using global `has_staff_role()` | 59 |
| Function bodies containing `school_id` or `tenant_id` | 0 |
| SECURITY DEFINER functions without explicit search_path config | 0 |

The Supabase security advisor's count of 75 refers to public SECURITY DEFINER functions callable by authenticated users. The 2 private-schema functions are separate:
- `abla_private.staff_report_card_attendance_summary_v1(uuid, uuid)` — authenticated execution, anon denied; it remains a tenant-scope review item.
- `abla_private.auto_revoke_student_qr_credentials()` — trigger-returning SECURITY DEFINER function with inherited default PUBLIC EXECUTE. PostgreSQL privilege checks report effective anon/authenticated execute, but `anon` has no USAGE on `abla_private`, and a trigger-returning function cannot be invoked as an ordinary RPC. It is still a least-privilege ACL hardening item.

All 109 SECURITY DEFINER functions have an explicit `search_path` configuration in the captured catalogue. Preserve that hardening and the existing schema qualification.

## Machine-readable register

[`function-execution-acl-register-2026-12-25.json`](function-execution-acl-register-2026-12-25.json) records effective privilege checks per function:
- schema, name, signature, return type and language;
- SECURITY DEFINER and trigger-returning state;
- raw ACL and effective anon/authenticated/PUBLIC execute checks;
- schema USAGE for anon/authenticated;
- fixed search path, `auth.uid()`, global role helper and tenant-key indicators.

The register is a static execution inventory, not a substitute for function-by-function semantic review.

## Key findings

### ACL-01 — 75 public SECURITY DEFINER functions remain authenticated RPC surface
These functions include intentional workflows for finance, parent portal, attendance, QR, timetable, lesson plans and reporting. Do not blanket revoke them. For each routine, record intended caller, business capability, school membership requirement, all referenced IDs and negative cross-tenant test.

### ACL-02 — Private report-card attendance RPC is authenticated
`abla_private.staff_report_card_attendance_summary_v1` is executable by authenticated users and has no school key in its definition. It checks the current global leadership model. Before multi-school use, validate the pupil, academic term, calendar days, attendance rows and caller membership all belong to the same school. Keep the schema private and do not expose it as a general-purpose public RPC.

### ACL-03 — Private QR revocation trigger inherits default PUBLIC EXECUTE
`abla_private.auto_revoke_student_qr_credentials()` has a null explicit ACL. The private schema denies anon USAGE but grants authenticated USAGE. The function is trigger-only, but the existing public trigger ACL migration does not cover this private function. Add an explicit narrow ACL in a controlled migration and test withdrawal revocation.

### ACL-04 — Global staff helper remains the main role boundary
`public.has_staff_role(required_roles text[])` derives role from the current global `staff_profiles` row and `auth.uid()`. It has a fixed empty search path and denies anon, which are positive controls. It cannot distinguish roles across multiple schools. Replace its authorisation contract only after the membership model and compatibility plan are ready.

### ACL-05 — No function currently contains tenant ownership key checks
None of the 131 function definitions contains `school_id` or `tenant_id`. This is expected for the current single-school schema but means the tenant boundary must be introduced across RPCs, trigger functions, reporting functions and workers before a second school is onboarded.

## Required final disposition per function

Every register entry must receive one of these dispositions before migration:
- **School RPC:** retain authenticated access; validate active membership, role/capability and every record ID against the same school.
- **Platform RPC:** restrict to platform membership/capability; audit every action.
- **Internal worker:** remove browser-role execution; run under a narrowly scoped server/worker identity with school-specific queue claims.
- **Trigger-only:** retain trigger attachment, use narrow ACL, validate source/target school consistency and regression-test.
- **SECURITY INVOKER reporting:** retain invoker semantics and make underlying RLS school-aware.
- **Retire/replace:** only after application and trigger dependency analysis proves it is unused.

Do not convert all functions to SECURITY INVOKER or revoke all authenticated execution as a shortcut.

## Release gate

The effective ACL inventory is now complete and versioned. The remaining release gate is the final per-function semantic disposition and two-school negative testing. No production function or permission was changed.
