create table if not exists public.academic_report_card_details (
  id uuid primary key default gen_random_uuid(),
  academic_term_id uuid not null references public.academic_terms(id) on delete restrict,
  academic_class_id uuid not null references public.academic_classes(id) on delete restrict,
  student_id uuid not null references public.students(id) on delete restrict,
  days_present integer,
  total_school_days integer,
  class_teacher_comment text not null default '',
  promotion_outcome text not null default 'Not yet decided',
  created_by uuid not null default auth.uid(),
  updated_by uuid not null default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint academic_report_card_details_unique unique (academic_term_id, student_id),
  constraint academic_report_card_days_nonnegative check (
    (days_present is null or days_present >= 0) and
    (total_school_days is null or total_school_days >= 0) and
    (days_present is null or total_school_days is null or
      (total_school_days > 0 and days_present <= total_school_days))
  ),
  constraint academic_report_card_comment_length check (char_length(class_teacher_comment) <= 1200),
  constraint academic_report_card_promotion_allowed check (
    promotion_outcome in ('Not yet decided','Promoted','Promoted with support','Repeat class','Pending review')
  )
);

create index if not exists academic_report_card_details_class_term_idx
  on public.academic_report_card_details (academic_term_id, academic_class_id);

alter table public.academic_report_card_details enable row level security;

drop policy if exists academic_report_card_details_management_select on public.academic_report_card_details;
create policy academic_report_card_details_management_select
  on public.academic_report_card_details for select to authenticated
  using (public.has_staff_role(array['proprietor','administrator']::text[]));

drop policy if exists academic_report_card_details_management_insert on public.academic_report_card_details;
create policy academic_report_card_details_management_insert
  on public.academic_report_card_details for insert to authenticated
  with check (
    public.has_staff_role(array['proprietor','administrator']::text[])
    and created_by = (select auth.uid())
    and updated_by = (select auth.uid())
  );

drop policy if exists academic_report_card_details_management_update on public.academic_report_card_details;
create policy academic_report_card_details_management_update
  on public.academic_report_card_details for update to authenticated
  using (public.has_staff_role(array['proprietor','administrator']::text[]))
  with check (
    public.has_staff_role(array['proprietor','administrator']::text[])
    and updated_by = (select auth.uid())
  );

grant select, insert, update on public.academic_report_card_details to authenticated;
