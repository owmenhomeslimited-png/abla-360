# ABLA 360 — PostgreSQL Default Privileges Review

**Capture date:** 2026-12-26  
**Project:** `ffpxqqwtxfffmvmacweo`  
**Method:** read-only catalogue queries against the live project. No SQL changes were made.

## Findings

### Current schema access

| Schema | Role | USAGE | CREATE |
|---|---|---:|---:|
| `public` | `anon` | Yes | No |
| `public` | `authenticated` | Yes | No |
| `abla_private` | `anon` | No | No |
| `abla_private` | `authenticated` | Yes | No |

The live inventory counted 86 public relations (61 tables and 25 views). The read-only grant check found zero public relations with a direct `anon` privilege and 75 with a direct `authenticated` privilege. This count is about SQL grants, not the effective rows each role can read; RLS and view security still apply.

### Default privileges for future objects

The live `pg_default_acl` catalogue contains schema-scoped defaults in `public` for objects created by both `postgres` and `supabase_admin`:

| Object type | Default ACL recipients in `public` | Privileges represented |
|---|---|---|
| Tables | `anon`, `authenticated`, `service_role` (plus owner) | broad table privileges |
| Sequences | `anon`, `authenticated`, `service_role` (plus owner) | SELECT, UPDATE, USAGE |
| Functions | `anon`, `authenticated`, `service_role` (plus owner) | EXECUTE |

The catalogue uses PostgreSQL ACL strings such as `arwdDxtm`, `rwU` and `X`. The exact default ACL rows and object owners must be preserved in the recovery inventory, not inferred from current per-object grants.

The current project therefore has an important distinction:
- Current public relations show no direct `anon` grants in the inspected relation inventory.
- Default privileges can grant broad access to newly created public objects unless the creating role's default ACL is explicitly narrowed or the new object's grants are explicitly revoked.

This is a **future-object hardening concern**, not evidence that an existing pupil or finance table is currently exposed to anonymous users. A newly created table would still need its RLS state and policies reviewed independently.

### Other baseline dependencies captured

- Extensions: `pg_stat_statements` 1.11, `pgcrypto` 1.3, `plpgsql` 1.0, `supabase_vault` 0.3.2 and `uuid-ossp` 1.1.
- Custom enum/domain/range types in `public` and `abla_private`: none found.
- Sequences: `abla_invoice_number_seq` and `journal_number_seq`; neither reported an ownership dependency on a table column.
- Identity/generated columns: none found.
- Materialized views: none found.
- Realtime publication: `supabase_realtime`, with table membership configured separately.
- Six event triggers were visible in the platform `extensions` schema. They are platform-managed dependencies and should not be recreated manually in an application baseline.
- Schema owners: `abla_private` is owned by `postgres`; `public` is owned by `pg_database_owner`.

The 11 SQL files currently tracked in `supabase/migrations` contain no explicit `ALTER DEFAULT PRIVILEGES` statements. This repository search does not establish what the missing historical migrations or provider-level setup may have done.

## Required action before future schema additions

1. Keep the live database unchanged while migration history remains unreconciled.
2. Before adding any new public table, view, sequence or function, specify its intended grants explicitly in the reviewed migration.
3. Review whether default privileges for `postgres` and `supabase_admin` should be narrowed. Do not blindly change provider-managed defaults or revoke platform role access.
4. Verify the result on a disposable local database and compare actual object grants, schema usage, RLS and function EXECUTE privileges.
5. Add a regression check that newly created application objects do not inherit unintended `anon` or broad `authenticated` privileges.
6. Treat `abla_private` schema USAGE for `authenticated` as a separate function/table ACL review item; schema USAGE alone does not grant table SELECT or function EXECUTE.

## Decision

**No production changes made.** No default ACL, schema privilege, table grant, function ACL, policy or migration history was modified. The next safe implementation step is to include default ACL and schema privilege checks in the clean-baseline test harness after migration recovery, not to mutate the live project now.
