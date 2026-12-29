-- Teacher marking and controlled result release for pupil online assessments.
alter table public.student_assessment_answers
  add column if not exists teacher_feedback text
    check (teacher_feedback is null or length(teacher_feedback) <= 2000);

alter table public.student_assessment_attempts
  add column if not exists awarded_marks numeric(8,2),
  add column if not exists released_by uuid references auth.users(id) on delete restrict,
  add column if not exists released_at timestamptz;

create table if not exists public.assessment_marking_events (
  id uuid primary key default gen_random_uuid(),
  attempt_id uuid not null references public.student_assessment_attempts(id) on delete restrict,
  question_id uuid not null references public.assessment_questions(id) on delete restrict,
  marks_awarded numeric(8,2) not null check (marks_awarded >= 0),
  feedback text check (feedback is null or length(feedback) <= 2000),
  marked_by uuid not null references auth.users(id) on delete restrict,
  marked_at timestamptz not null default now()
);
create index if not exists assessment_marking_events_attempt_idx
  on public.assessment_marking_events (attempt_id, marked_at desc);

create table if not exists public.assessment_result_release_events (
  id uuid primary key default gen_random_uuid(),
  attempt_id uuid not null references public.student_assessment_attempts(id) on delete restrict,
  released_by uuid not null references auth.users(id) on delete restrict,
  released_at timestamptz not null default now(),
  unique (attempt_id)
);

alter table public.assessment_marking_events enable row level security;
alter table public.assessment_result_release_events enable row level security;
revoke all on public.assessment_marking_events from anon, authenticated;
revoke all on public.assessment_result_release_events from anon, authenticated;
grant all on public.assessment_marking_events to service_role;
grant all on public.assessment_result_release_events to service_role;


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
  if not found or v_question.question_type in ('multiple_choice','true_false')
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

create or replace function public.release_student_assessment_result(
  p_attempt_id uuid,
  p_released_by uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_attempt public.student_assessment_attempts%rowtype;
begin
  if coalesce(auth.jwt()->>'role','') <> 'service_role' then
    raise exception 'Service access required';
  end if;
  select * into v_attempt
  from public.student_assessment_attempts
  where id=p_attempt_id
  for update;
  if not found or v_attempt.status not in ('submitted','auto_submitted')
     or v_attempt.marking_status <> 'marked' then
    raise exception 'All questions must be marked before result release';
  end if;
  if v_attempt.released_at is not null then
    raise exception 'This result has already been released';
  end if;

  update public.student_assessment_attempts
  set marking_status='released',released_by=p_released_by,released_at=now()
  where id=p_attempt_id;

  insert into public.assessment_result_release_events(attempt_id,released_by)
  values (p_attempt_id,p_released_by);

  return jsonb_build_object('released',true,'attempt_id',p_attempt_id,'released_at',now());
end;
$$;

revoke all on function public.record_student_assessment_mark(uuid,uuid,numeric,text,uuid) from public, anon, authenticated;
grant execute on function public.record_student_assessment_mark(uuid,uuid,numeric,text,uuid) to service_role;
revoke all on function public.release_student_assessment_result(uuid,uuid) from public, anon, authenticated;
grant execute on function public.release_student_assessment_result(uuid,uuid) to service_role;

-- Audit event tables are service-role only; remove inherited PUBLIC grants too.
revoke all on table
  public.assessment_marking_events,
  public.assessment_result_release_events
from public, anon;
