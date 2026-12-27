-- ABLA 360: verified fee-health summary excluding marked test/demo/sample charges and receipts.
-- Read-only aggregate; uses invoker permissions and the existing finance RLS policies.
begin;

create or replace view public.school_fee_health_summary
with (security_invoker=true)
as
with genuine_charges as (
 select fc.id,fc.student_id,fc.amount
 from public.fee_charges fc
 join public.students s on s.id=fc.student_id
 where s.enrolment_status='Active'
   and coalesce(fc.description,'') !~* '(^|[^[:alnum:]])(test|demo|sample)([^[:alnum:]]|$)'
),
charge_adjustments as (
 select a.charge_id,sum(a.amount) as adjustment_amount
 from public.fee_charge_adjustments a
 join genuine_charges gc on gc.id=a.charge_id
 group by a.charge_id
),
allocation_reversals as (
 select r.allocation_id,sum(r.amount) as reversed_amount
 from public.payment_allocation_reversals r
 group by r.allocation_id
),
allocations as (
 select pa.charge_id,
        sum(pa.amount-coalesce(ar.reversed_amount,0)) as net_allocated
 from public.payment_allocations pa
 join genuine_charges gc on gc.id=pa.charge_id
 join public.payments p on p.id=pa.payment_id
 left join allocation_reversals ar on ar.allocation_id=pa.id
 where p.receipt_number not ilike 'ABLA-TEST-%'
 group by pa.charge_id
),
student_totals as (
 select gc.student_id,
        sum(gc.amount+coalesce(ca.adjustment_amount,0)) as total_charges,
        sum(coalesce(a.net_allocated,0)) as total_allocated,
        sum(gc.amount+coalesce(ca.adjustment_amount,0)-coalesce(a.net_allocated,0)) as outstanding_balance
 from genuine_charges gc
 left join charge_adjustments ca on ca.charge_id=gc.id
 left join allocations a on a.charge_id=gc.id
 group by gc.student_id
),
charge_count as (
 select count(*)::bigint as genuine_charge_count from genuine_charges
)
select cc.genuine_charge_count,
       count(st.student_id)::bigint as students_with_charges,
       count(*) filter (where st.outstanding_balance>0)::bigint as students_with_outstanding,
       coalesce(sum(st.total_charges),0)::numeric(14,2) as total_charges,
       coalesce(sum(st.total_allocated),0)::numeric(14,2) as total_allocated,
       coalesce(sum(st.outstanding_balance),0)::numeric(14,2) as total_outstanding_fees
from charge_count cc
left join student_totals st on true
group by cc.genuine_charge_count;

revoke all on public.school_fee_health_summary from public,anon;
grant select on public.school_fee_health_summary to authenticated;

comment on view public.school_fee_health_summary is
'Leadership/finance-only aggregate of active-pupil fee balances. Excludes descriptions marked test/demo/sample and receipts prefixed ABLA-TEST-. Uses invoker permissions and underlying RLS.';

commit;
