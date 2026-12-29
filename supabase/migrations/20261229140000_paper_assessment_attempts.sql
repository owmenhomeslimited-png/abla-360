-- Paper assessment attempts share the official attempt, marking and release model.
-- A pupil cannot mix paper and online sources for the same assessment.
alter table public.student_assessment_attempts
  add column if not exists delivery_mode text not null default 'online'
    check (delivery_mode in ('online','paper'));

alter table public.student_assessment_attempts
  alter column access_code_id drop not null,
  alter column session_token_hash drop not null;

create or replace function abla_private.guard_assessment_delivery_mode()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    if new.delivery_mode is distinct from old.delivery_mode
       or new.assessment_id is distinct from old.assessment_id
       or new.student_id is distinct from old.student_id then
      raise exception 'Assessment source, pupil and pack identity are immutable';
    end if;
    return new;
  end if;

  -- Serialize online code claims and paper submissions for this pupil.
  perform 1 from public.students where id=new.student_id for update;
  if exists (
    select 1 from public.student_assessment_attempts a
    where a.assessment_id=new.assessment_id
      and a.student_id=new.student_id
      and a.status <> 'voided'
      and a.delivery_mode is distinct from new.delivery_mode
  ) then
    raise exception 'Paper and online attempts cannot be mixed for one pupil and assessment';
  end if;
  if new.delivery_mode='paper' and exists (
    select 1 from public.student_assessment_attempts a
    where a.assessment_id=new.assessment_id
      and a.student_id=new.student_id
      and a.status <> 'voided'
  ) then
    raise exception 'A paper result already exists for this pupil and assessment';
  end if;
  return new;
end;
$$;

drop trigger if exists student_assessment_delivery_mode_guard on public.student_assessment_attempts;
create trigger student_assessment_delivery_mode_guard
before insert or update of delivery_mode, assessment_id, student_id
on public.student_assessment_attempts
for each row execute function abla_private.guard_assessment_delivery_mode();

revoke all on function abla_private.guard_assessment_delivery_mode() from public, anon, authenticated;

-- Create a fully marked paper attempt atomically. Each question is scored once,
-- all marks are range-checked, and every mark creates an immutable audit event.
create or replace function public.create_paper_assessment_attempt(
  p_assessment_id uuid,
  p_student_id uuid,
  p_marks jsonb,
  p_marked_by uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_pack record;
  v_student record;
  v_attempt_id uuid;
  v_attempt_number integer;
  v_question_count integer;
  v_total_marks numeric(8,2);
  v_component_max numeric(8,2);
  v_awarded_marks numeric(8,2);
  v_item jsonb;
  v_question_id uuid;
  v_mark numeric(8,2);
  v_feedback text;
begin
  if coalesce(auth.jwt()->>'role','') <> 'service_role' then
    raise exception 'Service access required';
  end if;
  if p_marked_by is null or p_assessment_id is null or p_student_id is null
     or coalesce(jsonb_typeof(p_marks),'') <> 'array'
     or coalesce(jsonb_array_length(p_marks),0) < 1
     or coalesce(jsonb_array_length(p_marks),0) > 150 then
    raise exception 'Invalid paper assessment submission';
  end if;

  select p.id,p.status,p.assessment_type,p.class_subject_id,p.academic_term_id,
         cs.class_id
  into v_pack
  from public.assessment_packs p
  join public.class_subjects cs on cs.id=p.class_subject_id
  where p.id=p_assessment_id
  for update of p;
  if not found or v_pack.status not in ('approved','scheduled','open','closed','completed') then
    raise exception 'Only an approved assessment can receive paper marks';
  end if;

  select s.id,s.academic_class_id,s.enrolment_status
  into v_student
  from public.students s
  where s.id=p_student_id
  for update;
  if not found or v_student.enrolment_status <> 'Active'
     or v_student.academic_class_id is distinct from v_pack.class_id then
    raise exception 'Pupil is not active in the assessment class';
  end if;

  select count(*),coalesce(sum(q.marks),0)
  into v_question_count,v_total_marks
  from public.assessment_questions q
  where q.assessment_id=p_assessment_id;
  v_component_max := case v_pack.assessment_type
    when 'class_test' then 15
    when 'individual_test' then 15
    when 'group_work' then 15
    when 'project_work' then 15
    when 'examination' then 50
    else null
  end;
  if v_question_count < 1 or v_question_count <> jsonb_array_length(p_marks)
     or v_question_count > 150 or v_component_max is null
     or v_total_marks > v_component_max then
    raise exception 'A mark is required for every question and the assessment total must respect its component maximum';
  end if;

  if exists (
    select 1
    from (
      select item->>'question_id' as question_id,count(*) as n
      from jsonb_array_elements(p_marks) as x(item)
      group by item->>'question_id'
    ) d
    where d.n <> 1 or d.question_id is null
  ) then
    raise exception 'Each question must appear exactly once';
  end if;

  v_awarded_marks := 0;
  for v_item in select value from jsonb_array_elements(p_marks)
  loop
    if coalesce(jsonb_typeof(v_item),'') <> 'object'
       or coalesce(v_item->>'question_id','') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
       or coalesce(v_item->>'marks_awarded','') !~ '^[0-9]+(\.[0-9]{1,2})?$'
       or (v_item ? 'feedback' and jsonb_typeof(v_item->'feedback') not in ('string','null'))
       or length(coalesce(v_item->>'feedback','')) > 2000 then
      raise exception 'A question mark or feedback entry is invalid';
    end if;
    v_question_id := (v_item->>'question_id')::uuid;
    v_mark := (v_item->>'marks_awarded')::numeric;
    v_feedback := nullif(v_item->>'feedback','');
    if not exists (
      select 1 from public.assessment_questions q
      where q.id=v_question_id and q.assessment_id=p_assessment_id
        and v_mark >= 0 and v_mark <= q.marks
    ) then
      raise exception 'A question is outside this assessment or its mark exceeds the maximum';
    end if;
    v_awarded_marks := v_awarded_marks + v_mark;
  end loop;

  select coalesce(max(a.attempt_number),0)+1
  into v_attempt_number
  from public.student_assessment_attempts a
  where a.assessment_id=p_assessment_id and a.student_id=p_student_id;
  if v_attempt_number > 3 then
    raise exception 'The permitted assessment attempts have been used';
  end if;

  insert into public.student_assessment_attempts(
    assessment_id,student_id,access_code_id,session_token_hash,attempt_number,
    status,started_at,expires_at,question_order,submitted_at,total_marks,
    awarded_marks,marking_status,delivery_mode
  )
  select p_assessment_id,p_student_id,null,null,v_attempt_number,
         'submitted',now(),now(),
         coalesce(jsonb_agg(q.id order by q.sort_order,q.question_number),'[]'::jsonb),
         now(),v_total_marks,v_awarded_marks,'marked','paper'
  from public.assessment_questions q
  where q.assessment_id=p_assessment_id
  returning id into v_attempt_id;

  for v_item in select value from jsonb_array_elements(p_marks)
  loop
    v_question_id := (v_item->>'question_id')::uuid;
    v_mark := (v_item->>'marks_awarded')::numeric;
    v_feedback := nullif(v_item->>'feedback','');
    insert into public.student_assessment_answers(
      attempt_id,question_id,answer,marks_awarded,teacher_feedback,marked_by,marked_at
    ) values (
      v_attempt_id,v_question_id,null,v_mark,v_feedback,p_marked_by,now()
    );
    insert into public.assessment_marking_events(
      attempt_id,question_id,marks_awarded,feedback,marked_by
    ) values (
      v_attempt_id,v_question_id,v_mark,v_feedback,p_marked_by
    );
  end loop;

  return jsonb_build_object(
    'attempt_id',v_attempt_id,
    'assessment_id',p_assessment_id,
    'student_id',p_student_id,
    'delivery_mode','paper',
    'marking_status','marked',
    'awarded_marks',v_awarded_marks,
    'total_marks',v_total_marks,
    'question_count',v_question_count,
    'released',false
  );
end;
$$;

-- Paper answers are manually scored even where the corresponding online
-- question type would normally be auto-marked. Online objective marks remain
-- protected from manual overwrite.
create or replace function public.record_student_assessment_mark(
  p_attempt_id uuid,
  p_question_id uuid,
  p_marks_awarded numeric,
  p_feedback text,
  p_marked_by uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_attempt public.student_assessment_attempts%rowtype;
  v_question public.assessment_questions%rowtype;
  v_answer_id uuid;
  v_marked_count integer;
  v_question_count integer;
  v_awarded numeric(8,2);
  v_status text;
begin
  if coalesce(auth.jwt()->>'role','') <> 'service_role' then
    raise exception 'Service access required';
  end if;
  if p_marked_by is null or p_marks_awarded is null
     or p_marks_awarded < 0 or p_feedback is not null and length(p_feedback)>2000 then
    raise exception 'Invalid marking values';
  end if;

  select * into v_attempt
  from public.student_assessment_attempts
  where id=p_attempt_id
  for update;
  if not found or v_attempt.status not in ('submitted','auto_submitted')
     or v_attempt.marking_status='released' then
    raise exception 'Only unreleased submitted assessment attempts can be marked';
  end if;

  select * into v_question
  from public.assessment_questions
  where id=p_question_id and assessment_id=v_attempt.assessment_id;
  if not found or (v_question.question_type in ('multiple_choice','true_false')
                    and v_attempt.delivery_mode <> 'paper')
     or p_marks_awarded > v_question.marks then
    raise exception 'Question or mark allocation is invalid';
  end if;

  insert into public.student_assessment_answers(
    attempt_id,question_id,marks_awarded,teacher_feedback,marked_by,marked_at
  ) values (
    p_attempt_id,p_question_id,p_marks_awarded,nullif(p_feedback,''),p_marked_by,now()
  )
  on conflict (attempt_id,question_id) do update
    set marks_awarded=excluded.marks_awarded,
        teacher_feedback=excluded.teacher_feedback,
        marked_by=excluded.marked_by,
        marked_at=excluded.marked_at
  returning id into v_answer_id;

  insert into public.assessment_marking_events(
    attempt_id,question_id,marks_awarded,feedback,marked_by
  ) values (p_attempt_id,p_question_id,p_marks_awarded,nullif(p_feedback,''),p_marked_by);

  select count(*) filter (where a.marks_awarded is not null),
         count(*),
         coalesce(sum(a.marks_awarded),0)
  into v_marked_count,v_question_count,v_awarded
  from public.assessment_questions q
  left join public.student_assessment_answers a
    on a.question_id=q.id and a.attempt_id=p_attempt_id
  where q.assessment_id=v_attempt.assessment_id;

  v_status := case when v_marked_count=v_question_count then 'marked' else 'partially_marked' end;
  update public.student_assessment_attempts
  set awarded_marks=v_awarded,marking_status=v_status
  where id=p_attempt_id;

  return jsonb_build_object(
    'marked_count',v_marked_count,
    'question_count',v_question_count,
    'awarded_marks',v_awarded,
    'marking_status',v_status
  );
end;
$$;

revoke all on function public.create_paper_assessment_attempt(uuid,uuid,jsonb,uuid) from public, anon, authenticated;
grant execute on function public.create_paper_assessment_attempt(uuid,uuid,jsonb,uuid) to service_role;
revoke all on function public.record_student_assessment_mark(uuid,uuid,numeric,text,uuid) from public, anon, authenticated;
grant execute on function public.record_student_assessment_mark(uuid,uuid,numeric,text,uuid) to service_role;

       or coalesce(v_item->>'marks_awarded','') !~ '^[0-9]+(\.[0-9]{1,2})?
      raise exception 'A question mark or feedback entry is invalid';
    end if;
    v_question_id := (v_item->>'question_id')::uuid;
    v_mark := (v_item->>'marks_awarded')::numeric;
    v_feedback := nullif(v_item->>'feedback','');
    if not exists (
      select 1 from public.assessment_questions q
      where q.id=v_question_id and q.assessment_id=p_assessment_id
        and v_mark >= 0 and v_mark <= q.marks
    ) then
      raise exception 'A question is outside this assessment or its mark exceeds the maximum';
    end if;
    v_awarded_marks := v_awarded_marks + v_mark;
  end loop;

  select coalesce(max(a.attempt_number),0)+1
  into v_attempt_number
  from public.student_assessment_attempts a
  where a.assessment_id=p_assessment_id and a.student_id=p_student_id;
  if v_attempt_number > 3 then
    raise exception 'The permitted assessment attempts have been used';
  end if;

  insert into public.student_assessment_attempts(
    assessment_id,student_id,access_code_id,session_token_hash,attempt_number,
    status,started_at,expires_at,question_order,submitted_at,total_marks,
    awarded_marks,marking_status,delivery_mode
  )
  select p_assessment_id,p_student_id,null,null,v_attempt_number,
         'submitted',now(),now(),
         coalesce(jsonb_agg(q.id order by q.sort_order,q.question_number),'[]'::jsonb),
         now(),v_total_marks,v_awarded_marks,'marked','paper'
  from public.assessment_questions q
  where q.assessment_id=p_assessment_id
  returning id into v_attempt_id;

  for v_item in select value from jsonb_array_elements(p_marks)
  loop
    v_question_id := (v_item->>'question_id')::uuid;
    v_mark := (v_item->>'marks_awarded')::numeric;
    v_feedback := nullif(v_item->>'feedback','');
    insert into public.student_assessment_answers(
      attempt_id,question_id,answer,marks_awarded,teacher_feedback,marked_by,marked_at
    ) values (
      v_attempt_id,v_question_id,null,v_mark,v_feedback,p_marked_by,now()
    );
    insert into public.assessment_marking_events(
      attempt_id,question_id,marks_awarded,feedback,marked_by
    ) values (
      v_attempt_id,v_question_id,v_mark,v_feedback,p_marked_by
    );
  end loop;

  return jsonb_build_object(
    'attempt_id',v_attempt_id,
    'assessment_id',p_assessment_id,
    'student_id',p_student_id,
    'delivery_mode','paper',
    'marking_status','marked',
    'awarded_marks',v_awarded_marks,
    'total_marks',v_total_marks,
    'question_count',v_question_count,
    'released',false
  );
end;
$$;

-- Paper answers are manually scored even where the corresponding online
-- question type would normally be auto-marked. Online objective marks remain
-- protected from manual overwrite.
create or replace function public.record_student_assessment_mark(
  p_attempt_id uuid,
  p_question_id uuid,
  p_marks_awarded numeric,
  p_feedback text,
  p_marked_by uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_attempt public.student_assessment_attempts%rowtype;
  v_question public.assessment_questions%rowtype;
  v_answer_id uuid;
  v_marked_count integer;
  v_question_count integer;
  v_awarded numeric(8,2);
  v_status text;
begin
  if coalesce(auth.jwt()->>'role','') <> 'service_role' then
    raise exception 'Service access required';
  end if;
  if p_marked_by is null or p_marks_awarded is null
     or p_marks_awarded < 0 or p_feedback is not null and length(p_feedback)>2000 then
    raise exception 'Invalid marking values';
  end if;

  select * into v_attempt
  from public.student_assessment_attempts
  where id=p_attempt_id
  for update;
  if not found or v_attempt.status not in ('submitted','auto_submitted')
     or v_attempt.marking_status='released' then
    raise exception 'Only unreleased submitted assessment attempts can be marked';
  end if;

  select * into v_question
  from public.assessment_questions
  where id=p_question_id and assessment_id=v_attempt.assessment_id;
  if not found or (v_question.question_type in ('multiple_choice','true_false')
                    and v_attempt.delivery_mode <> 'paper')
     or p_marks_awarded > v_question.marks then
    raise exception 'Question or mark allocation is invalid';
  end if;

  insert into public.student_assessment_answers(
    attempt_id,question_id,marks_awarded,teacher_feedback,marked_by,marked_at
  ) values (
    p_attempt_id,p_question_id,p_marks_awarded,nullif(p_feedback,''),p_marked_by,now()
  )
  on conflict (attempt_id,question_id) do update
    set marks_awarded=excluded.marks_awarded,
        teacher_feedback=excluded.teacher_feedback,
        marked_by=excluded.marked_by,
        marked_at=excluded.marked_at
  returning id into v_answer_id;

  insert into public.assessment_marking_events(
    attempt_id,question_id,marks_awarded,feedback,marked_by
  ) values (p_attempt_id,p_question_id,p_marks_awarded,nullif(p_feedback,''),p_marked_by);

  select count(*) filter (where a.marks_awarded is not null),
         count(*),
         coalesce(sum(a.marks_awarded),0)
  into v_marked_count,v_question_count,v_awarded
  from public.assessment_questions q
  left join public.student_assessment_answers a
    on a.question_id=q.id and a.attempt_id=p_attempt_id
  where q.assessment_id=v_attempt.assessment_id;

  v_status := case when v_marked_count=v_question_count then 'marked' else 'partially_marked' end;
  update public.student_assessment_attempts
  set awarded_marks=v_awarded,marking_status=v_status
  where id=p_attempt_id;

  return jsonb_build_object(
    'marked_count',v_marked_count,
    'question_count',v_question_count,
    'awarded_marks',v_awarded,
    'marking_status',v_status
  );
end;
$$;

revoke all on function public.create_paper_assessment_attempt(uuid,uuid,jsonb,uuid) from public, anon, authenticated;
grant execute on function public.create_paper_assessment_attempt(uuid,uuid,jsonb,uuid) to service_role;
revoke all on function public.record_student_assessment_mark(uuid,uuid,numeric,text,uuid) from public, anon, authenticated;
grant execute on function public.record_student_assessment_mark(uuid,uuid,numeric,text,uuid) to service_role;

       or (v_item ? 'feedback' and jsonb_typeof(v_item->'feedback') not in ('string','null'))
       or length(coalesce(v_item->>'feedback','')) > 2000 then
      raise exception 'A question mark or feedback entry is invalid';
    end if;
    v_question_id := (v_item->>'question_id')::uuid;
    v_mark := (v_item->>'marks_awarded')::numeric;
    v_feedback := nullif(v_item->>'feedback','');
    if not exists (
      select 1 from public.assessment_questions q
      where q.id=v_question_id and q.assessment_id=p_assessment_id
        and v_mark >= 0 and v_mark <= q.marks
    ) then
      raise exception 'A question is outside this assessment or its mark exceeds the maximum';
    end if;
    v_awarded_marks := v_awarded_marks + v_mark;
  end loop;

  select coalesce(max(a.attempt_number),0)+1
  into v_attempt_number
  from public.student_assessment_attempts a
  where a.assessment_id=p_assessment_id and a.student_id=p_student_id;
  if v_attempt_number > 3 then
    raise exception 'The permitted assessment attempts have been used';
  end if;

  insert into public.student_assessment_attempts(
    assessment_id,student_id,access_code_id,session_token_hash,attempt_number,
    status,started_at,expires_at,question_order,submitted_at,total_marks,
    awarded_marks,marking_status,delivery_mode
  )
  select p_assessment_id,p_student_id,null,null,v_attempt_number,
         'submitted',now(),now(),
         coalesce(jsonb_agg(q.id order by q.sort_order,q.question_number),'[]'::jsonb),
         now(),v_total_marks,v_awarded_marks,'marked','paper'
  from public.assessment_questions q
  where q.assessment_id=p_assessment_id
  returning id into v_attempt_id;

  for v_item in select value from jsonb_array_elements(p_marks)
  loop
    v_question_id := (v_item->>'question_id')::uuid;
    v_mark := (v_item->>'marks_awarded')::numeric;
    v_feedback := nullif(v_item->>'feedback','');
    insert into public.student_assessment_answers(
      attempt_id,question_id,answer,marks_awarded,teacher_feedback,marked_by,marked_at
    ) values (
      v_attempt_id,v_question_id,null,v_mark,v_feedback,p_marked_by,now()
    );
    insert into public.assessment_marking_events(
      attempt_id,question_id,marks_awarded,feedback,marked_by
    ) values (
      v_attempt_id,v_question_id,v_mark,v_feedback,p_marked_by
    );
  end loop;

  return jsonb_build_object(
    'attempt_id',v_attempt_id,
    'assessment_id',p_assessment_id,
    'student_id',p_student_id,
    'delivery_mode','paper',
    'marking_status','marked',
    'awarded_marks',v_awarded_marks,
    'total_marks',v_total_marks,
    'question_count',v_question_count,
    'released',false
  );
end;
$$;

-- Paper answers are manually scored even where the corresponding online
-- question type would normally be auto-marked. Online objective marks remain
-- protected from manual overwrite.
create or replace function public.record_student_assessment_mark(
  p_attempt_id uuid,
  p_question_id uuid,
  p_marks_awarded numeric,
  p_feedback text,
  p_marked_by uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_attempt public.student_assessment_attempts%rowtype;
  v_question public.assessment_questions%rowtype;
  v_answer_id uuid;
  v_marked_count integer;
  v_question_count integer;
  v_awarded numeric(8,2);
  v_status text;
begin
  if coalesce(auth.jwt()->>'role','') <> 'service_role' then
    raise exception 'Service access required';
  end if;
  if p_marked_by is null or p_marks_awarded is null
     or p_marks_awarded < 0 or p_feedback is not null and length(p_feedback)>2000 then
    raise exception 'Invalid marking values';
  end if;

  select * into v_attempt
  from public.student_assessment_attempts
  where id=p_attempt_id
  for update;
  if not found or v_attempt.status not in ('submitted','auto_submitted')
     or v_attempt.marking_status='released' then
    raise exception 'Only unreleased submitted assessment attempts can be marked';
  end if;

  select * into v_question
  from public.assessment_questions
  where id=p_question_id and assessment_id=v_attempt.assessment_id;
  if not found or (v_question.question_type in ('multiple_choice','true_false')
                    and v_attempt.delivery_mode <> 'paper')
     or p_marks_awarded > v_question.marks then
    raise exception 'Question or mark allocation is invalid';
  end if;

  insert into public.student_assessment_answers(
    attempt_id,question_id,marks_awarded,teacher_feedback,marked_by,marked_at
  ) values (
    p_attempt_id,p_question_id,p_marks_awarded,nullif(p_feedback,''),p_marked_by,now()
  )
  on conflict (attempt_id,question_id) do update
    set marks_awarded=excluded.marks_awarded,
        teacher_feedback=excluded.teacher_feedback,
        marked_by=excluded.marked_by,
        marked_at=excluded.marked_at
  returning id into v_answer_id;

  insert into public.assessment_marking_events(
    attempt_id,question_id,marks_awarded,feedback,marked_by
  ) values (p_attempt_id,p_question_id,p_marks_awarded,nullif(p_feedback,''),p_marked_by);

  select count(*) filter (where a.marks_awarded is not null),
         count(*),
         coalesce(sum(a.marks_awarded),0)
  into v_marked_count,v_question_count,v_awarded
  from public.assessment_questions q
  left join public.student_assessment_answers a
    on a.question_id=q.id and a.attempt_id=p_attempt_id
  where q.assessment_id=v_attempt.assessment_id;

  v_status := case when v_marked_count=v_question_count then 'marked' else 'partially_marked' end;
  update public.student_assessment_attempts
  set awarded_marks=v_awarded,marking_status=v_status
  where id=p_attempt_id;

  return jsonb_build_object(
    'marked_count',v_marked_count,
    'question_count',v_question_count,
    'awarded_marks',v_awarded,
    'marking_status',v_status
  );
end;
$$;

revoke all on function public.create_paper_assessment_attempt(uuid,uuid,jsonb,uuid) from public, anon, authenticated;
grant execute on function public.create_paper_assessment_attempt(uuid,uuid,jsonb,uuid) to service_role;
revoke all on function public.record_student_assessment_mark(uuid,uuid,numeric,text,uuid) from public, anon, authenticated;
grant execute on function public.record_student_assessment_mark(uuid,uuid,numeric,text,uuid) to service_role;
