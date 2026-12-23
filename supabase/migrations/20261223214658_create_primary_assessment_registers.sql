create table if not exists public.academic_assessment_configs (
  id uuid primary key default gen_random_uuid(),
  academic_term_id uuid not null references public.academic_terms(id) on delete restrict,
  education_stage text not null default 'primary' check (education_stage = 'primary'),
  sba_raw_max numeric(6,2) not null default 60 check (sba_raw_max = 60),
  sba_weight numeric(5,2) not null default 50 check (sba_weight = 50),
  exam_raw_max numeric(6,2) not null default 100 check (exam_raw_max = 100),
  exam_weight numeric(5,2) not null default 50 check (exam_weight = 50),
  is_active boolean not null default true,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (academic_term_id, education_stage),
  check (sba_weight + exam_weight = 100)
);
create table if not exists public.academic_subject_results (
  id uuid primary key default gen_random_uuid(),
  academic_term_id uuid not null references public.academic_terms(id) on delete restrict,
  student_id uuid not null references public.students(id) on delete restrict,
  class_subject_id uuid not null references public.class_subjects(id) on delete restrict,
  task_1_class_test numeric(5,2) check (task_1_class_test between 0 and 15),
  task_2_individual_test numeric(5,2) check (task_2_individual_test between 0 and 15),
  task_3_group_work numeric(5,2) check (task_3_group_work between 0 and 15),
  task_4_project_work numeric(5,2) check (task_4_project_work between 0 and 15),
  exam_raw_mark numeric(5,2) check (exam_raw_mark between 0 and 100),
  subject_remark_override text check (subject_remark_override is null or length(subject_remark_override) <= 240),
  teacher_comment text check (teacher_comment is null or length(teacher_comment) <= 1200),
  status text not null default 'draft' check (status in ('draft','submitted','returned','approved','published')),
  created_by uuid not null references auth.users(id) on delete restrict,
  approved_by uuid references auth.users(id) on delete set null,
  approved_at timestamptz,
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (academic_term_id, student_id, class_subject_id)
);
alter table public.academic_assessment_configs enable row level security;
alter table public.academic_subject_results enable row level security;
grant select, insert, update, delete on public.academic_assessment_configs to authenticated;
grant select, insert, update, delete on public.academic_subject_results to authenticated;
create policy academic_assessment_configs_staff_read on public.academic_assessment_configs for select to authenticated using (public.has_staff_role(array['proprietor','administrator','teacher']));
create policy academic_assessment_configs_leadership_manage on public.academic_assessment_configs for all to authenticated using (public.has_staff_role(array['proprietor','administrator'])) with check (public.has_staff_role(array['proprietor','administrator']));
create policy academic_subject_results_management_all on public.academic_subject_results for all to authenticated using (public.has_staff_role(array['proprietor','administrator'])) with check (public.has_staff_role(array['proprietor','administrator']));
create policy academic_subject_results_teacher_read on public.academic_subject_results for select to authenticated using (
 exists (select 1 from public.academic_subject_teacher_assignments a join public.staff_profiles sp on sp.id=a.staff_profile_id join public.class_subjects cs on cs.id=academic_subject_results.class_subject_id join public.academic_terms t on t.id=academic_subject_results.academic_term_id where a.class_subject_id=academic_subject_results.class_subject_id and sp.user_id=auth.uid() and sp.is_active and a.is_active and a.academic_year=t.academic_year and cs.class_id=(select s.academic_class_id from public.students s where s.id=academic_subject_results.student_id))
);
create policy academic_subject_results_teacher_insert on public.academic_subject_results for insert to authenticated with check (
 created_by=auth.uid() and status in ('draft','submitted') and exists (select 1 from public.academic_subject_teacher_assignments a join public.staff_profiles sp on sp.id=a.staff_profile_id join public.class_subjects cs on cs.id=academic_subject_results.class_subject_id join public.academic_terms t on t.id=academic_subject_results.academic_term_id join public.students s on s.id=academic_subject_results.student_id where a.class_subject_id=academic_subject_results.class_subject_id and sp.user_id=auth.uid() and sp.is_active and a.is_active and a.academic_year=t.academic_year and cs.class_id=s.academic_class_id and s.enrolment_status='Active')
);
create policy academic_subject_results_teacher_update on public.academic_subject_results for update to authenticated using (
 created_by=auth.uid() and status in ('draft','returned') and exists (select 1 from public.academic_subject_teacher_assignments a join public.staff_profiles sp on sp.id=a.staff_profile_id join public.class_subjects cs on cs.id=academic_subject_results.class_subject_id join public.academic_terms t on t.id=academic_subject_results.academic_term_id join public.students s on s.id=academic_subject_results.student_id where a.class_subject_id=academic_subject_results.class_subject_id and sp.user_id=auth.uid() and sp.is_active and a.is_active and a.academic_year=t.academic_year and cs.class_id=s.academic_class_id)
) with check (created_by=auth.uid() and status in ('draft','submitted') and exists (select 1 from public.academic_subject_teacher_assignments a join public.staff_profiles sp on sp.id=a.staff_profile_id join public.class_subjects cs on cs.id=academic_subject_results.class_subject_id join public.academic_terms t on t.id=academic_subject_results.academic_term_id join public.students s on s.id=academic_subject_results.student_id where a.class_subject_id=academic_subject_results.class_subject_id and sp.user_id=auth.uid() and sp.is_active and a.is_active and a.academic_year=t.academic_year and cs.class_id=s.academic_class_id));
insert into public.academic_assessment_configs (academic_term_id,education_stage) select id,'primary' from public.academic_terms where is_current=true on conflict (academic_term_id,education_stage) do nothing;
