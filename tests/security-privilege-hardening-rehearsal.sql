\set ON_ERROR_STOP on
BEGIN;

REVOKE ALL PRIVILEGES ON TABLE
  public.school_funds,
  public.school_fund_allocation_rules,
  public.school_fund_daily_allocations,
  public.school_fund_daily_batches,
  public.school_fund_daily_sources,
  public.school_class_fee_distribution_settings,
  public.school_class_fee_teacher_eligibility,
  public.school_class_fee_teacher_shares,
  public.school_class_fee_weekly_batches
FROM anon;

REVOKE EXECUTE ON FUNCTION public.add_school_class_fee_teacher_eligibility(uuid,date,date) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.close_school_class_fee_teacher_eligibility(uuid,date) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.update_school_class_fee_distribution_settings(numeric,numeric) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.add_school_class_fee_teacher_eligibility(uuid,date,date) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.close_school_class_fee_teacher_eligibility(uuid,date) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.update_school_class_fee_distribution_settings(numeric,numeric) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.set_school_fund_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $function$
BEGIN
  NEW.updated_at := pg_catalog.now();
  NEW.updated_by := auth.uid();
  RETURN NEW;
END;
$function$;

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'school_funds','school_fund_allocation_rules','school_fund_daily_allocations',
    'school_fund_daily_batches','school_fund_daily_sources',
    'school_class_fee_distribution_settings','school_class_fee_teacher_eligibility',
    'school_class_fee_teacher_shares','school_class_fee_weekly_batches'
  ] LOOP
    IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid = format('public.%I',t)::regclass) THEN
      RAISE EXCEPTION 'RLS unexpectedly disabled on %', t;
    END IF;
    IF has_table_privilege('anon', format('public.%I',t), 'SELECT')
       OR has_table_privilege('anon', format('public.%I',t), 'INSERT')
       OR has_table_privilege('anon', format('public.%I',t), 'UPDATE')
       OR has_table_privilege('anon', format('public.%I',t), 'DELETE') THEN
      RAISE EXCEPTION 'anon retains table privileges on %', t;
    END IF;
    IF NOT has_table_privilege('authenticated', format('public.%I',t), 'SELECT')
       OR NOT has_table_privilege('authenticated', format('public.%I',t), 'INSERT')
       OR NOT has_table_privilege('authenticated', format('public.%I',t), 'UPDATE')
       OR NOT has_table_privilege('authenticated', format('public.%I',t), 'DELETE') THEN
      RAISE EXCEPTION 'authenticated privileges changed unexpectedly on %', t;
    END IF;
    IF NOT has_table_privilege('service_role', format('public.%I',t), 'SELECT')
       OR NOT has_table_privilege('service_role', format('public.%I',t), 'INSERT')
       OR NOT has_table_privilege('service_role', format('public.%I',t), 'UPDATE')
       OR NOT has_table_privilege('service_role', format('public.%I',t), 'DELETE') THEN
      RAISE EXCEPTION 'service_role privileges changed unexpectedly on %', t;
    END IF;
  END LOOP;
END $$;

DO $$
BEGIN
  IF has_function_privilege('anon','public.add_school_class_fee_teacher_eligibility(uuid,date,date)','EXECUTE')
     OR has_function_privilege('anon','public.close_school_class_fee_teacher_eligibility(uuid,date)','EXECUTE')
     OR has_function_privilege('anon','public.update_school_class_fee_distribution_settings(numeric,numeric)','EXECUTE') THEN
    RAISE EXCEPTION 'anon retains execute on a protected fee function';
  END IF;
  IF NOT has_function_privilege('authenticated','public.add_school_class_fee_teacher_eligibility(uuid,date,date)','EXECUTE')
     OR NOT has_function_privilege('authenticated','public.close_school_class_fee_teacher_eligibility(uuid,date)','EXECUTE')
     OR NOT has_function_privilege('authenticated','public.update_school_class_fee_distribution_settings(numeric,numeric)','EXECUTE') THEN
    RAISE EXCEPTION 'authenticated fee function access was not preserved';
  END IF;
  IF NOT has_function_privilege('service_role','public.add_school_class_fee_teacher_eligibility(uuid,date,date)','EXECUTE')
     OR NOT has_function_privilege('service_role','public.close_school_class_fee_teacher_eligibility(uuid,date)','EXECUTE')
     OR NOT has_function_privilege('service_role','public.update_school_class_fee_distribution_settings(numeric,numeric)','EXECUTE') THEN
    RAISE EXCEPTION 'service_role fee function access was not preserved';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname='set_school_fund_updated_at'
      AND p.proconfig @> ARRAY['search_path=pg_catalog']
  ) THEN
    RAISE EXCEPTION 'trigger function search_path is not pinned to pg_catalog';
  END IF;
END $$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
UPDATE public.school_funds SET updated_at = updated_at WHERE id=1;
RESET ROLE;

DO $$
BEGIN
  IF (SELECT updated_by FROM public.school_funds WHERE id=1)
     <> '11111111-1111-4111-8111-111111111111'::uuid THEN
    RAISE EXCEPTION 'trigger did not preserve auth.uid() attribution';
  END IF;
END $$;

ROLLBACK;
