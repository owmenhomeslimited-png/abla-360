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

  select cs.id,cs.class_id into v_class_subject,v_class
  from public.class_subjects cs
  join public.academic_terms t on t.id=v_term
  where cs.is_active and (cs.academic_year is null or cs.academic_year=t.academic_year)
  order by cs.id limit 1;
  if v_class_subject is null then
    raise exception 'Lifecycle fixture requires an active class subject in the current academic year';
  end if;

  select id into v_student from public.students
  where enrolment_status='Active' and academic_class_id=v_class
  order by id limit 1;
  if v_student is null then
    raise exception 'Lifecycle fixture requires an active pupil in the selected class';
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
