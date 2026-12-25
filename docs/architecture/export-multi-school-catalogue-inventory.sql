-- ABLA 360 multi-school catalogue inventory (read-only)
-- Run against the linked Supabase project immediately before any tenant migration.
-- This script returns one JSON document. Export/save the result as the migration baseline.
-- It reads PostgreSQL catalogue metadata only; it does not alter application data or schema.

select jsonb_build_object(
  'captured_at', now(),
  'project_ref', 'ffpxqqwtxfffmvmacweo',
  'schemas', jsonb_build_array('public','abla_private'),
  'tables', (
    select coalesce(jsonb_agg(jsonb_build_object(
      'schema', c.table_schema, 'name', c.table_name,
      'columns', c.columns
    ) order by c.table_schema,c.table_name),'[]'::jsonb)
    from (
      select table_schema,table_name,
        jsonb_agg(jsonb_build_object(
          'name',column_name,'ordinal',ordinal_position,'type',data_type,
          'udt',udt_name,'nullable',is_nullable='YES','default',column_default
        ) order by ordinal_position) columns
      from information_schema.columns
      where table_schema in ('public','abla_private')
      group by table_schema,table_name
    ) c
  ),
  'constraints', (
    select coalesce(jsonb_agg(jsonb_build_object(
      'schema',tc.table_schema,'table',tc.table_name,'name',tc.constraint_name,
      'type',case pc.contype when 'c' then 'CHECK' when 'f' then 'FOREIGN KEY' when 'p' then 'PRIMARY KEY' when 'u' then 'UNIQUE' when 'x' then 'EXCLUSION' else pc.contype::text end,'definition',pg_get_constraintdef(pc.oid)
    ) order by tc.table_schema,tc.table_name,tc.constraint_name),'[]'::jsonb)
    from pg_constraint pc
    join pg_class cl on cl.oid=pc.conrelid
    join pg_namespace ns on ns.oid=cl.relnamespace
    where ns.nspname in ('public','abla_private')
  ),
  'rls', (
    select coalesce(jsonb_agg(jsonb_build_object(
      'schema',schemaname,'table',tablename,'policy',policyname,
      'command',cmd,'roles',roles,'using',qual,'with_check',with_check
    ) order by schemaname,tablename,policyname),'[]'::jsonb)
    from pg_policies where schemaname in ('public','abla_private')
  ),
  'views', (
    select coalesce(jsonb_agg(jsonb_build_object(
      'schema',ns.nspname,'name',cl.relname,
      'security_invoker',coalesce((select option_value='true'
        from pg_options_to_table(cl.reloptions)
        where option_name='security_invoker'),false),
      'definition',pg_get_viewdef(cl.oid,true)
    ) order by ns.nspname,cl.relname),'[]'::jsonb)
    from pg_class cl join pg_namespace ns on ns.oid=cl.relnamespace
    where ns.nspname in ('public','abla_private') and cl.relkind='v'
  ),
  'functions', (
    select coalesce(jsonb_agg(jsonb_build_object(
      'schema',ns.nspname,'name',p.proname,
      'identity_arguments',pg_get_function_identity_arguments(p.oid),
      'returns',pg_get_function_result(p.oid),
      'language',lan.lanname,'security_definer',p.prosecdef,
      'configuration',p.proconfig,
      'definition',pg_get_functiondef(p.oid),
      'acl',coalesce(p.proacl::text,'default')
    ) order by ns.nspname,p.proname),'[]'::jsonb)
    from pg_proc p join pg_namespace ns on ns.oid=p.pronamespace
    join pg_language lan on lan.oid=p.prolang
    where ns.nspname in ('public','abla_private') and p.prokind='f'
  ),
  'triggers', (
    select coalesce(jsonb_agg(jsonb_build_object(
      'schema',ns.nspname,'table',cl.relname,'name',t.tgname,
      'enabled',t.tgenabled,'definition',pg_get_triggerdef(t.oid)
    ) order by ns.nspname,cl.relname,t.tgname),'[]'::jsonb)
    from pg_trigger t join pg_class cl on cl.oid=t.tgrelid
    join pg_namespace ns on ns.oid=cl.relnamespace
    where ns.nspname in ('public','abla_private') and not t.tgisinternal
  ),
  'indexes', (
    select coalesce(jsonb_agg(jsonb_build_object(
      'schema',ns.nspname,'table',cl.relname,'name',idx.relname,
      'definition',pg_get_indexdef(idx.oid)
    ) order by ns.nspname,cl.relname,idx.relname),'[]'::jsonb)
    from pg_index i join pg_class cl on cl.oid=i.indrelid
    join pg_namespace ns on ns.oid=cl.relnamespace
    join pg_class idx on idx.oid=i.indexrelid
    where ns.nspname in ('public','abla_private')
  ),
  'table_grants', (
    select coalesce(jsonb_agg(jsonb_build_object(
      'schema',ns.nspname,'table',cl.relname,'grantee',case when acl.grantee=0 then 'PUBLIC' else grantee.rolname end,
      'privilege',acl.privilege_type,'grantable',acl.is_grantable
    ) order by ns.nspname,cl.relname,grantee.rolname,acl.privilege_type),'[]'::jsonb)
    from pg_class cl join pg_namespace ns on ns.oid=cl.relnamespace
    cross join lateral aclexplode(coalesce(cl.relacl,acldefault('r',cl.relowner))) acl
    left join pg_roles grantee on grantee.oid=acl.grantee
    where ns.nspname in ('public','abla_private') and cl.relkind in ('r','p','v','m')
  ),
  'routine_execute_grants', (
    select coalesce(jsonb_agg(jsonb_build_object(
      'schema',ns.nspname,'routine',p.proname,
      'identity_arguments',pg_get_function_identity_arguments(p.oid),
      'grantee',case when acl.grantee=0 then 'PUBLIC' else grantee.rolname end,'privilege',acl.privilege_type,
      'grantable',acl.is_grantable
    ) order by ns.nspname,p.proname,grantee.rolname),'[]'::jsonb)
    from pg_proc p join pg_namespace ns on ns.oid=p.pronamespace
    cross join lateral aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) acl
    left join pg_roles grantee on grantee.oid=acl.grantee
    where ns.nspname in ('public','abla_private') and p.prokind='f'
  ),
  'storage', (
    select jsonb_build_object(
      'buckets',coalesce((select jsonb_agg(jsonb_build_object(
        'id',id,'name',name,'public',public,'file_size_limit',file_size_limit,
        'allowed_mime_types',allowed_mime_types
      ) order by id) from storage.buckets),'[]'::jsonb),
      'object_policies',coalesce((select jsonb_agg(jsonb_build_object(
        'policy',policyname,'command',cmd,'roles',roles,'using',qual,'with_check',with_check
      ) order by policyname) from pg_policies where schemaname='storage' and tablename='objects'),'[]'::jsonb)
    )
  )
) as abla_catalogue_inventory;

-- Companion operational inventory captured on 2026-12-24:
-- 70 base tables (61 public, 9 abla_private); 170 foreign keys (147 public, 23 private);
-- 118 public RLS policies; 25 public views (all security_invoker=true);
-- 101 non-internal triggers; 217 indexes;
-- 109 SECURITY DEFINER functions total in the two schemas; the previously verified callable subset is 75 public functions executable by authenticated, plus 2 private-schema SECURITY DEFINER functions.
-- Three deployed Edge Functions: lesson-plan-ai v1, staff-management v5, attendance-qr v8.
-- All three currently require JWT verification; each still needs explicit school-membership enforcement.
