-- Allow Development Fund to receive a configured percentage of School Fees,
-- while keeping Development Levy routed directly and in full.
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
    if new.source_key <> 'school_fees' then
      raise exception 'Development Fund allocation rules may only use School Fees; Development Levy is routed directly.';
    end if;
    if new.allocation_method <> 'percentage' then
      raise exception 'Development Fund School Fees allocation must be a percentage.';
    end if;
  end if;
  return new;
end;
$$;
