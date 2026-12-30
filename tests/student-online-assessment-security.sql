-- Run after all five assessment migrations on an isolated restored database.
-- Catalog checks are read-only; the repeat-attempt fixture is transactional and rolled back.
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

-- Transactional repeat-attempt lifecycle integration check.
-- End-to-end attempt lifecycle test on the disposable restored database only.
-- Uses one existing active pupil/class/subject and rolls back every fixture.
begin;
do $attempt_lifecycle$
declare
  v_user uuid;
  v_term uuid;
  v_class_subject uuid;
  v_class uuid;
  v_student uuid;
  v_assessment uuid;
  v_question uuid;
  v_code uuid;
  v_code_hash text := repeat('a',64);
  v_first jsonb;
  v_second jsonb;
  v_attempts integer;
  v_distinct_codes integer;
  v_used_at timestamptz;
begin
  select id into v_user from auth.users order by created_at limit 1;
  select id into v_term from public.academic_terms
    where is_current and is_active order by start_date desc limit 1;
  if v_user is null or v_term is null then
    raise exception 'Lifecycle fixture requires an auth user and current active academic term';
  end if;

  select cs.id,cs.class_id,st.id into v_class_subject,v_class,v_student
  from public.class_subjects cs
  join public.academic_terms t on t.id=v_term
  join public.students st
    on st.academic_class_id=cs.class_id and st.enrolment_status='Active'
  where cs.is_active and (cs.academic_year is null or cs.academic_year=t.academic_year)
  order by cs.id,st.id limit 1;
  if v_class_subject is null or v_student is null then
    raise exception 'Lifecycle fixture requires an active class subject with an active pupil in the current academic year';
  end if;

  insert into public.assessment_packs(
    academic_term_id,class_subject_id,assessment_type,title,status,created_by,
    opens_at,closes_at,max_attempts,randomize_questions,duration_minutes
  ) values (
    v_term,v_class_subject,'class_test','Disposable attempt lifecycle test','open',v_user,
    now()-interval '1 minute',now()+interval '30 minutes',2,false,10
  ) returning id into v_assessment;

  insert into public.assessment_questions(
    assessment_id,question_number,question_type,question_text,options,correct_answer,marks
  ) values (
    v_assessment,1,'multiple_choice','Lifecycle test question',
    '[{"label":"A","value":"A"},{"label":"B","value":"B"}]'::jsonb,
    '"A"'::jsonb,1
  ) returning id into v_question;

  insert into public.assessment_student_access_codes(
    assessment_id,student_id,code_hash,expires_at,created_by
  ) values (
    v_assessment,v_student,v_code_hash,now()+interval '30 minutes',v_user
  ) returning id into v_code;

  perform set_config('request.jwt.claims','{"role":"service_role"}',true);
  v_first := public.claim_student_assessment_attempt(
    v_code_hash,repeat('b',64),array[v_question]
  );
  v_second := public.claim_student_assessment_attempt(
    v_code_hash,repeat('c',64),array[v_question]
  );

  if v_first->>'attempt_id' is null or v_second->>'attempt_id' is null
     or v_first->>'attempt_id'=v_second->>'attempt_id' then
    raise exception 'The same valid code did not create two distinct permitted attempts';
  end if;

  select count(*),count(distinct access_code_id)
    into v_attempts,v_distinct_codes
  from public.student_assessment_attempts
  where assessment_id=v_assessment and student_id=v_student;
  if v_attempts<>2 or v_distinct_codes<>1 then
    raise exception 'Expected exactly two attempts using one access code; got attempts %, code count %',v_attempts,v_distinct_codes;
  end if;

  select used_at into v_used_at
  from public.assessment_student_access_codes where id=v_code;
  if v_used_at is null then
    raise exception 'Access code use audit timestamp was not set';
  end if;

  begin
    perform public.claim_student_assessment_attempt(
      v_code_hash,repeat('d',64),array[v_question]
    );
    raise exception 'A third attempt unexpectedly succeeded';
  exception when others then
    if sqlerrm <> 'Permitted assessment attempts have been used' then
      raise;
    end if;
  end;

  raise notice 'PASS: same code permits two configured attempts and blocks the third';
end;
$attempt_lifecycle$;
select 'PASS: repeat-attempt lifecycle permits two attempts on one code and blocks the third' as result;
rollback;


-- Atomic access-code reissue: successful replacement revokes the old batch;
-- a rejected/incomplete replacement leaves the current batch untouched.
begin;
do $atomic_code_issue$
declare
  v_user uuid;
  v_term uuid;
  v_class_subject uuid;
  v_class uuid;
  v_student uuid;
  v_assessment uuid;
  v_question uuid;
  v_old_code uuid;
  v_codes jsonb;
  v_expected integer;
  v_issued integer;
  v_active integer;
begin
  select id into v_user from auth.users order by created_at limit 1;
  select id into v_term from public.academic_terms
    where is_current and is_active order by start_date desc limit 1;
  select cs.id,cs.class_id,st.id into v_class_subject,v_class,v_student
  from public.class_subjects cs
  join public.academic_terms t on t.id=v_term
  join public.students st
    on st.academic_class_id=cs.class_id and st.enrolment_status='Active'
  where cs.is_active and (cs.academic_year is null or cs.academic_year=t.academic_year)
  order by cs.id,st.id limit 1;
  if v_user is null or v_term is null or v_class_subject is null or v_student is null then
    raise exception 'Atomic code fixture requires an active term, class subject, pupil and auth user';
  end if;

  insert into public.assessment_packs(
    academic_term_id,class_subject_id,assessment_type,title,status,created_by,
    opens_at,closes_at,max_attempts,randomize_questions,duration_minutes
  ) values (
    v_term,v_class_subject,'class_test','Disposable atomic code issuance test','open',v_user,
    now()-interval '1 minute',now()+interval '30 minutes',1,false,10
  ) returning id into v_assessment;

  insert into public.assessment_questions(
    assessment_id,question_number,question_type,question_text,options,correct_answer,marks
  ) values (
    v_assessment,1,'multiple_choice','Atomic code issuance test question',
    '[{"label":"A","value":"A"},{"label":"B","value":"B"}]'::jsonb,
    '"A"'::jsonb,1
  ) returning id into v_question;

  insert into public.assessment_student_access_codes(
    assessment_id,student_id,code_hash,expires_at,created_by
  ) values (
    v_assessment,v_student,repeat('e',64),now()+interval '30 minutes',v_user
  ) returning id into v_old_code;

  select count(*) into v_expected
  from public.students
  where academic_class_id=v_class and enrolment_status='Active';

  select jsonb_agg(jsonb_build_object(
    'student_id',s.id,
    'code_hash',md5(s.id::text || 'new-code') || md5('new-code' || s.id::text)
  )) into v_codes
  from public.students s
  where s.academic_class_id=v_class and s.enrolment_status='Active';

  perform set_config('request.jwt.claims','{"role":"service_role"}',true);
  v_issued := public.issue_assessment_access_codes(v_assessment,v_user,v_codes);
  if v_issued<>v_expected then
    raise exception 'Atomic code issuance inserted %, expected %',v_issued,v_expected;
  end if;
  if (select revoked_at is null from public.assessment_student_access_codes where id=v_old_code) then
    raise exception 'Successful code reissue did not revoke the previous code';
  end if;

  select count(*) into v_active
  from public.assessment_student_access_codes
  where assessment_id=v_assessment and revoked_at is null;
  if v_active<>v_expected then
    raise exception 'Atomic code reissue left %, expected % active codes',v_active,v_expected;
  end if;

  begin
    perform public.issue_assessment_access_codes(
      v_assessment,v_user,jsonb_build_array(jsonb_build_object(
        'student_id',v_student,
        'code_hash',repeat('z',64)
      ))
    );
    raise exception 'Incomplete code batch unexpectedly succeeded';
  exception when others then
    if sqlerrm='Incomplete code batch unexpectedly succeeded' then raise; end if;
    if sqlerrm not like '%Invalid pupil or access-code hash%' then raise; end if;
  end;

  select count(*) into v_active
  from public.assessment_student_access_codes
  where assessment_id=v_assessment and revoked_at is null;
  if v_active<>v_expected then
    raise exception 'Failed replacement changed the previously active code batch';
  end if;
  raise notice 'PASS: code replacement is atomic and failed replacement preserves active codes';
end;
$atomic_code_issue$;
select 'PASS: atomic assessment access-code reissue and failure preservation' as result;
rollback;



-- Full submitted-attempt marking and leadership-release lifecycle.
-- Uses disposable rows in the isolated restored database and rolls everything back.
begin;
do $mark_release_lifecycle$
declare
  v_user uuid;
  v_term uuid;
  v_class_subject uuid;
  v_student uuid;
  v_assessment uuid;
  v_objective uuid;
  v_written uuid;
  v_code_hash text := repeat('f',64);
  v_claim jsonb;
  v_attempt uuid;
  v_mark jsonb;
  v_release jsonb;
  v_status text;
  v_awarded numeric;
  v_events integer;
begin
  select id into v_user from auth.users order by created_at limit 1;
  select id into v_term from public.academic_terms
    where is_current and is_active order by start_date desc limit 1;
  select cs.id,st.id into v_class_subject,v_student
  from public.class_subjects cs
  join public.academic_terms t on t.id=v_term
  join public.students st on st.academic_class_id=cs.class_id
  where cs.is_active and st.enrolment_status='Active'
    and (cs.academic_year is null or cs.academic_year=t.academic_year)
  order by cs.id,st.id limit 1;
  if v_user is null or v_term is null or v_class_subject is null or v_student is null then
    raise exception 'Mark/release fixture requires an active term, class subject, pupil and auth user';
  end if;

  insert into public.assessment_packs(
    academic_term_id,class_subject_id,assessment_type,title,status,created_by,
    opens_at,closes_at,max_attempts,randomize_questions,duration_minutes
  ) values (
    v_term,v_class_subject,'class_test','Disposable mark and release lifecycle','open',v_user,
    now()-interval '1 minute',now()+interval '30 minutes',1,false,10
  ) returning id into v_assessment;

  insert into public.assessment_questions(
    assessment_id,question_number,question_type,question_text,options,correct_answer,marks
  ) values (
    v_assessment,1,'multiple_choice','Objective lifecycle question',
    '[{"label":"A","value":"A"},{"label":"B","value":"B"}]'::jsonb,'"A"'::jsonb,1
  ) returning id into v_objective;

  insert into public.assessment_questions(
    assessment_id,question_number,question_type,question_text,marks,marking_guide
  ) values (
    v_assessment,2,'written_response','Written lifecycle question',2,'Award up to two marks.'
  ) returning id into v_written;

  insert into public.assessment_student_access_codes(
    assessment_id,student_id,code_hash,expires_at,created_by
  ) values (v_assessment,v_student,v_code_hash,now()+interval '30 minutes',v_user);

  perform set_config('request.jwt.claims','{"role":"service_role"}',true);
  v_claim := public.claim_student_assessment_attempt(
    v_code_hash,repeat('9',64),array[v_objective,v_written]
  );
  v_attempt := (v_claim->>'attempt_id')::uuid;
  if v_attempt is null then raise exception 'Attempt claim did not return an attempt id'; end if;

  insert into public.student_assessment_answers(attempt_id,question_id,answer,marks_awarded)
  values (v_attempt,v_objective,'"A"'::jsonb,1),
         (v_attempt,v_written,'"A pupil written response"'::jsonb,null);

  update public.student_assessment_attempts
  set status='submitted',submitted_at=now(),auto_score=1,total_marks=3,
      awarded_marks=1,marking_status='awaiting_teacher'
  where id=v_attempt;

  v_mark := public.record_student_assessment_mark(v_attempt,v_written,1.5,'Good explanation.',v_user);
  if v_mark->>'marking_status'<>'marked' or (v_mark->>'awarded_marks')::numeric<>2.5 then
    raise exception 'Written marking did not complete the attempt correctly: %',v_mark;
  end if;

  v_release := public.release_student_assessment_result(v_attempt,v_user);
  if coalesce((v_release->>'released')::boolean,false) is not true then
    raise exception 'Leadership release did not confirm success: %',v_release;
  end if;

  select marking_status,awarded_marks into v_status,v_awarded
  from public.student_assessment_attempts where id=v_attempt;
  if v_status<>'released' or v_awarded<>2.5 then
    raise exception 'Released attempt state/score is incorrect: %, %',v_status,v_awarded;
  end if;

  select count(*) into v_events from public.assessment_marking_events where attempt_id=v_attempt;
  if v_events<>1 then raise exception 'Expected one immutable marking event, got %',v_events; end if;
  select count(*) into v_events from public.assessment_result_release_events where attempt_id=v_attempt;
  if v_events<>1 then raise exception 'Expected one immutable result-release event, got %',v_events; end if;

  begin
    perform public.record_student_assessment_mark(v_attempt,v_written,2,'Late change',v_user);
    raise exception 'A mark was unexpectedly changed after release';
  exception when others then
    if sqlerrm <> 'Only unreleased submitted assessment attempts can be marked' then raise; end if;
  end;

  raise notice 'PASS: objective score + teacher mark + leadership release + immutable audit lifecycle';
end;
$mark_release_lifecycle$;
select 'PASS: submitted attempt marking and leadership result release lifecycle' as result;
rollback;
