-- ABLA 360: evidence-backed opening balance register.
-- Additive staging workflow only. It does not create journals or post balances.
begin;

create table if not exists public.accounting_opening_balance_batches (
 id uuid primary key default gen_random_uuid(),
 batch_reference text not null unique,
 as_of_date date not null,
 accounting_year_id uuid not null references public.accounting_years(id) on delete restrict,
 description text not null,
 status text not null default 'draft' check (status in ('draft','submitted')),
 total_debits numeric(14,2) not null default 0 check (total_debits >= 0),
 total_credits numeric(14,2) not null default 0 check (total_credits >= 0),
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(),
 submitted_by uuid references auth.users(id),
 submitted_at timestamptz,
 constraint opening_balance_batch_description check (length(btrim(description)) between 5 and 500),
 constraint opening_balance_batch_submission check (
  (status='draft' and submitted_by is null and submitted_at is null)
  or (status='submitted' and submitted_by is not null and submitted_at is not null)
 )
);

create sequence if not exists public.accounting_opening_balance_line_seq;

create table if not exists public.accounting_opening_balance_lines (
 id uuid primary key default gen_random_uuid(),
 batch_id uuid not null references public.accounting_opening_balance_batches(id) on delete restrict,
 line_number integer not null,
 account_id uuid not null references public.chart_of_accounts(id) on delete restrict,
 description text not null,
 source_type text not null check (source_type in (
  'cash_count','bank_statement','mobile_money_statement','parent_fee_ledger',
  'supplier_statement','inventory_count','asset_register','loan_statement','other'
 )),
 evidence_reference text not null,
 debit numeric(14,2) not null default 0 check (debit >= 0),
 credit numeric(14,2) not null default 0 check (credit >= 0),
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(),
 constraint opening_balance_line_one_side check (
  (debit > 0 and credit = 0) or (credit > 0 and debit = 0)
 ),
 constraint opening_balance_line_description check (length(btrim(description)) between 3 and 300),
 constraint opening_balance_line_evidence check (length(btrim(evidence_reference)) between 2 and 160),
 unique(batch_id,line_number)
);

create index if not exists opening_balance_lines_batch_idx
 on public.accounting_opening_balance_lines(batch_id,line_number);
create index if not exists opening_balance_batches_date_idx
 on public.accounting_opening_balance_batches(as_of_date desc);

alter table public.accounting_opening_balance_batches enable row level security;
alter table public.accounting_opening_balance_lines enable row level security;

drop policy if exists opening_balance_batches_leadership_read on public.accounting_opening_balance_batches;
create policy opening_balance_batches_leadership_read
 on public.accounting_opening_balance_batches for select to authenticated
 using (public.has_staff_role(array['proprietor','administrator','finance']::text[]));

drop policy if exists opening_balance_lines_leadership_read on public.accounting_opening_balance_lines;
create policy opening_balance_lines_leadership_read
 on public.accounting_opening_balance_lines for select to authenticated
 using (public.has_staff_role(array['proprietor','administrator','finance']::text[]));

revoke all on public.accounting_opening_balance_batches,public.accounting_opening_balance_lines from anon,authenticated;
grant select on public.accounting_opening_balance_batches,public.accounting_opening_balance_lines to authenticated;

drop trigger if exists opening_balance_batches_audit on public.accounting_opening_balance_batches;
create trigger opening_balance_batches_audit
 after insert or update on public.accounting_opening_balance_batches
 for each row execute function public.record_financial_audit();

drop trigger if exists opening_balance_lines_audit on public.accounting_opening_balance_lines;
create trigger opening_balance_lines_audit
 after insert on public.accounting_opening_balance_lines
 for each row execute function public.record_financial_audit();

create or replace function public.create_opening_balance_batch_v1(
 p_as_of_date date,
 p_description text
) returns uuid
language plpgsql
security definer
set search_path to ''
as $function$
declare
 v_actor uuid := auth.uid();
 v_year_id uuid;
 v_batch_id uuid;
 v_reference text;
begin
 if v_actor is null then raise exception 'Authentication required'; end if;
 if not public.has_staff_role(array['proprietor','administrator','finance']::text[]) then
  raise exception 'Active finance or leadership access required';
 end if;
 if p_as_of_date is null or p_description is null
    or length(btrim(p_description)) not between 5 and 500 then
  raise exception 'A valid opening-balance date and description are required';
 end if;

 select id into v_year_id
 from public.accounting_years
 where p_as_of_date between start_date and end_date and status='open'
 for share;

 if v_year_id is null then
  raise exception 'An open accounting year covering the opening-balance date must exist first';
 end if;

 v_reference := 'OB-' || pg_catalog.to_char(p_as_of_date,'YYYYMMDD') || '-' ||
                upper(substr(replace(gen_random_uuid()::text,'-',''),1,8));

 insert into public.accounting_opening_balance_batches(
  batch_reference,as_of_date,accounting_year_id,description,created_by
 ) values (
  v_reference,p_as_of_date,v_year_id,btrim(p_description),v_actor
 ) returning id into v_batch_id;

 return v_batch_id;
end;
$function$;

create or replace function public.add_opening_balance_line_v1(
 p_batch_id uuid,
 p_account_id uuid,
 p_description text,
 p_source_type text,
 p_evidence_reference text,
 p_debit numeric,
 p_credit numeric
) returns uuid
language plpgsql
security definer
set search_path to ''
as $function$
declare
 v_actor uuid := auth.uid();
 v_status text;
 v_account_active boolean;
 v_account_posting boolean;
 v_line_number integer;
 v_line_id uuid;
begin
 if v_actor is null then raise exception 'Authentication required'; end if;
 if not public.has_staff_role(array['proprietor','administrator','finance']::text[]) then
  raise exception 'Active finance or leadership access required';
 end if;
 if p_batch_id is null or p_account_id is null
    or p_description is null or length(btrim(p_description)) not between 3 and 300
    or p_evidence_reference is null or length(btrim(p_evidence_reference)) not between 2 and 160
    or p_source_type is null or p_source_type not in ('cash_count','bank_statement','mobile_money_statement','parent_fee_ledger',
      'supplier_statement','inventory_count','asset_register','loan_statement','other')
    or p_debit is null or p_credit is null or p_debit < 0 or p_credit < 0
    or not ((p_debit > 0 and p_credit = 0) or (p_credit > 0 and p_debit = 0)) then
  raise exception 'Provide one positive debit or credit and complete supporting evidence';
 end if;

 select status into v_status
 from public.accounting_opening_balance_batches
 where id=p_batch_id for update;

 if not found then raise exception 'Opening-balance batch not found'; end if;
 if v_status <> 'draft' then raise exception 'Only draft opening-balance batches can be edited'; end if;

 select is_active,is_posting_account into v_account_active,v_account_posting
 from public.chart_of_accounts where id=p_account_id;

 if not found or v_account_active is distinct from true or v_account_posting is distinct from true then
  raise exception 'Opening balances must use active posting accounts';
 end if;

 select coalesce(max(line_number),0)+1 into v_line_number
 from public.accounting_opening_balance_lines where batch_id=p_batch_id;

 insert into public.accounting_opening_balance_lines(
  batch_id,line_number,account_id,description,source_type,evidence_reference,
  debit,credit,created_by
 ) values (
  p_batch_id,v_line_number,p_account_id,btrim(p_description),p_source_type,
  btrim(p_evidence_reference),p_debit,p_credit,v_actor
 ) returning id into v_line_id;

 return v_line_id;
end;
$function$;

create or replace function public.submit_opening_balance_batch_v1(
 p_batch_id uuid
) returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
 v_actor uuid := auth.uid();
 v_batch public.accounting_opening_balance_batches%rowtype;
 v_line_count integer;
 v_debits numeric(14,2);
 v_credits numeric(14,2);
begin
 if v_actor is null then raise exception 'Authentication required'; end if;
 if not public.has_staff_role(array['proprietor','administrator']::text[]) then
  raise exception 'Only the proprietor or administrator may submit an opening-balance batch';
 end if;

 select * into v_batch
 from public.accounting_opening_balance_batches
 where id=p_batch_id for update;

 if not found then raise exception 'Opening-balance batch not found'; end if;
 if v_batch.status <> 'draft' then raise exception 'Only draft batches can be submitted'; end if;

 select count(*)::integer,coalesce(sum(debit),0),coalesce(sum(credit),0)
 into v_line_count,v_debits,v_credits
 from public.accounting_opening_balance_lines
 where batch_id=p_batch_id;

 if v_line_count < 2 then raise exception 'At least two evidenced opening-balance lines are required'; end if;
 if v_debits <= 0 or v_credits <= 0 or v_debits <> v_credits then
  raise exception 'Opening-balance debits and credits must be equal and greater than zero';
 end if;

 update public.accounting_opening_balance_batches
 set status='submitted',total_debits=v_debits,total_credits=v_credits,
     submitted_by=v_actor,submitted_at=now()
 where id=p_batch_id;

 return pg_catalog.jsonb_build_object(
  'batch_id',p_batch_id,'status','submitted','line_count',v_line_count,
  'total_debits',v_debits,'total_credits',v_credits,'currency','GHS'
 );
end;
$function$;

revoke all on function public.create_opening_balance_batch_v1(date,text) from public,anon;
revoke all on function public.add_opening_balance_line_v1(uuid,uuid,text,text,text,numeric,numeric) from public,anon;
revoke all on function public.submit_opening_balance_batch_v1(uuid) from public,anon;
grant execute on function public.create_opening_balance_batch_v1(date,text) to authenticated;
grant execute on function public.add_opening_balance_line_v1(uuid,uuid,text,text,text,numeric,numeric) to authenticated;
grant execute on function public.submit_opening_balance_batch_v1(uuid) to authenticated;

comment on table public.accounting_opening_balance_batches is
 'Evidence-backed opening balance register. Submitted batches are staged only and are not journal-posted.';
comment on table public.accounting_opening_balance_lines is
 'Opening balance line register with account, debit/credit and supporting evidence reference.';
comment on function public.submit_opening_balance_batch_v1(uuid) is
 'Validates and submits a balanced evidence-backed opening balance batch. Does not approve or post a journal.';

commit;
