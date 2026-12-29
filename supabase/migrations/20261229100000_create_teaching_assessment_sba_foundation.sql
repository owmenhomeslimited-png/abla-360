-- Teaching, lesson delivery and assessment authoring foundation.
-- Forward-only schema change. Do not apply to production until a fresh verified
-- encrypted backup and isolated restore rehearsal have passed.

create table if not exists public.lesson_delivery_records (
  id uuid primary key default gen_random_uuid(),
  lesson_plan_id uuid not null unique references public.lesson_plans(id) on delete restrict,
  delivery_status text not null check (delivery_status in ('taught','partially_taught','postponed','not_taught')),
  taught_on date not null default current_date,
  coverage_notes text check (coverage_notes is null or length(coverage_notes) <= 2000),
  recorded_by uuid not null references auth.users(id) on delete restrict,
  recorded_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists lesson_delivery_records_status_date_idx
  on public.lesson_delivery_records (delivery_status, taught_on desc);

alter table public.lesson_delivery_records enable row level security;
grant select, insert, update on public.lesson_delivery_records to authenticated;

create policy lesson_delivery_records_leadership_all
  on public.lesson_delivery_records for all to authenticated
  using (public.has_staff_role(array['proprietor','administrator']))
  with check (public.has_staff_role(array['proprietor','administrator']));

create policy lesson_delivery_records_teacher_read
  on public.lesson_delivery_records for select to authenticated
  using (
    exists (
      select 1
      from public.lesson_plans lp
      join public.staff_profiles sp on sp.id = lp.author_staff_profile_id
      where lp.id = lesson_delivery_records.lesson_plan_id
        and sp.user_id = (select auth.uid())
        and sp.is_active
    )
  );

create policy lesson_delivery_records_teacher_insert
  on public.lesson_delivery_records for insert to authenticated
  with check (
    recorded_by = (select auth.uid())
    and exists (
      select 1
      from public.lesson_plans lp
      join public.staff_profiles sp on sp.id = lp.author_staff_profile_id
      where lp.id = lesson_delivery_records.lesson_plan_id
        and sp.user_id = (select auth.uid())
        and sp.is_active
    )
  );

create policy lesson_delivery_records_teacher_update
  on public.lesson_delivery_records for update to authenticated
  using (
    recorded_by = (select auth.uid())
    and exists (
      select 1
      from public.lesson_plans lp
      join public.staff_profiles sp on sp.id = lp.author_staff_profile_id
      where lp.id = lesson_delivery_records.lesson_plan_id
        and sp.user_id = (select auth.uid())
        and sp.is_active
    )
  )
  with check (
    recorded_by = (select auth.uid())
    and exists (
      select 1
      from public.lesson_plans lp
      join public.staff_profiles sp on sp.id = lp.author_staff_profile_id
      where lp.id = lesson_delivery_records.lesson_plan_id
        and sp.user_id = (select auth.uid())
        and sp.is_active
    )
  );

create table if not exists public.assessment_packs (
  id uuid primary key default gen_random_uuid(),
  academic_term_id uuid not null references public.academic_terms(id) on delete restrict,
  class_subject_id uuid not null references public.class_subjects(id) on delete restrict,
  assessment_type text not null check (assessment_type in ('class_test','individual_test','group_work','project_work','examination')),
  title text not null check (length(trim(title)) between 1 and 220),
  instructions text,
  assessment_date date,
  duration_minutes integer check (duration_minutes is null or duration_minutes between 1 and 300),
  status text not null default 'draft' check (status in ('draft','submitted','returned','approved','scheduled','open','closed','completed','released','archived')),
  source_type text not null default 'manual' check (source_type in ('manual','chatgpt_import')),
  created_by uuid not null references auth.users(id) on delete restrict,
  approved_by uuid references auth.users(id) on delete restrict,
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists assessment_packs_term_subject_idx
  on public.assessment_packs (academic_term_id, class_subject_id, created_at desc);

alter table public.assessment_packs enable row level security;
grant select, insert, update on public.assessment_packs to authenticated;

create policy assessment_packs_leadership_all
  on public.assessment_packs for all to authenticated
  using (public.has_staff_role(array['proprietor','administrator']))
  with check (public.has_staff_role(array['proprietor','administrator']));

create policy assessment_packs_teacher_read
  on public.assessment_packs for select to authenticated
  using (
    exists (
      select 1
      from public.academic_subject_teacher_assignments a
      join public.staff_profiles sp on sp.id = a.staff_profile_id
      join public.class_subjects cs on cs.id = assessment_packs.class_subject_id
      join public.academic_terms t on t.id = assessment_packs.academic_term_id
      where a.class_subject_id = assessment_packs.class_subject_id
        and a.academic_year = t.academic_year
        and a.is_active and sp.is_active
        and sp.user_id = (select auth.uid())
        and cs.is_active
    )
  );

create policy assessment_packs_teacher_insert
  on public.assessment_packs for insert to authenticated
  with check (
    created_by = (select auth.uid())
    and status = 'draft'
    and exists (
      select 1
      from public.academic_subject_teacher_assignments a
      join public.staff_profiles sp on sp.id = a.staff_profile_id
      join public.class_subjects cs on cs.id = assessment_packs.class_subject_id
      join public.academic_terms t on t.id = assessment_packs.academic_term_id
      where a.class_subject_id = assessment_packs.class_subject_id
        and a.academic_year = t.academic_year
        and a.is_active and sp.is_active
        and sp.user_id = (select auth.uid())
        and cs.is_active
    )
  );

create policy assessment_packs_teacher_update
  on public.assessment_packs for update to authenticated
  using (
    created_by = (select auth.uid())
    and status in ('draft','returned')
    and exists (
      select 1
      from public.academic_subject_teacher_assignments a
      join public.staff_profiles sp on sp.id = a.staff_profile_id
      join public.class_subjects cs on cs.id = assessment_packs.class_subject_id
      join public.academic_terms t on t.id = assessment_packs.academic_term_id
      where a.class_subject_id = assessment_packs.class_subject_id
        and a.academic_year = t.academic_year
        and a.is_active and sp.is_active
        and sp.user_id = (select auth.uid())
        and cs.is_active
    )
  )
  with check (
    created_by = (select auth.uid())
    and status in ('draft','submitted')
    and exists (
      select 1
      from public.academic_subject_teacher_assignments a
      join public.staff_profiles sp on sp.id = a.staff_profile_id
      join public.class_subjects cs on cs.id = assessment_packs.class_subject_id
      join public.academic_terms t on t.id = assessment_packs.academic_term_id
      where a.class_subject_id = assessment_packs.class_subject_id
        and a.academic_year = t.academic_year
        and a.is_active and sp.is_active
        and sp.user_id = (select auth.uid())
        and cs.is_active
    )
  );

create table if not exists public.assessment_questions (
  id uuid primary key default gen_random_uuid(),
  assessment_id uuid not null references public.assessment_packs(id) on delete cascade,
  question_number integer not null check (question_number between 1 and 500),
  question_type text not null check (question_type in ('multiple_choice','true_false','short_answer','written_response','image_based')),
  question_text text not null check (length(trim(question_text)) between 1 and 10000),
  options jsonb not null default '[]'::jsonb check (jsonb_typeof(options) = 'array'),
  correct_answer jsonb,
  marks numeric(6,2) not null check (marks > 0 and marks <= 100),
  marking_guide text,
  image_storage_path text,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (assessment_id, question_number)
);

create index if not exists assessment_questions_pack_order_idx
  on public.assessment_questions (assessment_id, sort_order, question_number);

alter table public.assessment_questions enable row level security;
grant select, insert, update, delete on public.assessment_questions to authenticated;

create policy assessment_questions_leadership_all
  on public.assessment_questions for all to authenticated
  using (
    public.has_staff_role(array['proprietor','administrator'])
  )
  with check (
    public.has_staff_role(array['proprietor','administrator'])
  );

create policy assessment_questions_teacher_read
  on public.assessment_questions for select to authenticated
  using (
    exists (
      select 1 from public.assessment_packs p
      where p.id = assessment_questions.assessment_id
        and exists (
          select 1
          from public.academic_subject_teacher_assignments a
          join public.staff_profiles sp on sp.id = a.staff_profile_id
          join public.academic_terms t on t.id = p.academic_term_id
          where a.class_subject_id = p.class_subject_id
            and a.academic_year = t.academic_year
            and a.is_active and sp.is_active
            and sp.user_id = (select auth.uid())
        )
    )
  );

create policy assessment_questions_teacher_insert
  on public.assessment_questions for insert to authenticated
  with check (
    exists (
      select 1
      from public.assessment_packs p
      join public.academic_terms t on t.id=p.academic_term_id
      join public.academic_subject_teacher_assignments a on a.class_subject_id=p.class_subject_id
      join public.staff_profiles sp on sp.id=a.staff_profile_id
      where p.id=assessment_questions.assessment_id
        and p.created_by=(select auth.uid())
        and p.status in ('draft','returned')
        and a.academic_year=t.academic_year
        and a.is_active and sp.is_active
        and sp.user_id=(select auth.uid())
    )
  );

create policy assessment_questions_teacher_update
  on public.assessment_questions for update to authenticated
  using (
    exists (
      select 1
      from public.assessment_packs p
      join public.academic_terms t on t.id=p.academic_term_id
      join public.academic_subject_teacher_assignments a on a.class_subject_id=p.class_subject_id
      join public.staff_profiles sp on sp.id=a.staff_profile_id
      where p.id=assessment_questions.assessment_id
        and p.created_by=(select auth.uid())
        and p.status in ('draft','returned')
        and a.academic_year=t.academic_year
        and a.is_active and sp.is_active
        and sp.user_id=(select auth.uid())
    )
  )
  with check (
    exists (
      select 1
      from public.assessment_packs p
      join public.academic_terms t on t.id=p.academic_term_id
      join public.academic_subject_teacher_assignments a on a.class_subject_id=p.class_subject_id
      join public.staff_profiles sp on sp.id=a.staff_profile_id
      where p.id=assessment_questions.assessment_id
        and p.created_by=(select auth.uid())
        and p.status in ('draft','returned')
        and a.academic_year=t.academic_year
        and a.is_active and sp.is_active
        and sp.user_id=(select auth.uid())
    )
  );

create policy assessment_questions_teacher_delete
  on public.assessment_questions for delete to authenticated
  using (
    exists (
      select 1
      from public.assessment_packs p
      join public.academic_terms t on t.id=p.academic_term_id
      join public.academic_subject_teacher_assignments a on a.class_subject_id=p.class_subject_id
      join public.staff_profiles sp on sp.id=a.staff_profile_id
      where p.id=assessment_questions.assessment_id
        and p.created_by=(select auth.uid())
        and p.status in ('draft','returned')
        and a.academic_year=t.academic_year
        and a.is_active and sp.is_active
        and sp.user_id=(select auth.uid())
    )
  );

create table if not exists public.assessment_question_lessons (
  assessment_question_id uuid not null references public.assessment_questions(id) on delete cascade,
  lesson_delivery_id uuid not null references public.lesson_delivery_records(id) on delete restrict,
  created_at timestamptz not null default now(),
  primary key (assessment_question_id, lesson_delivery_id)
);

alter table public.assessment_question_lessons enable row level security;
grant select, insert, delete on public.assessment_question_lessons to authenticated;

create policy assessment_question_lessons_leadership_all
  on public.assessment_question_lessons for all to authenticated
  using (public.has_staff_role(array['proprietor','administrator']))
  with check (public.has_staff_role(array['proprietor','administrator']));

create policy assessment_question_lessons_teacher_read
  on public.assessment_question_lessons for select to authenticated
  using (
    exists (
      select 1
      from public.assessment_questions q
      join public.assessment_packs p on p.id = q.assessment_id
      join public.academic_subject_teacher_assignments a on a.class_subject_id = p.class_subject_id
      join public.staff_profiles sp on sp.id = a.staff_profile_id
      join public.academic_terms t on t.id = p.academic_term_id
      where q.id = assessment_question_lessons.assessment_question_id
        and a.academic_year = t.academic_year
        and a.is_active and sp.is_active
        and sp.user_id = (select auth.uid())
    )
  );

create policy assessment_question_lessons_teacher_insert
  on public.assessment_question_lessons for insert to authenticated
  with check (
    exists (
      select 1
      from public.assessment_questions q
      join public.assessment_packs p on p.id = q.assessment_id
      join public.lesson_delivery_records d on d.id = assessment_question_lessons.lesson_delivery_id
      join public.lesson_plans lp on lp.id = d.lesson_plan_id
      where q.id = assessment_question_lessons.assessment_question_id
        and p.created_by = (select auth.uid())
        and p.status in ('draft','returned')
        and exists (
          select 1
          from public.academic_terms t
          join public.academic_subject_teacher_assignments a on a.class_subject_id=p.class_subject_id
          join public.staff_profiles sp on sp.id=a.staff_profile_id
          where t.id=p.academic_term_id
            and a.academic_year=t.academic_year
            and a.is_active and sp.is_active
            and sp.user_id=(select auth.uid())
        )
        and d.delivery_status in ('taught','partially_taught')
        and lp.academic_term_id = p.academic_term_id
        and lp.class_subject_id = p.class_subject_id
    )
  );

create policy assessment_question_lessons_teacher_delete
  on public.assessment_question_lessons for delete to authenticated
  using (
    exists (
      select 1
      from public.assessment_questions q
      join public.assessment_packs p on p.id = q.assessment_id
      where q.id = assessment_question_lessons.assessment_question_id
        and p.created_by = (select auth.uid())
        and p.status in ('draft','returned')
        and exists (
          select 1
          from public.academic_terms t
          join public.academic_subject_teacher_assignments a on a.class_subject_id=p.class_subject_id
          join public.staff_profiles sp on sp.id=a.staff_profile_id
          where t.id=p.academic_term_id
            and a.academic_year=t.academic_year
            and a.is_active and sp.is_active
            and sp.user_id=(select auth.uid())
        )
    )
  );

-- Explicitly remove inherited PUBLIC/anon table privileges. RLS does not
-- replace SQL grants, and restored Supabase defaults may otherwise expose
-- these tables to API roles before row policies are evaluated.
revoke all on table
  public.lesson_delivery_records,
  public.assessment_packs,
  public.assessment_questions,
  public.assessment_question_lessons
from public, anon;

-- One-transaction import: either the complete assessment pack and all lesson
-- links are saved, or the transaction rolls back without leaving a partial pack.
create or replace function public.create_assessment_pack_from_chatgpt(p_payload jsonb)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_assessment_id uuid;
  v_question_id uuid;
  v_question jsonb;
  v_delivery_id text;
  v_question_number integer := 0;
  v_total_marks numeric := 0;
  v_max_marks numeric;
  v_type text;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;
  if coalesce(jsonb_typeof(p_payload),'') <> 'object'
     or coalesce(jsonb_typeof(p_payload->'questions'),'') <> 'array'
     or coalesce(jsonb_array_length(p_payload->'questions'),0) < 1
     or coalesce(jsonb_array_length(p_payload->'questions'),0) > 150 then
    raise exception 'Assessment pack must contain between 1 and 150 questions';
  end if;

  v_type := p_payload->>'assessment_type';
  v_max_marks := case v_type
    when 'class_test' then 15
    when 'individual_test' then 15
    when 'group_work' then 15
    when 'project_work' then 15
    when 'examination' then 50
    else null
  end;
  if v_max_marks is null then
    raise exception 'Unsupported assessment type';
  end if;
  if not exists (
    select 1
    from public.academic_terms t
    join public.class_subjects cs on cs.id=(p_payload->>'class_subject_id')::uuid
    where t.id=(p_payload->>'academic_term_id')::uuid
      and t.is_current and t.is_active
      and cs.is_active
      and (cs.academic_year is null or cs.academic_year=t.academic_year)
      and (
        nullif(p_payload->>'assessment_date','') is null
        or (nullif(p_payload->>'assessment_date','')::date between t.start_date and t.end_date)
      )
  ) then
    raise exception 'The selected class subject, term or assessment date is invalid';
  end if;

  for v_question in select value from jsonb_array_elements(p_payload->'questions')
  loop
    v_total_marks := v_total_marks + coalesce((v_question->>'marks')::numeric,0);
    -- Coalesce is essential: a missing JSON key yields SQL NULL, and
    -- NULL OR NULL would otherwise bypass this IF condition.
    if coalesce(jsonb_typeof(v_question->'lesson_delivery_ids'),'') <> 'array'
       or coalesce(jsonb_array_length(v_question->'lesson_delivery_ids'),0) = 0 then
      raise exception 'Every question must reference at least one confirmed taught lesson';
    end if;
    v_question_number := v_question_number + 1;
  end loop;
  if v_total_marks <= 0 or v_total_marks > v_max_marks then
    raise exception 'Assessment total must be greater than zero and no more than % marks', v_max_marks;
  end if;

  insert into public.assessment_packs (
    academic_term_id, class_subject_id, assessment_type, title, instructions,
    assessment_date, duration_minutes, status, source_type, created_by
  ) values (
    (p_payload->>'academic_term_id')::uuid,
    (p_payload->>'class_subject_id')::uuid,
    v_type,
    p_payload->>'title',
    nullif(p_payload->>'instructions',''),
    nullif(p_payload->>'assessment_date','')::date,
    nullif(p_payload->>'duration_minutes','')::integer,
    'draft',
    'chatgpt_import',
    auth.uid()
  ) returning id into v_assessment_id;

  for v_question in select value from jsonb_array_elements(p_payload->'questions')
  loop
    insert into public.assessment_questions (
      assessment_id, question_number, question_type, question_text,
      options, correct_answer, marks, marking_guide, image_storage_path, sort_order
    ) values (
      v_assessment_id,
      (v_question->>'number')::integer,
      v_question->>'type',
      v_question->>'question',
      coalesce(v_question->'options','[]'::jsonb),
      v_question->'correct_answer',
      (v_question->>'marks')::numeric,
      nullif(v_question->>'marking_guide',''),
      nullif(v_question->>'image_storage_path',''),
      coalesce((v_question->>'sort_order')::integer,0)
    ) returning id into v_question_id;

    for v_delivery_id in
      select jsonb_array_elements_text(v_question->'lesson_delivery_ids')
    loop
      if not exists (
        select 1
        from public.lesson_delivery_records d
        join public.lesson_plans lp on lp.id=d.lesson_plan_id
        where d.id=v_delivery_id::uuid
          and d.delivery_status in ('taught','partially_taught')
          and lp.academic_term_id=(p_payload->>'academic_term_id')::uuid
          and lp.class_subject_id=(p_payload->>'class_subject_id')::uuid
      ) then
        raise exception 'A question references a lesson that was not taught for this class, subject and term';
      end if;
      insert into public.assessment_question_lessons (
        assessment_question_id, lesson_delivery_id
      ) values (v_question_id, v_delivery_id::uuid);
    end loop;
  end loop;

  return v_assessment_id;
end;
$$;

revoke all on function public.create_assessment_pack_from_chatgpt(jsonb) from public, anon;
grant execute on function public.create_assessment_pack_from_chatgpt(jsonb) to authenticated;

-- Once a taught lesson has been used by an assessment question, its delivery
-- status cannot be downgraded to postponed/not taught and silently invalidate
-- the assessment's curriculum coverage.
create or replace function abla_private.guard_assessment_lesson_delivery()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (
       select 1
       from public.assessment_question_lessons ql
       where ql.lesson_delivery_id=old.id
     ) and (
       new.delivery_status not in ('taught','partially_taught')
       or new.lesson_plan_id is distinct from old.lesson_plan_id
     ) then
    raise exception 'A lesson linked to an assessment cannot be changed to an untaught status or reassigned to another lesson';
  end if;
  return new;
end;
$$;

revoke all on function abla_private.guard_assessment_lesson_delivery() from public, anon, authenticated;
create trigger lesson_delivery_assessment_coverage_guard
before update of delivery_status, lesson_plan_id on public.lesson_delivery_records
for each row execute function abla_private.guard_assessment_lesson_delivery();

