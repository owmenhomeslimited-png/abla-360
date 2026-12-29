-- Schema, privilege, RLS and rate-limit behaviour checks after isolated migration rehearsal.
BEGIN;
DO $$
DECLARE
  v_name text;
  v_oid oid;
BEGIN
  FOREACH v_name IN ARRAY ARRAY[
    'lesson_delivery_records','assessment_packs','assessment_questions',
    'assessment_question_lessons','assessment_student_access_codes',
    'student_assessment_attempts','student_assessment_answers',
    'assessment_portal_rate_limits','assessment_marking_events',
    'assessment_result_release_events'
  ] LOOP
    IF to_regclass('public.' || v_name) IS NULL THEN
      RAISE EXCEPTION 'Missing assessment table: %', v_name;
    END IF;
  END LOOP;

  FOREACH v_name IN ARRAY ARRAY[
    'lesson_delivery_records','assessment_packs','assessment_questions',
    'assessment_question_lessons','assessment_student_access_codes',
    'student_assessment_attempts','student_assessment_answers',
    'assessment_portal_rate_limits','assessment_marking_events',
    'assessment_result_release_events'
  ] LOOP
    IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid=to_regclass('public.' || v_name)) THEN
      RAISE EXCEPTION 'RLS is not enabled on public.%', v_name;
    END IF;
  END LOOP;

  IF has_table_privilege('anon','public.assessment_student_access_codes','SELECT')
     OR has_table_privilege('authenticated','public.assessment_student_access_codes','SELECT')
     OR has_table_privilege('anon','public.assessment_portal_rate_limits','SELECT')
     OR has_table_privilege('authenticated','public.assessment_portal_rate_limits','SELECT') THEN
    RAISE EXCEPTION 'Anonymous or authenticated role can read private assessment code/rate-limit tables';
  END IF;

  IF has_table_privilege('anon','public.student_assessment_attempts','SELECT')
     OR has_table_privilege('anon','public.student_assessment_answers','SELECT')
     OR NOT has_table_privilege('authenticated','public.student_assessment_attempts','SELECT')
     OR NOT has_table_privilege('authenticated','public.student_assessment_answers','SELECT') THEN
    RAISE EXCEPTION 'Assessment attempt/answer table grants do not match the staff-RLS model';
  END IF;

  IF has_table_privilege('authenticated','public.assessment_marking_events','SELECT')
     OR has_table_privilege('authenticated','public.assessment_result_release_events','SELECT') THEN
    RAISE EXCEPTION 'Authenticated users can directly read private assessment audit events';
  END IF;

  FOREACH v_name IN ARRAY ARRAY[
    'public.claim_student_assessment_attempt(text,text,uuid[])',
    'public.record_student_assessment_mark(uuid,uuid,numeric,text,uuid)',
    'public.release_student_assessment_result(uuid,uuid)'
  ] LOOP
    v_oid := to_regprocedure(v_name);
    IF v_oid IS NULL THEN
      RAISE EXCEPTION 'Missing protected assessment RPC: %', v_name;
    END IF;
    IF NOT (SELECT prosecdef FROM pg_proc WHERE oid=v_oid) THEN
      RAISE EXCEPTION 'Expected SECURITY DEFINER for tightly guarded service RPC: %', v_name;
    END IF;
    IF NOT (SELECT coalesce(proconfig @> ARRAY['search_path=""'],false) FROM pg_proc WHERE oid=v_oid) THEN
      RAISE EXCEPTION 'Protected assessment RPC lacks fixed empty search_path: %', v_name;
    END IF;
    IF has_function_privilege('anon',v_oid,'EXECUTE')
       OR has_function_privilege('authenticated',v_oid,'EXECUTE')
       OR NOT has_function_privilege('service_role',v_oid,'EXECUTE') THEN
      RAISE EXCEPTION 'Protected assessment RPC grants are incorrect: %', v_name;
    END IF;
  END LOOP;

  v_oid := to_regprocedure('public.consume_assessment_rate_limit(text,integer,timestamptz)');
  IF v_oid IS NULL
     OR NOT (SELECT prosecdef FROM pg_proc WHERE oid=v_oid)
     OR NOT (SELECT coalesce(proconfig @> ARRAY['search_path=""'],false) FROM pg_proc WHERE oid=v_oid)
     OR has_function_privilege('anon',v_oid,'EXECUTE')
     OR has_function_privilege('authenticated',v_oid,'EXECUTE')
     OR NOT has_function_privilege('service_role',v_oid,'EXECUTE') THEN
    RAISE EXCEPTION 'Atomic assessment rate-limit RPC security boundary is incorrect';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid=to_regprocedure('public.create_assessment_pack_from_chatgpt(jsonb)')
      AND pg_get_functiondef(p.oid) ILIKE '%t.is_current and t.is_active%'
  ) THEN
    RAISE EXCEPTION 'Assessment import must require the current active academic term';
  END IF;

  v_oid := to_regprocedure('public.create_assessment_pack_from_chatgpt(jsonb)');
  IF v_oid IS NULL
     OR (SELECT prosecdef FROM pg_proc WHERE oid=v_oid)
     OR has_function_privilege('anon',v_oid,'EXECUTE')
     OR NOT has_function_privilege('authenticated',v_oid,'EXECUTE') THEN
    RAISE EXCEPTION 'Assessment pack import RPC must be SECURITY INVOKER and authenticated-only';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema='public' AND table_name='student_assessment_attempts'
      AND column_name='delivery_mode' AND is_nullable='NO'
  ) OR NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema='public' AND table_name='student_assessment_attempts'
      AND column_name='access_code_id' AND is_nullable='YES'
  ) OR NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema='public' AND table_name='student_assessment_attempts'
      AND column_name='session_token_hash' AND is_nullable='YES'
  ) THEN
    RAISE EXCEPTION 'Paper/online attempt delivery fields or nullable online-only credentials are missing';
  END IF;

  v_oid := to_regprocedure('public.create_paper_assessment_attempt(uuid,uuid,jsonb,uuid)');
  IF v_oid IS NULL
     OR NOT (SELECT prosecdef FROM pg_proc WHERE oid=v_oid)
     OR NOT (SELECT coalesce(proconfig @> ARRAY['search_path=""'],false) FROM pg_proc WHERE oid=v_oid)
     OR has_function_privilege('anon',v_oid,'EXECUTE')
     OR has_function_privilege('authenticated',v_oid,'EXECUTE')
     OR NOT has_function_privilege('service_role',v_oid,'EXECUTE') THEN
    RAISE EXCEPTION 'Paper attempt RPC must be SECURITY DEFINER with service-role-only execute';
  END IF;

  v_oid := to_regprocedure('public.issue_assessment_access_codes(uuid,uuid,jsonb)');
  IF v_oid IS NULL
     OR NOT (SELECT prosecdef FROM pg_proc WHERE oid=v_oid)
     OR NOT (SELECT coalesce(proconfig @> ARRAY['search_path=""'],false) FROM pg_proc WHERE oid=v_oid)
     OR has_function_privilege('anon',v_oid,'EXECUTE')
     OR has_function_privilege('authenticated',v_oid,'EXECUTE')
     OR NOT has_function_privilege('service_role',v_oid,'EXECUTE') THEN
    RAISE EXCEPTION 'Atomic access-code issuance RPC must be SECURITY DEFINER with service-role-only execute';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgname='student_assessment_delivery_mode_guard'
      AND tgrelid='public.student_assessment_attempts'::regclass
      AND NOT tgisinternal
  ) THEN
    RAISE EXCEPTION 'Paper/online source exclusivity trigger is missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgname='lesson_delivery_assessment_coverage_guard' AND NOT tgisinternal
  ) THEN
    RAISE EXCEPTION 'Taught lesson evidence protection trigger is missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid='public.assessment_packs'::regclass
      AND conname='assessment_pack_window_valid'
  ) THEN
    RAISE EXCEPTION 'Assessment scheduling window constraint is missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policy
    WHERE polrelid='public.student_assessment_attempts'::regclass
      AND polname='student_assessment_attempts_staff_read'
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_policy
    WHERE polrelid='public.student_assessment_answers'::regclass
      AND polname='student_assessment_answers_staff_read'
  ) THEN
    RAISE EXCEPTION 'Staff-scoped attempt/answer RLS policies are missing';
  END IF;
END;
$$;

-- Exercise the atomic rate limiter as its only permitted caller in a disposable DB.
SET LOCAL ROLE service_role;
DO $rate_limit_test$
DECLARE
  v_fingerprint text := repeat('a',64);
  v_now timestamptz := '2026-12-29 12:00:00+00';
BEGIN
  IF NOT public.consume_assessment_rate_limit(v_fingerprint,3,v_now)
     OR NOT public.consume_assessment_rate_limit(v_fingerprint,3,v_now + interval '1 second')
     OR NOT public.consume_assessment_rate_limit(v_fingerprint,3,v_now + interval '2 seconds') THEN
    RAISE EXCEPTION 'Atomic rate limiter rejected a request inside the configured limit';
  END IF;
  IF public.consume_assessment_rate_limit(v_fingerprint,3,v_now + interval '3 seconds') THEN
    RAISE EXCEPTION 'Atomic rate limiter allowed a request beyond the configured limit';
  END IF;
  IF NOT public.consume_assessment_rate_limit(v_fingerprint,3,v_now + interval '15 minutes 3 seconds') THEN
    RAISE EXCEPTION 'Atomic rate limiter did not reset after the 15-minute window';
  END IF;
END;
$rate_limit_test$;
RESET ROLE;

SELECT 'assessment_migration_boundary=PASS';
ROLLBACK;
