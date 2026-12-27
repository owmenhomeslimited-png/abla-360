-- ABLA 360 verified fee-health summary regression and RLS rehearsal.
-- Run only against an isolated restored database. The test is read-only and rolls back.
begin;

do $structure$
declare
 v_options text[];
 v_definition text;
begin
 if to_regclass('public.school_fee_health_summary') is null then
  raise exception 'Verified fee-health summary view is missing';
 end if;
 select reloptions into v_options from pg_class where oid='public.school_fee_health_summary'::regclass;
 if not (coalesce(v_options,'{}'::text[]) @> array['security_invoker=true']) then
  raise exception 'Fee-health summary must use security_invoker=true';
 end if;
 if has_table_privilege('anon','public.school_fee_health_summary','SELECT')
    or not has_table_privilege('authenticated','public.school_fee_health_summary','SELECT') then
  raise exception 'Fee-health summary grants are incorrect';
 end if;
 v_definition:=pg_get_viewdef('public.school_fee_health_summary'::regclass,true);
 if position('test|demo|sample' in v_definition)=0
    or position('ABLA-TEST-%' in v_definition)=0
    or position('payment_allocation_reversals' in v_definition)=0 then
  raise exception 'Fee-health summary test-data or reversal exclusions are missing';
 end if;
 if not (select relrowsecurity from pg_class where oid='public.fee_charges'::regclass)
    or not (select relrowsecurity from pg_class where oid='public.fee_charge_adjustments'::regclass)
    or not (select relrowsecurity from pg_class where oid='public.payment_allocations'::regclass)
    or not (select relrowsecurity from pg_class where oid='public.payment_allocation_reversals'::regclass)
    or not (select relrowsecurity from pg_class where oid='public.payments'::regclass)
    or not (select relrowsecurity from pg_class where oid='public.students'::regclass) then
  raise exception 'A fee-health source table has RLS disabled';
 end if;
end;
$structure$;

do $functional$
declare
 v_actual record;
 v_expected record;
begin
 select * into v_actual from public.school_fee_health_summary;

 with genuine_charges as (
  select fc.id,fc.student_id,fc.amount
  from public.fee_charges fc
  join public.students s on s.id=fc.student_id
  where s.enrolment_status='Active'
    and coalesce(fc.description,'') !~* '(^|[^[:alnum:]])(test|demo|sample)([^[:alnum:]]|$)'
 ),
 charge_adjustments as (
  select a.charge_id,sum(a.amount) adjustment_amount
  from public.fee_charge_adjustments a join genuine_charges gc on gc.id=a.charge_id
  group by a.charge_id
 ),
 allocation_reversals as (
  select r.allocation_id,sum(r.amount) reversed_amount
  from public.payment_allocation_reversals r group by r.allocation_id
 ),
 allocations as (
  select pa.charge_id,sum(pa.amount-coalesce(ar.reversed_amount,0)) net_allocated
  from public.payment_allocations pa
  join genuine_charges gc on gc.id=pa.charge_id
  join public.payments p on p.id=pa.payment_id
  left join allocation_reversals ar on ar.allocation_id=pa.id
  where p.receipt_number not ilike 'ABLA-TEST-%'
  group by pa.charge_id
 ),
 student_totals as (
  select gc.student_id,
         sum(gc.amount+coalesce(ca.adjustment_amount,0)) total_charges,
         sum(coalesce(a.net_allocated,0)) total_allocated,
         sum(gc.amount+coalesce(ca.adjustment_amount,0)-coalesce(a.net_allocated,0)) outstanding_balance
  from genuine_charges gc
  left join charge_adjustments ca on ca.charge_id=gc.id
  left join allocations a on a.charge_id=gc.id
  group by gc.student_id
 )
 select (select count(*)::bigint from genuine_charges) genuine_charge_count,
        count(st.student_id)::bigint students_with_charges,
        count(*) filter(where st.outstanding_balance>0)::bigint students_with_outstanding,
        coalesce(sum(st.total_charges),0)::numeric(14,2) total_charges,
        coalesce(sum(st.total_allocated),0)::numeric(14,2) total_allocated,
        coalesce(sum(st.outstanding_balance),0)::numeric(14,2) total_outstanding_fees
 into v_expected
 from student_totals st;

 if v_actual.genuine_charge_count<>v_expected.genuine_charge_count
    or v_actual.students_with_charges<>v_expected.students_with_charges
    or v_actual.students_with_outstanding<>v_expected.students_with_outstanding
    or v_actual.total_charges<>v_expected.total_charges
    or v_actual.total_allocated<>v_expected.total_allocated
    or v_actual.total_outstanding_fees<>v_expected.total_outstanding_fees then
  raise exception 'Verified fee-health summary does not match independently calculated genuine balances';
 end if;
end;
$functional$;

rollback;
