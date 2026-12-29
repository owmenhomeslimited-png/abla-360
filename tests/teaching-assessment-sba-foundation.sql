-- Read-only catalog assertions for the teaching / assessment foundation.
-- Run only after the matching migration has been applied to an isolated test DB.

do $$
declare
  required_table text;
  required_policy text;
begin
  foreach required_table in array array[
    'lesson_delivery_records',
    'assessment_packs',
    'assessment_questions',
    'assessment_question_lessons'
  ] loop
    if to_regclass('public.' || required_table) is null then
      raise exception 'Missing required table: %', required_table;
    end if;
    if not exists (
      select 1 from pg_class c
      join pg_namespace n on n.oid=c.relnamespace
      where n.nspname='public' and c.relname=required_table and c.relrowsecurity
    ) then
      raise exception 'RLS is not enabled on public.%', required_table;
    end if;
  end loop;

  foreach required_policy in array array[
    'lesson_delivery_records_leadership_all',
    'lesson_delivery_records_teacher_read',
    'lesson_delivery_records_teacher_insert',
    'lesson_delivery_records_teacher_update',
    'assessment_packs_leadership_all',
    'assessment_packs_teacher_read',
    'assessment_packs_teacher_insert',
    'assessment_packs_teacher_update',
    'assessment_questions_leadership_all',
    'assessment_questions_teacher_read',
    'assessment_questions_teacher_insert',
    'assessment_questions_teacher_update',
    'assessment_questions_teacher_delete',
    'assessment_question_lessons_leadership_all',
    'assessment_question_lessons_teacher_read',
    'assessment_question_lessons_teacher_insert',
    'assessment_question_lessons_teacher_delete'
  ] loop
    if not exists (
      select 1 from pg_policies
      where schemaname='public' and policyname=required_policy
    ) then
      raise exception 'Missing required RLS policy: %', required_policy;
    end if;
  end loop;

  if not exists (
    select 1 from pg_constraint
    where conrelid='public.lesson_delivery_records'::regclass
      and conname='lesson_delivery_records_lesson_plan_id_key'
  ) then
    raise exception 'Lesson delivery must be unique per lesson plan';
  end if;

  if not exists (
    select 1 from pg_constraint
    where conrelid='public.assessment_questions'::regclass
      and conname='assessment_questions_assessment_id_question_number_key'
  ) then
    raise exception 'Question numbering must be unique within an assessment';
  end if;

  if not exists (
    select 1 from pg_constraint
    where conrelid='public.assessment_question_lessons'::regclass
      and contype='p'
  ) then
    raise exception 'Question-to-delivered-lesson links must be unique';
  end if;


  if not exists (
    select 1 from pg_proc p
    join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public'
      and p.proname='create_assessment_pack_from_chatgpt'
      and p.prosecdef is false
  ) then
    raise exception 'Assessment import RPC must exist and run as SECURITY INVOKER';
  end if;


  if not exists (
    select 1 from pg_trigger
    where tgrelid='public.lesson_delivery_records'::regclass
      and tgname='lesson_delivery_assessment_coverage_guard'
      and not tgisinternal
  ) then
    raise exception 'Linked lesson delivery downgrade guard trigger is missing';
  end if;

  if not exists (
    select 1 from pg_trigger
    where tgrelid='public.lesson_delivery_records'::regclass
      and tgname='lesson_delivery_assessment_coverage_guard'
      and pg_get_triggerdef(oid) ilike '%lesson_plan_id%'
  ) then
    raise exception 'Linked lesson source reassignment must also be blocked';
  end if;

  if not exists (
    select 1 from pg_proc p
    join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public'
      and p.proname='create_assessment_pack_from_chatgpt'
      and pg_get_functiondef(p.oid) ilike '%coalesce(jsonb_typeof(v_question->''lesson_delivery_ids''),'''')%'
  ) then
    raise exception 'Assessment import must reject missing lesson_delivery_ids JSON fields';
  end if;

  if has_function_privilege('authenticated','abla_private.guard_assessment_lesson_delivery()','execute')
     or has_function_privilege('anon','abla_private.guard_assessment_lesson_delivery()','execute') then
    raise exception 'Internal lesson delivery trigger function must not be directly executable by API roles';
  end if;

  if has_function_privilege('anon','public.create_assessment_pack_from_chatgpt(jsonb)','execute')
     or not has_function_privilege('authenticated','public.create_assessment_pack_from_chatgpt(jsonb)','execute') then
    raise exception 'Assessment import RPC execute grants are not restricted to authenticated users';
  end if;

  if has_table_privilege('anon','public.assessment_packs','select')
     or has_table_privilege('anon','public.assessment_questions','select')
     or has_table_privilege('anon','public.lesson_delivery_records','select') then
    raise exception 'Anonymous access must not be granted to assessment records';
  end if;
end $$;

select 'PASS: teaching and assessment schema security/structure assertions' as result;
