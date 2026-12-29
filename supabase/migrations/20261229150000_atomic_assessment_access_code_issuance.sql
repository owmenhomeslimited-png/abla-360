-- Replace all pupil access codes atomically. A failed issuance leaves the
-- previous valid codes untouched; readable codes are returned only by the Edge Function.
create or replace function public.issue_assessment_access_codes(
  p_assessment_id uuid,
  p_created_by uuid,
  p_codes jsonb
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_pack public.assessment_packs%rowtype;
  v_class_id uuid;
  v_active_count integer;
  v_input_count integer;
  v_inserted integer;
begin
  if coalesce(auth.role(),'') <> 'service_role' then
    raise exception 'Service role required';
  end if;
  if p_assessment_id is null or p_created_by is null
     or jsonb_typeof(p_codes) <> 'array'
     or jsonb_array_length(p_codes) < 1
     or jsonb_array_length(p_codes) > 2000 then
    raise exception 'Invalid assessment access-code batch';
  end if;

  select * into v_pack
  from public.assessment_packs
  where id=p_assessment_id
  for update;
  if not found or v_pack.status not in ('scheduled','open')
     or v_pack.closes_at is null or v_pack.closes_at <= now()
     or v_pack.opens_at is null or v_pack.closes_at <= v_pack.opens_at then
    raise exception 'Assessment is not eligible for access-code issuance';
  end if;

  select cs.class_id into v_class_id
  from public.class_subjects cs
  where cs.id=v_pack.class_subject_id;
  if v_class_id is null then
    raise exception 'Assessment class could not be verified';
  end if;

  if not exists (
    select 1 from public.assessment_questions q
    where q.assessment_id=p_assessment_id
  ) or exists (
    select 1 from public.assessment_questions q
    where q.assessment_id=p_assessment_id and q.question_type='image_based'
  ) then
    raise exception 'Assessment questions are not eligible for online access codes';
  end if;

  if exists (
    select 1
    from jsonb_to_recordset(p_codes) as x(student_id uuid,code_hash text)
    where x.student_id is null or x.code_hash is null or x.code_hash !~ '^[0-9a-f]{64}
  ) then
    raise exception 'Invalid pupil or access-code hash';
  end if;

  select count(*),count(distinct x.student_id)
  into v_input_count,v_inserted
  from jsonb_to_recordset(p_codes) as x(student_id uuid,code_hash text);
  if v_input_count <> v_inserted then
    raise exception 'Duplicate pupil in access-code batch';
  end if;

  select count(*) into v_active_count
  from public.students s
  where s.academic_class_id=v_class_id and s.enrolment_status='Active';
  if v_active_count <> v_input_count
     or exists (
       select 1
       from public.students s
       where s.academic_class_id=v_class_id and s.enrolment_status='Active'
         and not exists (
           select 1 from jsonb_to_recordset(p_codes) as x(student_id uuid,code_hash text)
           where x.student_id=s.id
         )
     )
     or exists (
       select 1
       from jsonb_to_recordset(p_codes) as x(student_id uuid,code_hash text)
       where not exists (
         select 1 from public.students s
         where s.id=x.student_id and s.academic_class_id=v_class_id and s.enrolment_status='Active'
       )
     ) then
    raise exception 'Access-code batch must contain every active pupil in the assessment class';
  end if;

  update public.assessment_student_access_codes
  set revoked_at=now()
  where assessment_id=p_assessment_id and revoked_at is null;

  insert into public.assessment_student_access_codes(
    assessment_id,student_id,code_hash,expires_at,created_by
  )
  select p_assessment_id,x.student_id,x.code_hash,v_pack.closes_at,p_created_by
  from jsonb_to_recordset(p_codes) as x(student_id uuid,code_hash text);

  get diagnostics v_inserted = row_count;
  if v_inserted <> v_input_count then
    raise exception 'Access-code batch was not completely inserted';
  end if;
  return v_inserted;
end;
$$;

revoke all on function public.issue_assessment_access_codes(uuid,uuid,jsonb) from public, anon, authenticated;
grant execute on function public.issue_assessment_access_codes(uuid,uuid,jsonb) to service_role;

  ) then
    raise exception 'Invalid pupil or access-code hash';
  end if;

  select count(*),count(distinct x.student_id)
  into v_input_count,v_inserted
  from jsonb_to_recordset(p_codes) as x(student_id uuid,code_hash text);
  if v_input_count <> v_inserted then
    raise exception 'Duplicate pupil in access-code batch';
  end if;

  select count(*) into v_active_count
  from public.students s
  where s.academic_class_id=v_class_id and s.enrolment_status='Active';
  if v_active_count <> v_input_count
     or exists (
       select 1
       from public.students s
       where s.academic_class_id=v_class_id and s.enrolment_status='Active'
         and not exists (
           select 1 from jsonb_to_recordset(p_codes) as x(student_id uuid,code_hash text)
           where x.student_id=s.id
         )
     )
     or exists (
       select 1
       from jsonb_to_recordset(p_codes) as x(student_id uuid,code_hash text)
       where not exists (
         select 1 from public.students s
         where s.id=x.student_id and s.academic_class_id=v_class_id and s.enrolment_status='Active'
       )
     ) then
    raise exception 'Access-code batch must contain every active pupil in the assessment class';
  end if;

  update public.assessment_student_access_codes
  set revoked_at=now()
  where assessment_id=p_assessment_id and revoked_at is null;

  insert into public.assessment_student_access_codes(
    assessment_id,student_id,code_hash,expires_at,created_by
  )
  select p_assessment_id,x.student_id,x.code_hash,v_pack.closes_at,p_created_by
  from jsonb_to_recordset(p_codes) as x(student_id uuid,code_hash text);

  get diagnostics v_inserted = row_count;
  if v_inserted <> v_input_count then
    raise exception 'Access-code batch was not completely inserted';
  end if;
  return v_inserted;
end;
$$;

revoke all on function public.issue_assessment_access_codes(uuid,uuid,jsonb) from public, anon, authenticated;
grant execute on function public.issue_assessment_access_codes(uuid,uuid,jsonb) to service_role;
