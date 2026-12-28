-- Designated school funds are management buckets, not cash/bank/MoMo ledger accounts.
create table if not exists public.school_funds (
  id uuid primary key default gen_random_uuid(),
  fund_key text not null unique check (fund_key in ('operations','development','emergency','investment','loan')),
  fund_name text not null check (length(trim(fund_name)) between 2 and 80),
  purpose text not null check (length(trim(purpose)) between 3 and 1000),
  opening_balance numeric(14,2) check (opening_balance is null or opening_balance >= 0),
  allocation_method text check (allocation_method is null or allocation_method in ('manual','percentage','fixed_amount')),
  allocation_basis text,
  allocation_value numeric(14,2) check (allocation_value is null or allocation_value >= 0),
  permitted_uses text,
  configuration_notes text,
  is_active boolean not null default true,
  created_by uuid not null default auth.uid(),
  updated_by uuid not null default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint school_funds_allocation_value_required check (
    allocation_method is null or allocation_method = 'manual' or allocation_value is not null
  ),
  constraint school_funds_percentage_range check (
    allocation_method <> 'percentage' or allocation_value between 0 and 100
  ),
  constraint school_funds_percentage_basis_required check (
    allocation_method <> 'percentage' or nullif(trim(allocation_basis), '') is not null
  )
);

create or replace function public.set_school_fund_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  new.updated_by = auth.uid();
  return new;
end;
$$;

drop trigger if exists school_funds_set_updated_at on public.school_funds;
create trigger school_funds_set_updated_at
before update on public.school_funds
for each row execute function public.set_school_fund_updated_at();

alter table public.school_funds enable row level security;

drop policy if exists school_funds_staff_read on public.school_funds;
create policy school_funds_staff_read on public.school_funds
for select to authenticated
using (public.has_staff_role(array['proprietor','administrator','finance']));

drop policy if exists school_funds_leadership_insert on public.school_funds;
create policy school_funds_leadership_insert on public.school_funds
for insert to authenticated
with check (
  public.has_staff_role(array['proprietor','administrator'])
  and created_by = auth.uid()
  and updated_by = auth.uid()
);

drop policy if exists school_funds_leadership_update on public.school_funds;
create policy school_funds_leadership_update on public.school_funds
for update to authenticated
using (public.has_staff_role(array['proprietor','administrator']))
with check (
  public.has_staff_role(array['proprietor','administrator'])
  and updated_by = auth.uid()
);

grant select on public.school_funds to authenticated;
grant insert, update on public.school_funds to authenticated;
