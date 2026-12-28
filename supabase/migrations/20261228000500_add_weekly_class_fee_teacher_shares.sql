-- Weekly Classes Fees: 25% to Development Fund, 75% shared equally by active teachers.
create table public.school_class_fee_weekly_batches (
  id uuid primary key default gen_random_uuid(),
  week_start_date date not null,
  week_ending_date date not null unique,
  collected_amount numeric(14,2) not null check (collected_amount >= 0),
  development_fund_id uuid not null references public.school_funds(id) on delete restrict,
  development_amount numeric(14,2) not null check (development_amount >= 0),
  teachers_amount numeric(14,2) not null check (teachers_amount >= 0),
  teacher_count integer not null check (teacher_count > 0),
  status text not null default 'posted' check (status = 'posted'),
  created_by uuid not null default auth.uid(),
  created_at timestamptz not null default now(),
  constraint class_fee_week_is_monday_to_friday check (
    week_ending_date = week_start_date + 4
    and extract(isodow from week_ending_date) = 5
  ),
  constraint class_fee_split_matches_total check (
    development_amount + teachers_amount = collected_amount
  )
);

create table public.school_class_fee_teacher_shares (
  id uuid primary key default gen_random_uuid(),
  batch_id uuid not null references public.school_class_fee_weekly_batches(id) on delete restrict,
  staff_profile_id uuid not null references public.staff_profiles(id) on delete restrict,
  teacher_name_snapshot text not null,
  share_amount numeric(14,2) not null check (share_amount >= 0),
  payout_status text not null default 'pending' check (payout_status in ('pending','paid')),
  paid_at timestamptz,
  paid_by uuid references auth.users(id),
  payment_reference text,
  created_at timestamptz not null default now(),
  unique (batch_id, staff_profile_id),
  constraint class_fee_paid_fields_consistent check (
    (payout_status = 'pending' and paid_at is null and paid_by is null)
    or (payout_status = 'paid' and paid_at is not null and paid_by is not null)
  )
);

alter table public.school_class_fee_weekly_batches enable row level security;
alter table public.school_class_fee_teacher_shares enable row level security;

create policy school_class_fee_batches_read on public.school_class_fee_weekly_batches
for select to authenticated using (public.has_staff_role(array['proprietor','administrator','finance']));
create policy school_class_fee_shares_read on public.school_class_fee_teacher_shares
for select to authenticated using (public.has_staff_role(array['proprietor','administrator','finance']));

grant select on public.school_class_fee_weekly_batches, public.school_class_fee_teacher_shares to authenticated;

create or replace function public.post_school_class_fee_weekly_settlement(
  p_week_ending_date date,
  p_collected_amount numeric
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_batch_id uuid;
  v_fund_id uuid;
  v_teacher_count integer;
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

  select id into v_fund_id from public.school_funds
  where fund_key='development' and is_active=true;
  if v_fund_id is null then
    raise exception 'Configure and activate the Development Fund before posting a Classes Fees settlement.';
  end if;

  select count(*) into v_teacher_count
  from public.staff_profiles where role='teacher' and is_active=true;
  if v_teacher_count = 0 then
    raise exception 'No active teachers are available for equal sharing.';
  end if;

  v_development_amount := round(p_collected_amount * 0.25, 2);
  v_teachers_amount := p_collected_amount - v_development_amount;
  v_base_share := trunc((v_teachers_amount * 100) / v_teacher_count) / 100;
  v_remainder_cents := round(v_teachers_amount * 100)::integer - (v_base_share * 100)::integer * v_teacher_count;

  insert into public.school_class_fee_weekly_batches
    (week_start_date, week_ending_date, collected_amount, development_fund_id,
     development_amount, teachers_amount, teacher_count, created_by)
  values
    (p_week_ending_date - 4, p_week_ending_date, p_collected_amount, v_fund_id,
     v_development_amount, v_teachers_amount, v_teacher_count, auth.uid())
  returning id into v_batch_id;

  for v_teacher in
    select id, full_name from public.staff_profiles
    where role='teacher' and is_active=true
    order by full_name, id
  loop
    v_index := v_index + 1;
    insert into public.school_class_fee_teacher_shares
      (batch_id, staff_profile_id, teacher_name_snapshot, share_amount)
    values
      (v_batch_id, v_teacher.id, v_teacher.full_name,
       v_base_share + case when v_index <= v_remainder_cents then 0.01 else 0 end);
  end loop;

  return v_batch_id;
end;
$$;

create or replace function public.mark_school_class_fee_teacher_share_paid(
  p_share_id uuid,
  p_payment_reference text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.has_staff_role(array['proprietor','administrator','finance']) then
    raise exception 'You are not authorised to record teacher share payments.';
  end if;
  update public.school_class_fee_teacher_shares
  set payout_status='paid', paid_at=now(), paid_by=auth.uid(),
      payment_reference=nullif(trim(p_payment_reference),'')
  where id=p_share_id and payout_status='pending';
  if not found then
    raise exception 'The teacher share was not found or has already been marked as paid.';
  end if;
end;
$$;

revoke all on function public.post_school_class_fee_weekly_settlement(date,numeric) from public, anon;
revoke all on function public.mark_school_class_fee_teacher_share_paid(uuid,text) from public, anon;
grant execute on function public.post_school_class_fee_weekly_settlement(date,numeric) to authenticated;
grant execute on function public.mark_school_class_fee_teacher_share_paid(uuid,text) to authenticated;
