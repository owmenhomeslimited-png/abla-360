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

