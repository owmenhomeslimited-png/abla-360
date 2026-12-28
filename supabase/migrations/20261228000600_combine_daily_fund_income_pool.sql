-- Move daily fund allocation from source-by-source rules to one combined income pool.
-- Development Levy remains a direct 100% transfer; Classes Fees are handled by the weekly settlement workflow.

alter table public.school_fund_allocation_rules
  drop constraint if exists school_fund_allocation_rules_source_key_check;
alter table public.school_fund_allocation_rules
  add constraint school_fund_allocation_rules_source_key_check
  check (source_key in ('canteen','school_fees','other_income','combined_income'));

alter table public.school_fund_daily_sources
  drop constraint if exists school_fund_daily_sources_source_key_check;
alter table public.school_fund_daily_sources
  add constraint school_fund_daily_sources_source_key_check
  check (source_key in ('development_levy','canteen','school_fees','other_income','combined_income'));

alter table public.school_fund_daily_allocations
  drop constraint if exists school_fund_daily_allocations_source_key_check;
alter table public.school_fund_daily_allocations
  add constraint school_fund_daily_allocations_source_key_check
  check (source_key in ('development_levy','canteen','school_fees','other_income','combined_income'));

create or replace function public.validate_school_fund_allocation_rule()
returns trigger language plpgsql set search_path = '' as $$
begin
  if not exists (select 1 from public.school_funds where id = new.fund_id) then
    raise exception 'The selected school fund does not exist.';
  end if;
  if new.source_key <> 'combined_income' then
    raise exception 'Daily fund rules must use the combined daily income pool. Development Levy and Classes Fees are handled separately.';
  end if;
  return new;
end;
$$;

create or replace function public.post_school_fund_daily_allocations(
  p_allocation_date date,
  p_source_amounts jsonb
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_batch_id uuid;
  v_rule record;
  v_fund_id uuid;
  v_levy numeric(14,2);
  v_pool numeric(14,2);
  v_allocated_total numeric(14,2);
  v_amount numeric(14,2);
begin
  if auth.uid() is null or not public.has_staff_role(array['proprietor','administrator','finance']) then
    raise exception 'You are not authorised to post daily fund allocations.';
  end if;
  if p_allocation_date is null or p_source_amounts is null or jsonb_typeof(p_source_amounts) <> 'object' then
    raise exception 'A date and daily income amounts are required.';
  end if;
  if exists (
    select 1 from jsonb_each_text(p_source_amounts) j
    where j.key not in ('development_levy','combined_income')
       or j.value !~ '^([0-9]+)(\.[0-9]{1,2})?$'
       or j.value::numeric < 0
  ) then
    raise exception 'Enter valid non-negative amounts (up to two decimal places).';
  end if;
  if (select count(*) from jsonb_object_keys(p_source_amounts)) <> 2 then
    raise exception 'Enter both Development Levy and the combined daily income pool, including zero where applicable.';
  end if;

  v_levy := (p_source_amounts->>'development_levy')::numeric(14,2);
  v_pool := (p_source_amounts->>'combined_income')::numeric(14,2);

  insert into public.school_fund_daily_batches(allocation_date, created_by)
  values (p_allocation_date, auth.uid())
  returning id into v_batch_id;

  insert into public.school_fund_daily_sources(batch_id, source_key, collected_amount)
  values (v_batch_id, 'development_levy', v_levy),
         (v_batch_id, 'combined_income', v_pool);

  if v_levy > 0 then
    select id into v_fund_id from public.school_funds
    where fund_key='development' and is_active=true;
    if v_fund_id is null then
      raise exception 'Configure and activate the Development Fund before posting Development Levy.';
    end if;
    insert into public.school_fund_daily_allocations
      (batch_id,fund_id,source_key,allocation_method,source_amount,allocation_value,allocated_amount)
    values (v_batch_id,v_fund_id,'development_levy','direct',v_levy,100,v_levy);
  end if;

  select coalesce(sum(case
    when r.allocation_method='fixed_amount' then r.allocation_value
    else round(v_pool*r.allocation_value/100,2)
  end),0)
  into v_allocated_total
  from public.school_fund_allocation_rules r
  join public.school_funds f on f.id=r.fund_id
  where r.source_key='combined_income' and r.is_active=true and f.is_active=true;

  if v_allocated_total > v_pool then
    raise exception 'Configured fund allocations exceed the combined daily income pool on %.',p_allocation_date;
  end if;

  for v_rule in
    select r.fund_id,r.allocation_method,r.allocation_value
    from public.school_fund_allocation_rules r
    join public.school_funds f on f.id=r.fund_id
    where r.source_key='combined_income' and r.is_active=true and f.is_active=true
    order by f.fund_key
  loop
    v_amount := case when v_rule.allocation_method='fixed_amount'
      then v_rule.allocation_value else round(v_pool*v_rule.allocation_value/100,2) end;
    if v_amount > 0 then
      insert into public.school_fund_daily_allocations
        (batch_id,fund_id,source_key,allocation_method,source_amount,allocation_value,allocated_amount)
      values (v_batch_id,v_rule.fund_id,'combined_income',v_rule.allocation_method,v_pool,v_rule.allocation_value,v_amount);
    end if;
  end loop;
  return v_batch_id;
end;
$$;

revoke all on function public.post_school_fund_daily_allocations(date,jsonb) from public, anon;
grant execute on function public.post_school_fund_daily_allocations(date,jsonb) to authenticated;
