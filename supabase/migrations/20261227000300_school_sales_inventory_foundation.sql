-- ABLA 360: controlled school shop sales and stock foundation.
-- Forward-only additive migration. No historical or production financial rows are altered.
begin;

create sequence if not exists public.school_sale_number_seq;

create table if not exists public.school_products (
 id uuid primary key default gen_random_uuid(),
 sku text not null unique,
 product_name text not null,
 category text not null default 'General',
 selling_price numeric(12,2) not null check (selling_price >= 0),
 reorder_level numeric(12,3) not null default 0 check (reorder_level >= 0),
 is_active boolean not null default true,
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint school_products_sku_nonblank check (length(btrim(sku)) between 1 and 40),
 constraint school_products_name_nonblank check (length(btrim(product_name)) between 1 and 160)
);

create table if not exists public.school_sales (
 id uuid primary key default gen_random_uuid(),
 sale_number text not null unique default ('SAL-' || lpad(nextval('public.school_sale_number_seq')::text,8,'0')),
 sold_at timestamptz not null default now(),
 customer_name text,
 payment_method text not null check (payment_method in ('cash','mobile_money','bank')),
 deposit_account_id uuid not null references public.chart_of_accounts(id),
 payment_reference text,
 total_amount numeric(12,2) not null check (total_amount > 0),
 status text not null default 'completed' check (status in ('completed','voided')),
 recorded_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(),
 voided_at timestamptz,
 voided_by uuid references auth.users(id),
 void_reason text,
 constraint school_sales_void_fields check (
  (status='completed' and voided_at is null and voided_by is null and void_reason is null)
  or (status='voided' and voided_at is not null and voided_by is not null and length(btrim(coalesce(void_reason,'')))>=5)
 )
);

create table if not exists public.school_sale_items (
 id uuid primary key default gen_random_uuid(),
 sale_id uuid not null references public.school_sales(id) on delete restrict,
 product_id uuid not null references public.school_products(id) on delete restrict,
 quantity numeric(12,3) not null check (quantity > 0),
 unit_price numeric(12,2) not null check (unit_price >= 0),
 unit_cost numeric(12,2) not null check (unit_cost >= 0),
 line_total numeric(12,2) generated always as (round(quantity * unit_price,2)) stored,
 created_at timestamptz not null default now()
);

create table if not exists public.school_stock_movements (
 id uuid primary key default gen_random_uuid(),
 product_id uuid not null references public.school_products(id) on delete restrict,
 movement_type text not null check (movement_type in ('purchase','sale','adjustment_in','adjustment_out','return_in','return_out')),
 quantity numeric(12,3) not null check (quantity > 0),
 unit_cost numeric(12,2) not null check (unit_cost >= 0),
 reference text,
 notes text,
 sale_id uuid references public.school_sales(id) on delete restrict,
 recorded_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(),
 constraint school_stock_sale_link check ((movement_type='sale' and sale_id is not null) or (movement_type<>'sale' and sale_id is null))
);

create index if not exists school_stock_movements_product_created_idx on public.school_stock_movements(product_id,created_at desc);
create index if not exists school_sales_sold_at_idx on public.school_sales(sold_at desc) where status='completed';
create index if not exists school_sale_items_sale_idx on public.school_sale_items(sale_id);

alter table public.school_products enable row level security;
alter table public.school_sales enable row level security;
alter table public.school_sale_items enable row level security;
alter table public.school_stock_movements enable row level security;

drop policy if exists school_products_leadership_read on public.school_products;
create policy school_products_leadership_read on public.school_products for select to authenticated using (public.has_staff_role(array['proprietor','administrator','finance']));
drop policy if exists school_products_leadership_insert on public.school_products;
create policy school_products_leadership_insert on public.school_products for insert to authenticated with check (public.has_staff_role(array['proprietor','administrator','finance']) and created_by=auth.uid());
drop policy if exists school_products_leadership_update on public.school_products;
create policy school_products_leadership_update on public.school_products for update to authenticated using (public.has_staff_role(array['proprietor','administrator','finance'])) with check (public.has_staff_role(array['proprietor','administrator','finance']));

drop policy if exists school_sales_leadership_read on public.school_sales;
create policy school_sales_leadership_read on public.school_sales for select to authenticated using (public.has_staff_role(array['proprietor','administrator','finance']));
drop policy if exists school_sale_items_leadership_read on public.school_sale_items;
create policy school_sale_items_leadership_read on public.school_sale_items for select to authenticated using (public.has_staff_role(array['proprietor','administrator','finance']));
drop policy if exists school_stock_movements_leadership_read on public.school_stock_movements;
create policy school_stock_movements_leadership_read on public.school_stock_movements for select to authenticated using (public.has_staff_role(array['proprietor','administrator','finance']));

revoke all on public.school_products,public.school_sales,public.school_sale_items,public.school_stock_movements from anon;
revoke insert,update,delete on public.school_sales,public.school_sale_items,public.school_stock_movements from authenticated;
grant select,insert,update on public.school_products to authenticated;
grant select on public.school_sales,public.school_sale_items,public.school_stock_movements to authenticated;
revoke delete on public.school_products from authenticated;


create or replace view public.school_inventory_summary with (security_invoker=true) as
select p.id,p.sku,p.product_name,p.category,p.selling_price,p.reorder_level,p.is_active,
 coalesce(sum(case when m.movement_type in ('purchase','adjustment_in','return_in') then m.quantity
                   when m.movement_type in ('sale','adjustment_out','return_out') then -m.quantity else 0 end),0)::numeric(12,3) as quantity_on_hand,
 coalesce(sum(case when m.movement_type in ('purchase','adjustment_in','return_in') then m.quantity*m.unit_cost
                   else 0 end),0)::numeric(14,2) as recorded_stock_cost
from public.school_products p
left join public.school_stock_movements m on m.product_id=p.id
group by p.id;

create or replace view public.school_sales_daily_summary with (security_invoker=true) as
with daily_sales as (
 select (sold_at at time zone 'Africa/Accra')::date as sale_date,
  count(*)::bigint as sales_count, sum(total_amount)::numeric(14,2) as sales_revenue
 from public.school_sales where status='completed'
 group by (sold_at at time zone 'Africa/Accra')::date
), daily_costs as (
 select (s.sold_at at time zone 'Africa/Accra')::date as sale_date,
  sum(i.quantity*i.unit_cost)::numeric(14,2) as recorded_cost_of_goods
 from public.school_sales s join public.school_sale_items i on i.sale_id=s.id
 where s.status='completed'
 group by (s.sold_at at time zone 'Africa/Accra')::date
)
select s.sale_date,s.sales_count,s.sales_revenue,coalesce(c.recorded_cost_of_goods,0)::numeric(14,2) as recorded_cost_of_goods
from daily_sales s left join daily_costs c using(sale_date);

grant select on public.school_sales,public.school_sale_items,public.school_stock_movements,public.school_inventory_summary,public.school_sales_daily_summary to authenticated;

create or replace function public.school_receive_stock(
 p_product_id uuid,p_quantity numeric,p_unit_cost numeric,p_supplier text default null,
 p_reference text default null,p_notes text default null
) returns uuid
language plpgsql security definer
set search_path=''
as $$
declare v_id uuid;
begin
 if not public.has_staff_role(array['proprietor','administrator','finance']) then
  raise exception 'Active finance or leadership access required';
 end if;
 if p_quantity is null or p_quantity<=0 or p_unit_cost is null or p_unit_cost<0 then
  raise exception 'Quantity must be positive and unit cost cannot be negative';
 end if;
 if not exists(select 1 from public.school_products where id=p_product_id and is_active=true for update) then
  raise exception 'Active product not found';
 end if;
 insert into public.school_stock_movements(product_id,movement_type,quantity,unit_cost,reference,notes,recorded_by)
 values(p_product_id,'purchase',p_quantity,p_unit_cost,nullif(btrim(p_reference),''),concat_ws(' | ',nullif(btrim(p_supplier),''),nullif(btrim(p_notes),'')),auth.uid())
 returning id into v_id;
 return v_id;
end $$;

create or replace function public.school_complete_sale(
 p_items jsonb,p_payment_method text,p_deposit_account_id uuid,p_customer_name text default null,p_payment_reference text default null
) returns jsonb
language plpgsql security definer
set search_path=''
as $$
declare v_user uuid:=auth.uid(); v_sale_id uuid; v_sale_number text; v_total numeric(12,2):=0;
 v_item jsonb; v_product public.school_products%rowtype; v_deposit public.chart_of_accounts%rowtype; v_qty numeric(12,3); v_price numeric(12,2); v_cost numeric(12,2); v_stock numeric(12,3);
begin
 if not public.has_staff_role(array['proprietor','administrator','finance']) then
  raise exception 'Active finance or leadership access required';
 end if;
 if p_payment_method not in ('cash','mobile_money','bank') then raise exception 'Unsupported payment method'; end if;
 select * into v_deposit from public.chart_of_accounts where id=p_deposit_account_id and account_type='asset' and is_active=true and is_posting_account=true;
 if not found then raise exception 'Choose an active posting cash, bank or Mobile Money account'; end if;
 if (p_payment_method='cash' and v_deposit.account_code<>'1110')
  or (p_payment_method='mobile_money' and v_deposit.account_code not in ('1131','1132'))
  or (p_payment_method='bank' and v_deposit.account_code not in ('1121','1122')) then
  raise exception 'The selected receiving account does not match the payment method';
 end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 or jsonb_array_length(p_items)>50 then
  raise exception 'A sale must contain between 1 and 50 product lines';
 end if;
 if (select count(*) from jsonb_array_elements(p_items))<>(select count(distinct value->>'product_id') from jsonb_array_elements(p_items)) then
  raise exception 'Each product may appear only once on a sale; combine its quantity into one line';
 end if;
 -- Lock product rows in deterministic order before validating stock.
 for v_item in select value from jsonb_array_elements(p_items) order by (value->>'product_id') loop
  select * into v_product from public.school_products where id=(v_item->>'product_id')::uuid and is_active=true for update;
  if not found then raise exception 'A selected product is missing or inactive'; end if;
  v_qty:=(v_item->>'quantity')::numeric;
  if v_qty is null or v_qty<=0 then raise exception 'Sale quantities must be positive'; end if;
  select coalesce(sum(case when movement_type in ('purchase','adjustment_in','return_in') then quantity else -quantity end),0)
   into v_stock from public.school_stock_movements where product_id=v_product.id;
  if v_stock<v_qty then raise exception 'Insufficient stock for product % (available %)',v_product.product_name,v_stock; end if;
  v_total:=v_total+round(v_qty*v_product.selling_price,2);
 end loop;
 if v_total<=0 then raise exception 'Sale total must be greater than zero'; end if;
 insert into public.school_sales(customer_name,payment_method,deposit_account_id,payment_reference,total_amount,recorded_by)
 values(nullif(btrim(p_customer_name),''),p_payment_method,p_deposit_account_id,nullif(btrim(p_payment_reference),''),v_total,v_user)
 returning id,sale_number into v_sale_id,v_sale_number;
 for v_item in select value from jsonb_array_elements(p_items) order by (value->>'product_id') loop
  select * into v_product from public.school_products where id=(v_item->>'product_id')::uuid and is_active=true;
  v_qty:=(v_item->>'quantity')::numeric; v_price:=v_product.selling_price;
  select coalesce(sum(case when movement_type in ('purchase','adjustment_in','return_in') then quantity*unit_cost else 0 end),0)
   / nullif(sum(case when movement_type in ('purchase','adjustment_in','return_in') then quantity else 0 end),0)
   into v_cost from public.school_stock_movements where product_id=v_product.id;
  v_cost:=coalesce(v_cost,0);
  insert into public.school_sale_items(sale_id,product_id,quantity,unit_price,unit_cost)
  values(v_sale_id,v_product.id,v_qty,v_price,v_cost);
  insert into public.school_stock_movements(product_id,movement_type,quantity,unit_cost,reference,sale_id,recorded_by)
  values(v_product.id,'sale',v_qty,v_cost,v_sale_number,v_sale_id,v_user);
 end loop;
 return jsonb_build_object('sale_id',v_sale_id,'sale_number',v_sale_number,'total_amount',v_total,'currency','GHS','status','completed');
end $$;

revoke all on function public.school_receive_stock(uuid,numeric,numeric,text,text,text) from public,anon;
revoke all on function public.school_complete_sale(jsonb,text,uuid,text,text) from public,anon;
grant execute on function public.school_receive_stock(uuid,numeric,numeric,text,text,text) to authenticated;
grant execute on function public.school_complete_sale(jsonb,text,uuid,text,text) to authenticated;

comment on table public.school_sales is 'Operational school shop sales. Separate from tuition fee payments; accounting posting is handled by a dedicated reviewed integration.';
comment on table public.school_stock_movements is 'Append-only stock movement ledger; all movements are created through controlled RPCs.';
comment on view public.school_inventory_summary is 'Read-only inventory quantity and recorded purchase-cost summary.';
comment on view public.school_sales_daily_summary is 'Read-only daily school shop revenue and recorded cost summary.';

commit;
