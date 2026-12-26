# Catalogue Inventory Query — Recovery Dependencies Supplement

**Added:** 2026-12-26  
**Query:** `docs/architecture/export-multi-school-catalogue-inventory.sql`

The read-only catalogue query now also returns the dependency and privilege metadata needed to assess a future clean schema baseline:

- installed extensions and versions;
- custom enum/domain/range types;
- sequence definitions, owners and table-column ownership dependencies;
- relation owners and view options;
- identity/generated columns;
- materialized view definitions;
- event-trigger inventory (including platform-managed triggers);
- publication settings and publication table membership;
- schema USAGE/CREATE privileges for the main Supabase roles;
- PostgreSQL default privileges by object owner, schema and object type.

The new sections were checked against live catalogues using read-only SQL on 26 December 2026. The current observed project had five extensions, no custom enum/domain/range types, two public sequences, no identity/generated columns, no materialized views, one Realtime publication and six platform event triggers.

**Important:** the query does not capture sequence current values, table rows, Auth users, Storage object bytes, secrets or Edge Function source. It remains an inventory query, not a backup or executable migration. The 25 December JSON snapshot remains unchanged and must not be described as containing these newly added fields. Run the revised query and archive a fresh result before attempting a baseline rebuild.
