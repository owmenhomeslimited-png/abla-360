create table public.school_class_fee_teacher_eligibility (
  id uuid primary key default gen_random_uuid(),
  staff_profile_id uuid not null references public.staff_profiles(id),
  effective_from date not null,
  effective_until date,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users(id),
  constraint class_fee_teacher_eligibility_dates check (effective_until is null or effective_until >= effective_from)
);
create index school_class_fee_teacher_eligibility_lookup
  on public.school_class_fee_teacher_eligibility(staff_profile_id,effective_from,effective_until);
alter table public.school_class_fee_teacher_eligibility enable row level security;
create policy "Staff can view Classes Fees teacher eligibility"
on public.school_class_fee_teacher_eligibility for select to authenticated
using (public.has_staff_role(array['proprietor','administrator','finance','teacher']));
insert into public.school_class_fee_teacher_eligibility(staff_profile_id,effective_from,created_by)
select id,current_date,auth.uid()
from public.staff_profiles
where is_active=true
  and not exists (
    select 1 from public.school_class_fee_teacher_eligibility e
    where e.staff_profile_id=staff_profiles.id and e.effective_until is null
  );

create or replace function public.add_school_class_fee_teacher_eligibility(
  p_staff_profile_id uuid,
  p_effective_from date,
  p_effective_until date default null
) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare v_id uuid;
begin
  if auth.uid() is null or not public.has_staff_role(array['proprietor','administrator']) then
    raise exception 'Only the proprietor or an administrator can manage Classes Fees teacher eligibility.';
  end if;
  if p_staff_profile_id is null or p_effective_from is null or (p_effective_until is not null and p_effective_until < p_effective_from) then
    raise exception 'Enter a valid staff member and eligibility date range.';
  end if;
  if not exists(select 1 from public.staff_profiles where id=p_staff_profile_id and is_active=true) then
    raise exception 'Select an active staff profile.';
  end if;
  if exists (
    select 1 from public.school_class_fee_teacher_eligibility e
    where e.staff_profile_id=p_staff_profile_id
      and daterange(e.effective_from,coalesce(e.effective_until,'infinity'::date),'[]')
          && daterange(p_effective_from,coalesce(p_effective_until,'infinity'::date),'[]')
  ) then
    raise exception 'This staff member already has an overlapping eligibility period.';
  end if;
  insert into public.school_class_fee_teacher_eligibility(staff_profile_id,effective_from,effective_until,created_by)
  values(p_staff_profile_id,p_effective_from,p_effective_until,auth.uid())
  returning id into v_id;
  return v_id;
end;
$$;
revoke all on function public.add_school_class_fee_teacher_eligibility(uuid,date,date) from public;
grant execute on function public.add_school_class_fee_teacher_eligibility(uuid,date,date) to authenticated;

create or replace function public.close_school_class_fee_teacher_eligibility(
  p_eligibility_id uuid,
  p_effective_until date
) returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null or not public.has_staff_role(array['proprietor','administrator']) then
    raise exception 'Only the proprietor or an administrator can manage Classes Fees teacher eligibility.';
  end if;
  if p_effective_until is null then raise exception 'Choose an end date.'; end if;
  update public.school_class_fee_teacher_eligibility
  set effective_until=p_effective_until
  where id=p_eligibility_id and effective_until is null and p_effective_until >= effective_from;
  if not found then raise exception 'Eligibility record not found, already closed, or end date is before its start date.'; end if;
end;
$$;
revoke all on function public.close_school_class_fee_teacher_eligibility(uuid,date) from public;
grant execute on function public.close_school_class_fee_teacher_eligibility(uuid,date) to authenticated;

create or replace function public.post_school_class_fee_weekly_settlement(p_week_ending_date date, p_collected_amount numeric)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  v_batch_id uuid;
  v_fund_id uuid;
  v_teacher_count integer;
  v_development_percentage numeric(5,2);
  v_teachers_percentage numeric(5,2);
  v_development_amount numeric(14,2);
  v_teachers_amount numeric(14,2);
  v_base_share numeric(14,2);
  v_remainder_cents integer;
  v_teacher record;
  v_index integer := 0;
begin
  if auth.uid() is null or not public.has_staff_role(array['proprietor','administrator','finance']) then
    raise exception 'You are not authorised to post Classes Fees settlements.';
  end if;
  if p_week_ending_date is null or extract(isodow from p_week_ending_date) <> 5 then
    raise exception 'Choose a Friday as the week-ending date.';
  end if;
  if p_collected_amount is null or p_collected_amount < 0 or round(p_collected_amount,2) <> p_collected_amount then
    raise exception 'Enter a valid non-negative Classes Fees total to two decimal places.';
  end if;
  select development_percentage, teachers_percentage
    into v_development_percentage, v_teachers_percentage
  from public.school_class_fee_distribution_settings where id=true;
  if v_development_percentage is null or v_teachers_percentage is null
     or v_development_percentage + v_teachers_percentage <> 100 then
    raise exception 'Configure valid Classes Fees distribution percentages before settlement.';
  end if;
  select id into v_fund_id from public.school_funds
  where fund_key='development' and is_active=true;
  if v_fund_id is null then
    raise exception 'Configure and activate the Development Fund before posting a Classes Fees settlement.';
  end if;
  select count(*) into v_teacher_count
  from public.school_class_fee_teacher_eligibility e
  join public.staff_profiles s on s.id=e.staff_profile_id
  where s.is_active=true and e.effective_from <= p_week_ending_date
    and (e.effective_until is null or e.effective_until >= p_week_ending_date);
  if v_teacher_count = 0 then raise exception 'No eligible Classes Fees sharing teachers are active for this Friday.'; end if;
  v_development_amount := round(p_collected_amount * v_development_percentage / 100, 2);
  v_teachers_amount := p_collected_amount - v_development_amount;
  v_base_share := trunc((v_teachers_amount * 100) / v_teacher_count) / 100;
  v_remainder_cents := round(v_teachers_amount * 100)::integer - (v_base_share * 100)::integer * v_teacher_count;
  insert into public.school_class_fee_weekly_batches
    (week_start_date,week_ending_date,collected_amount,development_fund_id,development_amount,teachers_amount,teacher_count,created_by,development_percentage,teachers_percentage)
  values
    (p_week_ending_date - 4,p_week_ending_date,p_collected_amount,v_fund_id,v_development_amount,v_teachers_amount,v_teacher_count,auth.uid(),v_development_percentage,v_teachers_percentage)
  returning id into v_batch_id;
  for v_teacher in
    select s.id,s.full_name
    from public.school_class_fee_teacher_eligibility e
    join public.staff_profiles s on s.id=e.staff_profile_id
    where s.is_active=true and e.effective_from <= p_week_ending_date
      and (e.effective_until is null or e.effective_until >= p_week_ending_date)
    order by s.full_name,s.id
  loop
    v_index := v_index + 1;
    insert into public.school_class_fee_teacher_shares
      (batch_id,staff_profile_id,teacher_name_snapshot,share_amount)
    values
      (v_batch_id,v_teacher.id,v_teacher.full_name,
       v_base_share + case when v_index <= v_remainder_cents then 0.01 else 0 end);
  end loop;
  return v_batch_id;
end;
$$;
