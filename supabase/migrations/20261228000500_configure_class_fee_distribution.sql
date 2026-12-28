create table public.school_class_fee_distribution_settings (
  id boolean primary key default true check (id = true),
  development_percentage numeric(5,2) not null default 25.00 check (development_percentage >= 0 and development_percentage <= 100),
  teachers_percentage numeric(5,2) not null default 75.00 check (teachers_percentage >= 0 and teachers_percentage <= 100),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id),
  constraint school_class_fee_distribution_total_100 check (development_percentage + teachers_percentage = 100.00)
);
insert into public.school_class_fee_distribution_settings (id) values (true) on conflict (id) do nothing;
alter table public.school_class_fee_distribution_settings enable row level security;
create policy "Staff can view Classes Fees distribution settings"
on public.school_class_fee_distribution_settings for select to authenticated
using (public.has_staff_role(array['proprietor','administrator','finance','teacher']));
create policy "Administrators manage Classes Fees distribution settings"
on public.school_class_fee_distribution_settings for all to authenticated
using (public.has_staff_role(array['proprietor','administrator']))
with check (public.has_staff_role(array['proprietor','administrator']));
alter table public.school_class_fee_weekly_batches
  add column development_percentage numeric(5,2) not null default 25.00,
  add column teachers_percentage numeric(5,2) not null default 75.00;
create or replace function public.update_school_class_fee_distribution_settings(
  p_development_percentage numeric,
  p_teachers_percentage numeric
) returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null or not public.has_staff_role(array['proprietor','administrator']) then
    raise exception 'Only the proprietor or an administrator can change Classes Fees distribution settings.';
  end if;
  if p_development_percentage is null or p_teachers_percentage is null
     or p_development_percentage < 0 or p_teachers_percentage < 0
     or p_development_percentage > 100 or p_teachers_percentage > 100
     or round(p_development_percentage,2) + round(p_teachers_percentage,2) <> 100 then
    raise exception 'The Development Fund and teachers percentages must total exactly 100%.';
  end if;
  insert into public.school_class_fee_distribution_settings
    (id,development_percentage,teachers_percentage,updated_at,updated_by)
  values (true,round(p_development_percentage,2),round(p_teachers_percentage,2),now(),auth.uid())
  on conflict (id) do update set
    development_percentage=excluded.development_percentage,
    teachers_percentage=excluded.teachers_percentage,
    updated_at=now(), updated_by=auth.uid();
end;
$$;
revoke all on function public.update_school_class_fee_distribution_settings(numeric,numeric) from public;
grant execute on function public.update_school_class_fee_distribution_settings(numeric,numeric) to authenticated;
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
  select count(*) into v_teacher_count from public.staff_profiles where role='teacher' and is_active=true;
  if v_teacher_count = 0 then raise exception 'No active teachers are available for equal sharing.'; end if;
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
    select id,full_name from public.staff_profiles
    where role='teacher' and is_active=true order by full_name,id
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
