-- Functional sales and stock test. Runs in a disposable PostgreSQL database only.
-- All generated test rows are rolled back at the end.
BEGIN;
DO $test$
DECLARE
 v_user uuid:='00000000-0000-4000-8000-000000000099';
 v_product uuid;
 v_deposit uuid:='00000000-0000-4000-8000-000000000111';
 v_sale jsonb;
 v_balance numeric;
 v_failed boolean:=false;
 v_revenue numeric;
 v_cogs numeric;
BEGIN
 PERFORM set_config('request.jwt.claim.sub',v_user::text,true);
 INSERT INTO auth.users(id) VALUES(v_user);
 INSERT INTO public.chart_of_accounts(id,account_code,account_name,account_type,is_active,is_posting_account)
 VALUES(v_deposit,'1110','Cash on Hand','asset',true,true);
 INSERT INTO public.school_products(sku,product_name,category,selling_price,reorder_level,created_by)
 VALUES('TEST-BOOK-001','Disposable Test Exercise Book','Test',5.00,1,v_user)
 RETURNING id INTO v_product;

 PERFORM public.school_receive_stock(v_product,5,2.00,'Test supplier','TEST-DELIVERY-001','Disposable test receipt');
 v_sale:=public.school_complete_sale(
  jsonb_build_array(jsonb_build_object('product_id',v_product,'quantity',2)),
  'cash',v_deposit,'Disposable test customer','TEST-PAYMENT-001'
 );
 IF v_sale->>'total_amount'<>'10.00' OR v_sale->>'status'<>'completed' THEN
  RAISE EXCEPTION 'Sale total or status is incorrect: %',v_sale;
 END IF;

 SELECT quantity_on_hand INTO v_balance
 FROM public.school_inventory_summary WHERE id=v_product;
 IF v_balance<>3 THEN RAISE EXCEPTION 'Stock balance should be 3 after selling 2 from 5; got %',v_balance; END IF;

 BEGIN
  PERFORM public.school_complete_sale(
   jsonb_build_array(jsonb_build_object('product_id',v_product,'quantity',4)),
   'cash',v_deposit,'Disposable test customer','TEST-OVERSELL-001'
  );
 EXCEPTION WHEN OTHERS THEN
  v_failed:=true;
 END;
 IF NOT v_failed THEN RAISE EXCEPTION 'Overselling was not rejected'; END IF;

 SELECT sales_revenue,recorded_cost_of_goods INTO v_revenue,v_cogs
 FROM public.school_sales_daily_summary
 WHERE sale_date=(now() at time zone 'Africa/Accra')::date;
 IF v_revenue<>10.00 OR v_cogs<>4.00 THEN
  RAISE EXCEPTION 'Daily summary should show revenue 10.00 and cost 4.00; got revenue %, cost %',v_revenue,v_cogs;
 END IF;
END;
$test$;
ROLLBACK;
