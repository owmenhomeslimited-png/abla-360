# ABLA 360 — SECURITY DEFINER function screening

Date: 2026-12-27
Project: `ffpxqqwtxfffmvmacweo`
Method: read-only PostgreSQL catalogue inspection through Supabase SQL.
Production impact: None. No grants, function definitions, or data were changed.

## Scope and count

The live catalogue query found **76** functions in `public` and `abla_private` that are both SECURITY DEFINER and executable by `authenticated`. Supabase Security Advisor had previously reported 75. The difference is recorded rather than assumed to be an error; the catalogue count is the current direct query result.

## Screening results

| Check | Result |
|---|---|
| Function owner | All 76 owned by `postgres`. |
| Function search_path | All 76 have an explicitly empty `search_path` setting. |
| EXECUTE granted to `anon` | 0. |
| Caller-scope markers | All 76 contain at least one of `auth.uid()`, `has_staff_role()`, or guardian-account scoping. |
| Dynamic SQL | No PL/pgSQL dynamic `EXECUTE` statement or `format()` call detected in the screened bodies. |

The helper `public.has_staff_role(required_roles)` itself checks `auth.uid()` against an active `staff_profiles` row and the requested role. Parent portal functions inspected in the catalogue use the signed-in user to resolve an active guardian account. Several staff portal functions delegate to `has_staff_role()` rather than repeating the caller lookup in their own source.

## Interpretation and remaining work

These results substantially narrow the risk suggested by the generic SECURITY DEFINER advisor warning. They do not prove that every query returns only the intended rows or that every business operation applies the correct role and ownership boundary. A source-pattern marker is not a substitute for semantic review and runtime tests.

Next review should prioritise functions that read or mutate:
- student and guardian records;
- financial ledgers, invoices, payments and reversals;
- parent messages and announcement readership;
- attendance and QR credential data;
- staff allocation and timetable publication.

For each, verify caller identity, active status, role, row ownership, argument validation, return scope, transaction boundaries and EXECUTE grants. Do not revoke authenticated execution in bulk: several functions are intended authenticated RPCs, and blanket revocation could break school workflows.

No function grants or definitions were modified as part of this screening.
