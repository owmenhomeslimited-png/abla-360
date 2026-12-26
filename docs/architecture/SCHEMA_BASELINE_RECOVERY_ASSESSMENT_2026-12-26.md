# ABLA 360 — Schema Baseline Recovery Assessment

**Assessment date:** 2026-12-26  
**Project:** `ffpxqqwtxfffmvmacweo`  
**Decision:** the structural catalogue supports a reviewed baseline exercise, but is not an executable restore or production migration source.

## Evidence available

The read-only catalogue captured on 25 December contains:

| Component | Captured |
|---|---:|
| Schemas | 2 (`public`, `abla_private`) |
| Base tables and views | 95 (70 tables, 25 views) |
| Relation columns | 1072 |
| PostgreSQL constraints | 481, including 170 foreign keys |
| RLS policies | 118 |
| Function definitions | 131 |
| Non-internal triggers | 101 |
| Indexes | 217 |
| Table/view grants | 1,846 |
| Routine EXECUTE grants | 379 |
| Storage buckets | 1 |
| Storage object policies | 4 |

It includes full function definitions, view definitions, constraint definitions, policy expressions, index and trigger definitions, grants and storage policy metadata.

## Important completeness limits

This is a point-in-time catalogue snapshot, not a physical backup. It contains no pupil, guardian, payment or attendance rows. The capture query does not explicitly inventory all information required for a dependable PostgreSQL rebuild, including:

- user-defined enum, domain and composite type definitions;
- extension inventory and versions;
- sequence ownership, options and current values;
- identity/generated-column metadata beyond ordinary column defaults;
- schema/table/function ownership and default privileges;
- materialized views and refresh state;
- event triggers, publications/replication settings and project-level configuration;
- Auth users, Storage object contents, Edge Function source or secrets;
- original migration source files and their dependency/order.

Some dependencies may be recoverable from the live project, but must be captured explicitly and reviewed rather than inferred.

## Safe recovery route

1. Preserve the 25 December catalogue as immutable evidence.
2. Obtain a fresh supported schema-only export from the live project, including extensions, custom types, sequences, ownership, privileges, policies, functions, triggers and dependency metadata.
3. Obtain a supported database backup/schema dump; protect any required data separately and keep secrets outside Git.
4. Reconcile all 31 live migration-history entries against recovered source SQL. Preserve exact source versions and order wherever possible; label unknown history unresolved rather than fabricating migrations.
5. If historical SQL cannot be recovered, create a separately named baseline for a new clean database from a reviewed schema dump. Do not rewrite production migration history.
6. Restore into a disposable local PostgreSQL/Supabase environment and run application smoke tests, policy/grant checks, function checks, foreign-key checks and schema-diff comparison.
7. Have a second reviewer inspect the baseline and dependency order. Only after a clean rebuild should a separate controlled production migration proposal be considered.

## Release gates

- [ ] Missing original migration SQL recovered, or a separately versioned baseline strategy approved.
- [ ] Full schema-only dump and dependency inventory obtained.
- [ ] Clean restore succeeds in a disposable local environment.
- [ ] Schema diff is explained; no unexplained object drift remains.
- [ ] RLS, grants, SECURITY DEFINER ACLs and trigger behaviour pass regression tests.
- [ ] Finance test/demo charge safeguards are checked server-side before invoice workflow changes.
- [ ] Backup/restore procedure and rollback owner are documented.
- [ ] Production migration has a reviewed change plan and execution window.

## No-cost boundary

No Supabase branch, paid compute, production DDL, migration repair, production data export or schema mutation is part of this assessment. The next recovery sources are a trusted developer local clone, an existing external backup/archive, or a supported provider export. Do not assume catalogue JSON can replace a backup.

## Automated integrity check

`scripts/verify-catalogue-export.mjs` verifies that the committed shards parse, carry the expected project/capture metadata, have the expected object counts, and contain internally consistent relation references and definitions. GitHub Actions runs it on pull requests.

A passing check means the snapshot is internally complete against its declared inventory. It does not prove restorability or equivalence with the live database.
