-- Secure pupil online assessment attempts. All pupil traffic is mediated by
-- the student-assessment Edge Function; no anonymous table access is granted.
alter table public.assessment_packs
  add column if not exists opens_at timestamptz,
  add column if not exists closes_at timestamptz,
  add column if not exists max_attempts smallint not null default 1
    check (max_attempts between 1 and 3),
  add column if not exists randomize_questions boolean not null default false;

alter table public.assessment_packs
  add constraint assessment_pack_window_valid
  check (opens_at is null or closes_at is null or closes_at > opens_at);

create table if not exists public.assessment_student_access_codes (
  id uuid primary key default gen_random_uuid(),
  assessment_id uuid not null references public.assessment_packs(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete restrict,
  code_hash text not null unique,
  expires_at timestamptz not null,
  revoked_at timestamptz,
  used_at timestamptz,
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now()
);
create index if not exists assessment_student_access_codes_lookup_idx
  on public.assessment_student_access_codes (assessment_id, student_id, expires_at)
  where revoked_at is null;

create table if not exists public.student_assessment_attempts (
  id uuid primary key default gen_random_uuid(),
  assessment_id uuid not null references public.assessment_packs(id) on delete restrict,
  student_id uuid not null references public.students(id) on delete restrict,
  access_code_id uuid not null references public.assessment_student_access_codes(id) on delete restrict,
  session_token_hash text not null unique,
  attempt_number smallint not null check (attempt_number between 1 and 3),
  status text not null default 'in_progress'
    check (status in ('in_progress','submitted','auto_submitted','voided')),
  started_at timestamptz not null default now(),
  expires_at timestamptz not null,
  question_order jsonb not null default '[]'::jsonb check (jsonb_typeof(question_order)='array'),
  submitted_at timestamptz,
  auto_score numeric(8,2),
  total_marks numeric(8,2),
  marking_status text not null default 'awaiting_teacher'
    check (marking_status in ('awaiting_teacher','partially_marked','marked','released')),
  created_at timestamptz not null default now(),
  unique (assessment_id, student_id, attempt_number)
);
create index if not exists student_assessment_attempts_assessment_idx
  on public.student_assessment_attempts (assessment_id, status, started_at);
create index if not exists student_assessment_attempts_student_idx
  on public.student_assessment_attempts (student_id, assessment_id);

create table if not exists public.student_assessment_answers (
  id uuid primary key default gen_random_uuid(),
  attempt_id uuid not null references public.student_assessment_attempts(id) on delete cascade,
  question_id uuid not null references public.assessment_questions(id) on delete restrict,
  answer jsonb,
  marks_awarded numeric(8,2),
  marked_by uuid references auth.users(id) on delete restrict,
  marked_at timestamptz,
  saved_at timestamptz not null default now(),
  unique (attempt_id, question_id)
);
create index if not exists student_assessment_answers_attempt_idx
  on public.student_assessment_answers (attempt_id);

-- Hashed client fingerprints only; raw IP addresses are never stored.
create table if not exists public.assessment_portal_rate_limits (
  fingerprint_hash text primary key,
  window_started_at timestamptz not null,
  request_count integer not null default 1 check (request_count between 1 and 1000),
  updated_at timestamptz not null default now()
);

alter table public.assessment_student_access_codes enable row level security;
alter table public.student_assessment_attempts enable row level security;
alter table public.student_assessment_answers enable row level security;
alter table public.assessment_portal_rate_limits enable row level security;

-- Access codes, answer payloads and rate-limit fingerprints are intentionally
-- unavailable through the Data API. The Edge Function uses service_role only.
revoke all on public.assessment_student_access_codes from anon, authenticated;
revoke all on public.assessment_portal_rate_limits from anon, authenticated;
grant all on public.assessment_student_access_codes to service_role;
grant all on public.student_assessment_attempts to service_role;
grant all on public.student_assessment_answers to service_role;
grant all on public.assessment_portal_rate_limits to service_role;

grant select on public.student_assessment_attempts to authenticated;
grant select on public.student_assessment_answers to authenticated;

create policy student_assessment_attempts_staff_read
  on public.student_assessment_attempts for select to authenticated
  using (
    public.has_staff_role(array['proprietor','administrator'])
    or exists (
      select 1
      from public.assessment_packs p
      join public.academic_terms t on t.id=p.academic_term_id
      join public.academic_subject_teacher_assignments a on a.class_subject_id=p.class_subject_id
      join public.staff_profiles sp on sp.id=a.staff_profile_id
      where p.id=student_assessment_attempts.assessment_id
        and a.academic_year=t.academic_year
        and a.is_active and sp.is_active
        and sp.user_id=(select auth.uid())
    )
  );

create policy student_assessment_answers_staff_read
  on public.student_assessment_answers for select to authenticated
  using (
    exists (
      select 1 from public.student_assessment_attempts at
      join public.assessment_packs p on p.id=at.assessment_id
      join public.academic_terms t on t.id=p.academic_term_id
      where at.id=student_assessment_answers.attempt_id
        and (
          public.has_staff_role(array['proprietor','administrator'])
          or exists (
            select 1
            from public.academic_subject_teacher_assignments a
            join public.staff_profiles sp on sp.id=a.staff_profile_id
            where a.class_subject_id=p.class_subject_id
              and a.academic_year=t.academic_year
              and a.is_active and sp.is_active
              and sp.user_id=(select auth.uid())
          )
        )
    )
  );

-- Service-role access is confined to the Edge Function. No public RPC or
-- anonymous SQL function can read answer keys or alter attempt records.
