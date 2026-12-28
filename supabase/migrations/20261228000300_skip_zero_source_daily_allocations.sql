-- Skip fixed allocations on days when the corresponding income source collected nothing.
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
  v_source record;
  v_rule record;
  v_fund_id uuid;
  v_source_amount numeric(14,2);
  v_allocated_total numeric(14,2);
  v_amount numeric(14,2);
begin
  if auth.uid() is null or not public.has_staff_role(array['proprietor','administrator','finance']) then
    raise exception 'You are not authorised to post daily fund allocations.';
  end if;
  if p_allocation_date is null or p_source_amounts is null or jsonb_typeof(p_source_amounts) <> 'object' then
    raise exception 'A date and source amounts are required.';
  end if;
  if exists (
    select 1 from jsonb_each_text(p_source_amounts) j
    where j.key not in ('development_levy','canteen','school_fees','other_income')
       or j.value !~ '^([0-9]+)(\.[0-9]{1,2})?$'
       or j.value::numeric < 0
  ) then
    raise exception 'Enter valid non-negative source amounts (up to two decimal places).';
  end if;
  if (select count(*) from jsonb_object_keys(p_source_amounts)) <> 4 then
    raise exception 'Enter all four daily source totals, including zero where nothing was collected.';
  end if;

  insert into public.school_fund_daily_batches(allocation_date, created_by)
  values (p_allocation_date, auth.uid())
  returning id into v_batch_id;

  for v_source in
    select key as source_key, value::numeric(14,2) as collected_amount
    from jsonb_each_text(p_source_amounts)
    order by key
  loop
    v_source_amount := v_source.collected_amount;
    insert into public.school_fund_daily_sources(batch_id, source_key, collected_amount)
    values (v_batch_id, v_source.source_key, v_source_amount);

    if v_source.source_key = 'development_levy' then
      select id into v_fund_id from public.school_funds
      where fund_key = 'development' and is_active = true;
      if v_fund_id is null and v_source_amount > 0 then
        raise exception 'Configure and activate the Development Fund before posting Development Levy.';
      end if;
      if v_fund_id is not null and v_source_amount > 0 then
        insert into public.school_fund_daily_allocations
          (batch_id, fund_id, source_key, allocation_method, source_amount, allocation_value, allocated_amount)
        values (v_batch_id, v_fund_id, 'development_levy', 'direct', v_source_amount, 100, v_source_amount);
      end if;
    elsif v_source_amount > 0 then
      select coalesce(sum(
               case when r.allocation_method = 'fixed_amount'
                 then r.allocation_value
                 else round(v_source_amount * r.allocation_value / 100, 2)
               end
             ), 0)
      into v_allocated_total
      from public.school_fund_allocation_rules r
      join public.school_funds f on f.id = r.fund_id
      where r.source_key = v_source.source_key and r.is_active = true and f.is_active = true;
      if v_allocated_total > v_source_amount then
        raise exception 'The configured allocations for % exceed the amount collected on %.',
          v_source.source_key, p_allocation_date;
      end if;

      for v_rule in
        select r.fund_id, r.allocation_method, r.allocation_value
        from public.school_fund_allocation_rules r
        join public.school_funds f on f.id = r.fund_id
        where r.source_key = v_source.source_key and r.is_active = true and f.is_active = true
        order by f.fund_key
      loop
        v_amount := case
          when v_rule.allocation_method = 'fixed_amount' then v_rule.allocation_value
          else round(v_source_amount * v_rule.allocation_value / 100, 2)
        end;
        if v_amount > 0 then
          insert into public.school_fund_daily_allocations
            (batch_id, fund_id, source_key, allocation_method, source_amount, allocation_value, allocated_amount)
          values (v_batch_id, v_rule.fund_id, v_source.source_key,
            v_rule.allocation_method, v_source_amount, v_rule.allocation_value, v_amount);
        end if;
      end loop;
    end if;
  end loop;
  return v_batch_id;
end;
$$;
