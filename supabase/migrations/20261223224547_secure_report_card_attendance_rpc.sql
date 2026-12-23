create or replace function abla_private.staff_report_card_attendance_summary_v1(
  p_student_id uuid,
  p_academic_term_id uuid
)
returns table (
  days_present integer,
  total_school_days integer,
  days_recorded integer,
  attendance_register_complete boolean
)
language plpgsql stable security definer set search_path = ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_total integer;
  v_recorded integer;
  v_present integer;
begin
  if v_actor is null or not exists (
    select 1 from public.staff_profiles sp
    where sp.user_id = v_actor and sp.is_active = true
      and sp.role in ('proprietor', 'administrator')
  ) then
    raise exception 'Active proprietor or administrator access is required.' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.students s
    where s.id = p_student_id and s.enrolment_status = 'Active'
  ) then
    raise exception 'The selected pupil is not active.' using errcode = '22023';
  end if;
  if not exists (select 1 from public.academic_terms t where t.id = p_academic_term_id) then
    raise exception 'The selected academic term was not found.' using errcode = '22023';
  end if;

  select count(*)::integer into v_total
  from public.school_calendar_days d
  where d.academic_term_id = p_academic_term_id and d.planned_instructional = true;

  select
    count(distinct d.id) filter (where ar.id is not null)::integer,
    count(distinct d.id) filter (
      where coalesce(ar.classroom_status, ar.attendance_status) in ('present', 'late')
    )::integer
  into v_recorded, v_present
  from public.school_calendar_days d
  left join abla_private.attendance_records ar
    on ar.calendar_day_id = d.id and ar.student_id = p_student_id
  where d.academic_term_id = p_academic_term_id and d.planned_instructional = true;

  return query select coalesce(v_present,0),coalesce(v_total,0),coalesce(v_recorded,0),
    coalesce(v_recorded,0)>=coalesce(v_total,0);
end;
$function$;

revoke all on function abla_private.staff_report_card_attendance_summary_v1(uuid,uuid) from public;
revoke all on function abla_private.staff_report_card_attendance_summary_v1(uuid,uuid) from anon;
revoke all on function abla_private.staff_report_card_attendance_summary_v1(uuid,uuid) from authenticated;
grant usage on schema abla_private to authenticated;
grant execute on function abla_private.staff_report_card_attendance_summary_v1(uuid,uuid) to authenticated;

create or replace function public.staff_report_card_attendance_summary_v1(
  p_student_id uuid,
  p_academic_term_id uuid
)
returns table (
  days_present integer,
  total_school_days integer,
  days_recorded integer,
  attendance_register_complete boolean
)
language sql stable security invoker set search_path = ''
as $function$
  select * from abla_private.staff_report_card_attendance_summary_v1(p_student_id,p_academic_term_id);
$function$;

revoke all on function public.staff_report_card_attendance_summary_v1(uuid,uuid) from public;
revoke all on function public.staff_report_card_attendance_summary_v1(uuid,uuid) from anon;
revoke all on function public.staff_report_card_attendance_summary_v1(uuid,uuid) from authenticated;
grant execute on function public.staff_report_card_attendance_summary_v1(uuid,uuid) to authenticated;
