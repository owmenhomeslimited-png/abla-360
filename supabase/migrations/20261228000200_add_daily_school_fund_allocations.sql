-- Daily designated-fund allocation rules and immutable daily allocation ledger.
create table public.school_fund_allocation_rules (
  id uuid primary key default gen_random_uuid(),
  fund_id uuid not null references public.school_funds(id) on delete restrict,
  source_key text not null check (source_key in ('canteen','school_fees','other_income')),
  allocation_method text not null check (allocation_method in ('percentage','fixed_amount')),
  allocation_value numeric(14,2) not null check (allocation_value >= 0),
  is_active boolean not null default true,
  created_by uuid not null default auth.uid(),
  updated_by uuid not null default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (fund_id, source_key),
  constraint school_fund_rule_percentage_range check (
    allocation_method <> 'percentage' or allocation_value <= 100
  )
);

create or replace function public.validate_school_fund_allocation_rule()
returns trigger language plpgsql set search_path = '' as $$
declare v_fund_key text;
begin
  select fund_key into v_fund_key
  from public.school_funds where id = new.fund_id;
  if v_fund_key is null then
    raise exception 'The selected school fund does not exist.';
  end if;
  if v_fund_key = 'development' then
    raise exception 'Development Fund receives Development Levy directly; it does not use the other-income allocation rules.';
  end if;
  return new;
end;
$$;

create trigger school_fund_allocation_rule_validate
before insert or update on public.school_fund_allocation_rules
for each row execute function public.validate_school_fund_allocation_rule();

create or replace function public.set_school_fund_rule_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at = now();
  new.updated_by = auth.uid();
  return new;
end;
$$;

create trigger school_fund_allocation_rule_updated_at
before update on public.school_fund_allocation_rules
for each row execute function public.set_school_fund_rule_updated_at();

create table public.school_fund_daily_batches (
  id uuid primary key default gen_random_uuid(),
  allocation_date date not null unique,
  status text not null default 'posted' check (status = 'posted'),
  created_by uuid not null default auth.uid(),
  created_at timestamptz not null default now()
);

create table public.school_fund_daily_sources (
  id uuid primary key default gen_random_uuid(),
  batch_id uuid not null references public.school_fund_daily_batches(id) on delete restrict,
  source_key text not null check (source_key in ('development_levy','canteen','school_fees','other_income')),
  collected_amount numeric(14,2) not null check (collected_amount >= 0),
  unique (batch_id, source_key)
);

create table public.school_fund_daily_allocations (
  id uuid primary key default gen_random_uuid(),
  batch_id uuid not null references public.school_fund_daily_batches(id) on delete restrict,
  fund_id uuid not null references public.school_funds(id) on delete restrict,
  source_key text not null check (source_key in ('development_levy','canteen','school_fees','other_income')),
  allocation_method text not null check (allocation_method in ('direct','percentage','fixed_amount')),
  source_amount numeric(14,2) not null check (source_amount >= 0),
  allocation_value numeric(14,2),
  allocated_amount numeric(14,2) not null check (allocated_amount >= 0),
  created_at timestamptz not null default now(),
  unique (batch_id, fund_id, source_key)
);

alter table public.school_fund_allocation_rules enable row level security;
alter table public.school_fund_daily_batches enable row level security;
alter table public.school_fund_daily_sources enable row level security;
alter table public.school_fund_daily_allocations enable row level security;

create policy school_fund_rules_read on public.school_fund_allocation_rules
for select to authenticated using (public.has_staff_role(array['proprietor','administrator','finance']));
create policy school_fund_rules_insert on public.school_fund_allocation_rules
for insert to authenticated
with check (
  public.has_staff_role(array['proprietor','administrator'])
  and created_by = auth.uid()
  and updated_by = auth.uid()
);
create policy school_fund_rules_update on public.school_fund_allocation_rules
for update to authenticated
using (public.has_staff_role(array['proprietor','administrator']))
with check (
  public.has_staff_role(array['proprietor','administrator'])
  and updated_by = auth.uid()
);
create policy school_fund_rules_delete on public.school_fund_allocation_rules
for delete to authenticated
using (public.has_staff_role(array['proprietor','administrator']));

create policy school_fund_daily_batches_read on public.school_fund_daily_batches
for select to authenticated using (public.has_staff_role(array['proprietor','administrator','finance']));
create policy school_fund_daily_sources_read on public.school_fund_daily_sources
for select to authenticated using (public.has_staff_role(array['proprietor','administrator','finance']));
create policy school_fund_daily_allocations_read on public.school_fund_daily_allocations
for select to authenticated using (public.has_staff_role(array['proprietor','administrator','finance']));

grant select on public.school_fund_allocation_rules, public.school_fund_daily_batches,
  public.school_fund_daily_sources, public.school_fund_daily_allocations to authenticated;
grant insert, update, delete on public.school_fund_allocation_rules to authenticated;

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
    else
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

revoke all on function public.post_school_fund_daily_allocations(date,jsonb) from public, anon;
grant execute on function public.post_school_fund_daily_allocations(date,jsonb) to authenticated;
