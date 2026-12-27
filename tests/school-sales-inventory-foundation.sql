-- School Sales & Inventory regression guards.
-- Run only on an isolated restored database after applying the migration.
-- No sales, stock or finance transactions are inserted by this test.
DO $test$
DECLARE
 v_def text;
 v_count integer;
BEGIN
 IF to_regclass('public.school_products') IS NULL
 OR to_regclass('public.school_sales') IS NULL
 OR to_regclass('public.school_sale_items') IS NULL
 OR to_regclass('public.school_stock_movements') IS NULL THEN
  RAISE EXCEPTION 'Sales and inventory tables are incomplete';
 END IF;
 IF to_regclass('public.school_inventory_summary') IS NULL
 OR to_regclass('public.school_sales_daily_summary') IS NULL THEN
  RAISE EXCEPTION 'Sales and inventory reporting views are missing';
 END IF;
 IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid='public.school_products'::regclass)
 OR NOT (SELECT relrowsecurity FROM pg_class WHERE oid='public.school_sales'::regclass)
 OR NOT (SELECT relrowsecurity FROM pg_class WHERE oid='public.school_stock_movements'::regclass) THEN
  RAISE EXCEPTION 'RLS is not enabled on all sensitive sales and inventory tables';
 END IF;
 IF has_table_privilege('anon','public.school_products','SELECT')
 OR has_table_privilege('anon','public.school_sales','SELECT')
 OR has_table_privilege('anon','public.school_stock_movements','SELECT') THEN
  RAISE EXCEPTION 'Anonymous access must remain denied';
 END IF;
 IF has_table_privilege('authenticated','public.school_sales','INSERT')
 OR has_table_privilege('authenticated','public.school_stock_movements','INSERT')
 OR has_table_privilege('authenticated','public.school_stock_movements','UPDATE')
 OR has_table_privilege('authenticated','public.school_stock_movements','DELETE') THEN
  RAISE EXCEPTION 'Sales and stock ledger must not allow direct authenticated writes';
 END IF;
 SELECT pg_get_functiondef('public.school_complete_sale(jsonb,text,uuid,text,text)'::regprocedure) INTO v_def;
 IF v_def IS NULL OR position('Insufficient stock' in v_def)=0
 OR position('Each product may appear only once' in v_def)=0
 OR position('has_staff_role' in v_def)=0 THEN
  RAISE EXCEPTION 'Sale RPC lacks stock, duplicate-line or role safeguards';
 END IF;
 SELECT pg_get_functiondef('public.school_receive_stock(uuid,numeric,numeric,text,text,text)'::regprocedure) INTO v_def;
 IF v_def IS NULL OR position('has_staff_role' in v_def)=0
 OR position('p_quantity<=0' in v_def)=0 THEN
  RAISE EXCEPTION 'Stock receipt RPC lacks role or positive-quantity safeguards';
 END IF;
 SELECT count(*) INTO v_count FROM pg_policies
 WHERE schemaname='public' AND tablename IN ('school_products','school_sales','school_sale_items','school_stock_movements')
 AND 'authenticated'::name=ANY(roles);
 IF v_count<5 THEN RAISE EXCEPTION 'Expected leadership-scoped authenticated RLS policies are missing'; END IF;
END;
$test$;
