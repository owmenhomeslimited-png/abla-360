-- Transactional integration rehearsal for online and paper assessment lifecycles.
-- Runs only against the disposable restored database in GitHub Actions.
-- All fixtures are rolled back; no production pupil or assessment rows are changed.

begin;

do $assessment_e2e$
declare
  v_actor uuid;
  v_class_id uuid;
  v_term_id uuid;
  v_class_subject_id uuid;
  v_students uuid[];
  v_student_paper uuid;
  v_student_online uuid;
  v_assessment_id uuid;
  v_q1 uuid;
  v_q2 uuid;
  v_q3 uuid;
  v_paper jsonb;
  v_online jsonb;
  v_paper_attempt uuid;
  v_online_attempt uuid;
  v_code_hash text := repeat('a',64);
  v_session_hash text := repeat('b',64);
  v_failed boolean;
  v_attempt record;
begin
  select u.id into v_actor from auth.users u order by u.created_at limit 1;
  if v_actor is null then
    raise exception 'Functional rehearsal requires one restored auth user';
  end if;

  select s.academic_class_id into v_class_id
  from public.students s
  join public.class_subjects cs on cs.class_id=s.academic_class_id and cs.is_active
  join public.academic_terms t on t.is_current and t.is_active
    and (cs.academic_year is null or cs.academic_year=t.academic_year)
  where s.enrolment_status='Active'
  group by s.academic_class_id
  having count(distinct s.id) >= 2
  order by s.academic_class_id
  limit 1;
  if v_class_id is null then
    raise exception 'Functional rehearsal requires a current active class with at least two active pupils and an active subject';
  end if;

  select t.id into v_term_id
  from public.academic_terms t
  where t.is_current and t.is_active
  order by t.start_date desc
  limit 1;

  select cs.id into v_class_subject_id
  from public.class_subjects cs
  where cs.class_id=v_class_id and cs.is_active
    and (cs.academic_year is null or cs.academic_year=(select academic_year from public.academic_terms where id=v_term_id))
  order by cs.id
  limit 1;

  select array_agg(x.id order by x.id) into v_students
  from (
    select s.id
    from public.students s
    where s.academic_class_id=v_class_id and s.enrolment_status='Active'
    order by s.id
    limit 2
  ) x;
  v_student_paper := v_students[1];
  v_student_online := v_students[2];

  insert into public.assessment_packs(
    academic_term_id,class_subject_id,assessment_type,title,instructions,
    assessment_date,duration_minutes,status,source_type,created_by,
    opens_at,closes_at,max_attempts
  ) values (
    v_term_id,v_class_subject_id,'class_test',
    'Disposable E2E assessment rehearsal','Automated rollback-only functional test.',
    current_date,30,'open','manual',v_actor,
    now()-interval '5 minutes',now()+interval '2 hours',2
  ) returning id into v_assessment_id;

  insert into public.assessment_questions(
    assessment_id,question_number,question_type,question_text,options,
    correct_answer,marks,sort_order
  ) values (
    v_assessment_id,1,'multiple_choice','Rehearsal objective question',
    '[{"label":"A","value":"A"},{"label":"B","value":"B"}]'::jsonb,'"A"'::jsonb,5,1
  ) returning id into v_q1;
  insert into public.assessment_questions(
    assessment_id,question_number,question_type,question_text,options,
    correct_answer,marks,sort_order
  ) values (
    v_assessment_id,2,'short_answer','Rehearsal short answer','[]'::jsonb,
    null,5,2
  ) returning id into v_q2;
  insert into public.assessment_questions(
    assessment_id,question_number,question_type,question_text,options,
    correct_answer,marks,sort_order
  ) values (
    v_assessment_id,3,'written_response','Rehearsal written response','[]'::jsonb,
    null,5,3
  ) returning id into v_q3;

  perform set_config('request.jwt.claims','{"role":"service_role"}',true);

  v_paper := public.create_paper_assessment_attempt(
    v_assessment_id,v_student_paper,
    jsonb_build_array(
      jsonb_build_object('question_id',v_q1,'marks_awarded',4,'feedback','Paper objective mark'),
      jsonb_build_object('question_id',v_q2,'marks_awarded',3,'feedback','Paper short-answer feedback'),
      jsonb_build_object('question_id',v_q3,'marks_awarded',2,'feedback','Paper written feedback')
    ),
    v_actor
  );
  v_paper_attempt := (v_paper->>'attempt_id')::uuid;

  if v_paper->>'delivery_mode' <> 'paper'
     or v_paper->>'marking_status' <> 'marked'
     or (v_paper->>'awarded_marks')::numeric <> 9
     or (v_paper->>'total_marks')::numeric <> 15 then
    raise exception 'Paper attempt creation returned an unexpected result';
  end if;

  perform public.record_student_assessment_mark(v_paper_attempt,v_q1,5,'Corrected paper objective mark',v_actor);
  select * into v_attempt from public.student_assessment_attempts where id=v_paper_attempt;
  if v_attempt.awarded_marks <> 10 or v_attempt.marking_status <> 'marked' then
    raise exception 'Paper mark correction did not recalculate the attempt';
  end if;
  if (select count(*) from public.assessment_marking_events where attempt_id=v_paper_attempt) <> 4 then
    raise exception 'Paper mark and correction audit events are incomplete';
  end if;

  perform public.release_student_assessment_result(v_paper_attempt,v_actor);
  if not exists (
    select 1 from public.student_assessment_attempts
    where id=v_paper_attempt and marking_status='released' and released_at is not null
  ) or not exists (
    select 1 from public.assessment_result_release_events where attempt_id=v_paper_attempt
  ) then
    raise exception 'Paper result release was not recorded';
  end if;

  v_failed := false;
  begin
    perform public.release_student_assessment_result(v_paper_attempt,v_actor);
  exception when others then
    v_failed := true;
  end;
  if not v_failed then raise exception 'Duplicate result release was not rejected'; end if;

  v_failed := false;
  begin
    perform public.record_student_assessment_mark(v_paper_attempt,v_q1,4,'Late edit',v_actor);
  exception when others then
    v_failed := true;
  end;
  if not v_failed then raise exception 'A released paper result accepted a later mark edit'; end if;

  v_failed := false;
  begin
    perform public.create_paper_assessment_attempt(
      v_assessment_id,v_student_paper,
      jsonb_build_array(
        jsonb_build_object('question_id',v_q1,'marks_awarded',5),
        jsonb_build_object('question_id',v_q2,'marks_awarded',5),
        jsonb_build_object('question_id',v_q3,'marks_awarded',5)
      ),v_actor
    );
  exception when others then
    v_failed := true;
  end;
  if not v_failed then raise exception 'A duplicate paper attempt was not rejected'; end if;

  -- A pupil who has a paper attempt cannot also start an online attempt.
  insert into public.assessment_student_access_codes(
    assessment_id,student_id,code_hash,expires_at,created_by
  ) values (
    v_assessment_id,v_student_paper,v_code_hash,now()+interval '1 hour',v_actor
  );
  v_failed := false;
  begin
    insert into public.student_assessment_attempts(
      assessment_id,student_id,access_code_id,session_token_hash,attempt_number,
      status,expires_at,question_order,total_marks,delivery_mode
    )
    select v_assessment_id,v_student_paper,c.id,v_session_hash,2,
      'in_progress',now()+interval '20 minutes',jsonb_build_array(v_q1,v_q2,v_q3),15,'online'
    from public.assessment_student_access_codes c
    where c.code_hash=v_code_hash;
  exception when others then
    v_failed := true;
  end;
  if not v_failed then raise exception 'Paper and online attempts were allowed for the same pupil'; end if;

  -- Complete an online attempt for a second pupil, including one-time code claim.
  insert into public.assessment_student_access_codes(
    assessment_id,student_id,code_hash,expires_at,created_by
  ) values (
    v_assessment_id,v_student_online,repeat('c',64),now()+interval '1 hour',v_actor
  );
  v_online := public.claim_student_assessment_attempt(
    repeat('c',64),repeat('d',64),array[v_q1,v_q2,v_q3]::uuid[]
  );
  v_online_attempt := (v_online->>'attempt_id')::uuid;
  if v_online_attempt is null or not exists (
    select 1 from public.student_assessment_attempts
    where id=v_online_attempt and student_id=v_student_online
      and delivery_mode='online' and status='in_progress'
  ) then
    raise exception 'Online access-code claim did not create the expected attempt';
  end if;
  if not exists (
    select 1 from public.assessment_student_access_codes
    where code_hash=repeat('c',64) and used_at is not null
  ) then
    raise exception 'Online access code was not consumed atomically';
  end if;

  v_failed := false;
  begin
    perform public.claim_student_assessment_attempt(
      repeat('c',64),repeat('e',64),array[v_q1,v_q2,v_q3]::uuid[]
    );
  exception when others then
    v_failed := true;
  end;
  if not v_failed then raise exception 'A consumed online access code was accepted twice'; end if;

  insert into public.student_assessment_answers(attempt_id,question_id,answer,marks_awarded)
  values (v_online_attempt,v_q1,'"A"'::jsonb,5);

  update public.student_assessment_attempts
  set status='submitted',submitted_at=now()
  where id=v_online_attempt;

  perform public.record_student_assessment_mark(v_online_attempt,v_q2,5,'Online short-answer feedback',v_actor);
  perform public.record_student_assessment_mark(v_online_attempt,v_q3,5,'Online written feedback',v_actor);
  select * into v_attempt from public.student_assessment_attempts where id=v_online_attempt;
  if v_attempt.awarded_marks <> 15 or v_attempt.marking_status <> 'marked' then
    raise exception 'Online objective and teacher marks did not aggregate correctly';
  end if;

  perform public.release_student_assessment_result(v_online_attempt,v_actor);
  if not exists (
    select 1 from public.student_assessment_attempts
    where id=v_online_attempt and marking_status='released' and released_at is not null
  ) then
    raise exception 'Online result release was not recorded';
  end if;

end;
$assessment_e2e$;

select 'PASS: paper creation, correction, audit, release, duplicate guards, source isolation, online code claim, marking and release' as result;

rollback;
