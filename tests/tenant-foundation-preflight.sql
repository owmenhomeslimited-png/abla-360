\\set ON_ERROR_STOP on
\\echo 'ABLA 360 TENANT FOUNDATION PREFLIGHT — BASELINE ONLY'
\\echo 'This is a structural baseline audit, not a two-school isolation test.'

DO $$
DECLARE
  table_count integer;
  rls_count integer;
  core_count integer;
  scoped_core_count integer;
  tenant_control_count integer;
  explicit_policy_count integer;
BEGIN
  SELECT count(*) INTO table_count
  FROM information_schema.tables
  WHERE table_schema IN ('public', 'abla_private') AND table_type = 'BASE TABLE';

  SELECT count(*) INTO rls_count
  FROM pg_class c
  JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname IN ('public', 'abla_private')
    AND c.relkind = 'r' AND c.relrowsecurity;

  IF table_count <> 70 THEN
    RAISE EXCEPTION 'Expected 70 baseline application tables; found %', table_count;
  END IF;
  IF rls_count <> 70 THEN
    RAISE EXCEPTION 'Expected RLS enabled on all 70 baseline tables; found %', rls_count;
  END IF;

  WITH core(schema_name, table_name) AS (
    VALUES
      ('public','students'),
      ('public','guardians'),
      ('public','student_guardians'),
      ('public','staff_profiles'),
      ('public','academic_classes'),
      ('public','academic_terms'),
      ('public','fee_charges'),
      ('public','invoices'),
      ('public','payments'),
      ('abla_private','attendance_records'),
      ('abla_private','attendance_stations')
  )
  SELECT count(*),
         count(*) FILTER (
           WHERE EXISTS (
             SELECT 1 FROM information_schema.columns c
             WHERE c.table_schema = core.schema_name
               AND c.table_name = core.table_name
               AND c.column_name = 'school_id'
           )
         )
    INTO core_count, scoped_core_count
  FROM core
  WHERE to_regclass(format('%I.%I', schema_name, table_name)) IS NOT NULL;

  IF core_count <> 11 THEN
    RAISE EXCEPTION 'Expected all 11 critical ownership tables; found %', core_count;
  END IF;
  IF scoped_core_count <> 0 THEN
    RAISE EXCEPTION 'Baseline unexpectedly contains school_id on % critical tables; review this preflight before continuing', scoped_core_count;
  END IF;

  SELECT count(*) INTO tenant_control_count
  FROM information_schema.tables
  WHERE table_schema IN ('public', 'abla_private')
    AND table_type = 'BASE TABLE'
    AND lower(table_name) IN (
      'organisations','organizations','schools','school_memberships',
      'organisation_memberships','organization_memberships','platform_memberships'
    );

  SELECT count(*) INTO explicit_policy_count
  FROM pg_policies
  WHERE schemaname IN ('public', 'abla_private')
    AND (
      coalesce(qual, '') ILIKE '%school_id%'
      OR coalesce(with_check, '') ILIKE '%school_id%'
      OR coalesce(qual, '') ILIKE '%tenant_id%'
      OR coalesce(with_check, '') ILIKE '%tenant_id%'
    );

  RAISE NOTICE 'baseline_tables=%', table_count;
  RAISE NOTICE 'rls_enabled_tables=%', rls_count;
  RAISE NOTICE 'critical_ownership_tables=%', core_count;
  RAISE NOTICE 'critical_tables_with_school_id=%', scoped_core_count;
  RAISE NOTICE 'tenant_control_plane_tables=%', tenant_control_count;
  RAISE NOTICE 'policies_with_explicit_school_or_tenant_predicate=%', explicit_policy_count;
  RAISE NOTICE 'RESULT=BASELINE_CONFIRMED_SINGLE_SCHOOL_NOT_TENANT_READY';
END $$;

SELECT 'baseline_tables=' || count(*)
FROM information_schema.tables
WHERE table_schema IN ('public', 'abla_private') AND table_type = 'BASE TABLE';

SELECT 'rls_enabled_tables=' || count(*)
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname IN ('public', 'abla_private') AND c.relkind = 'r' AND c.relrowsecurity;

SELECT 'critical_tables_missing_school_id=' || count(*)
FROM (VALUES
  ('public','students'),('public','guardians'),('public','student_guardians'),
  ('public','staff_profiles'),('public','academic_classes'),('public','academic_terms'),
  ('public','fee_charges'),('public','invoices'),('public','payments'),
  ('abla_private','attendance_records'),('abla_private','attendance_stations')
) AS core(schema_name, table_name)
WHERE NOT EXISTS (
  SELECT 1 FROM information_schema.columns c
  WHERE c.table_schema = core.schema_name
    AND c.table_name = core.table_name
    AND c.column_name = 'school_id'
);

SELECT 'tenant_control_plane_tables=' || count(*)
FROM information_schema.tables
WHERE table_schema IN ('public', 'abla_private')
  AND table_type = 'BASE TABLE'
  AND lower(table_name) IN (
    'organisations','organizations','schools','school_memberships',
    'organisation_memberships','organization_memberships','platform_memberships'
  );

SELECT 'policies_with_explicit_school_or_tenant_predicate=' || count(*)
FROM pg_policies
WHERE schemaname IN ('public', 'abla_private')
  AND (
    coalesce(qual, '') ILIKE '%school_id%'
    OR coalesce(with_check, '') ILIKE '%school_id%'
    OR coalesce(qual, '') ILIKE '%tenant_id%'
    OR coalesce(with_check, '') ILIKE '%tenant_id%'
  );
