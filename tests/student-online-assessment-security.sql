-- Run after all three assessment migrations on an isolated restored database.
-- Read-only catalog checks; this script creates or changes no records.
do $$
declare
  t text;
  f text;
begin
  foreach t in array array[
    'assessment_student_access_codes',
    'student_assessment_attempts',
    'student_assessment_answers',
    'assessment_portal_rate_limits',
    'assessment_marking_events',
    'assessment_result_release_events'
  ] loop
    if to_regclass('public.'||t) is null then raise exception 'Missing assessment table: %',t; end if;
    if not exists(select 1 from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relname=t and c.relrowsecurity) then
      raise exception 'RLS is not enabled on %',t;
    end if;
  end loop;

  if has_table_privilege('anon','public.assessment_student_access_codes','select')
     or has_table_privilege('authenticated','public.assessment_student_access_codes','select')
     or has_table_privilege('anon','public.assessment_portal_rate_limits','select')
     or has_table_privilege('authenticated','public.assessment_portal_rate_limits','select') then
    raise exception 'Access-code and rate-limit data must not be exposed to API roles';
  end if;

  if has_table_privilege('anon','public.student_assessment_attempts','select')
     or has_table_privilege('anon','public.student_assessment_answers','select')
     or has_table_privilege('anon','public.assessment_marking_events','select')
     or has_table_privilege('anon','public.assessment_result_release_events','select') then
    raise exception 'Anonymous assessment data access is not permitted';
  end if;

  if has_table_privilege('authenticated','public.student_assessment_attempts','insert')
     or has_table_privilege('authenticated','public.student_assessment_attempts','update')
     or has_table_privilege('authenticated','public.student_assessment_answers','insert')
     or has_table_privilege('authenticated','public.student_assessment_answers','update') then
    raise exception 'Pupil attempts and answers must be changed only through the Edge Function';
  end if;

  foreach f in array array[
    'claim_student_assessment_attempt(text,text,uuid[])',
    'record_student_assessment_mark(uuid,uuid,numeric,text,uuid)',
    'release_student_assessment_result(uuid,uuid)',
    'create_paper_assessment_attempt(uuid,uuid,jsonb,uuid)'
  ] loop
    if not has_function_privilege('service_role','public.'||f,'execute') then
      raise exception 'Service role cannot execute required Edge RPC: %',f;
    end if;
    if has_function_privilege('anon','public.'||f,'execute')
       or has_function_privilege('authenticated','public.'||f,'execute') then
      raise exception 'Edge RPC must not be directly executable by API roles: %',f;
    end if;
  end loop;

  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname='claim_student_assessment_attempt'
      and p.prosecdef and p.proconfig @> array['search_path=""']
  ) then raise exception 'Atomic attempt claim must be SECURITY DEFINER with an empty search_path'; end if;

  if not exists (
    select 1 from pg_policies where schemaname='public' and tablename='student_assessment_attempts'
      and policyname='student_assessment_attempts_staff_read'
  ) or not exists (
    select 1 from pg_policies where schemaname='public' and tablename='student_assessment_answers'
      and policyname='student_assessment_answers_staff_read'
  ) then raise exception 'Staff read policies for marking are missing'; end if;
end $$;

select 'PASS: pupil assessment, marking and result-release security catalog checks' as result;
