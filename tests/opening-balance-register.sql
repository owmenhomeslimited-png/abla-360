-- ABLA 360 opening-balance register regression and transactional rehearsal.
-- Run only against an isolated restored database. The entire functional test rolls back.
BEGIN;

DO $structure$
DECLARE
 v_definition text;
BEGIN
 IF to_regclass('public.accounting_opening_balance_batches') IS NULL
    OR to_regclass('public.accounting_opening_balance_lines') IS NULL THEN
  RAISE EXCEPTION 'Opening balance register tables are missing';
 END IF;
 IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid='public.accounting_opening_balance_batches'::regclass)
    OR NOT (SELECT relrowsecurity FROM pg_class WHERE oid='public.accounting_opening_balance_lines'::regclass) THEN
  RAISE EXCEPTION 'Opening balance register RLS is not enabled';
 END IF;
 IF has_table_privilege('anon','public.accounting_opening_balance_batches','SELECT')
    OR has_table_privilege('authenticated','public.accounting_opening_balance_batches','INSERT')
    OR has_table_privilege('authenticated','public.accounting_opening_balance_lines','UPDATE') THEN
  RAISE EXCEPTION 'Direct opening balance register table access is too broad';
 END IF;
 v_definition := pg_get_functiondef('public.submit_opening_balance_batch_v1(uuid)'::regprocedure);
 IF position('has_staff_role' in v_definition)=0
    OR position('Only the proprietor or administrator' in v_definition)=0
    OR position('v_debits <> v_credits' in v_definition)=0 THEN
  RAISE EXCEPTION 'Opening balance submission controls are missing';
 END IF;
END;
$structure$;

DO $functional$
DECLARE
 v_actor uuid;
 v_batch uuid;
 v_cash uuid;
 v_clearing uuid;
 v_result jsonb;
 v_count integer;
BEGIN
 SELECT user_id INTO v_actor
 FROM public.staff_profiles
 WHERE role='proprietor' AND is_active IS TRUE
 ORDER BY created_at LIMIT 1;
 IF v_actor IS NULL THEN RAISE EXCEPTION 'No active proprietor test identity in isolated backup'; END IF;
 PERFORM set_config('request.jwt.claim.sub',v_actor::text,true);

 SELECT id INTO v_cash FROM public.chart_of_accounts WHERE account_code='1110' AND is_active AND is_posting_account;
 SELECT id INTO v_clearing FROM public.chart_of_accounts WHERE account_code='3301' AND is_active AND is_posting_account;
 IF v_cash IS NULL OR v_clearing IS NULL THEN RAISE EXCEPTION 'Required test posting accounts are unavailable'; END IF;

 v_batch := public.create_opening_balance_batch_v1(DATE '2026-12-31','Isolated opening balance test');
 PERFORM public.add_opening_balance_line_v1(v_batch,v_cash,'Verified cash count','cash_count','TEST-CASH-001',100,0);
 PERFORM public.add_opening_balance_line_v1(v_batch,v_clearing,'Opening balance clearing test','other','TEST-CLEAR-001',0,100);

 v_result := public.submit_opening_balance_batch_v1(v_batch);
 IF v_result->>'status' <> 'submitted'
    OR (v_result->>'total_debits')::numeric <> 100
    OR (v_result->>'total_credits')::numeric <> 100 THEN
  RAISE EXCEPTION 'Balanced evidence-backed opening batch did not submit correctly';
 END IF;

 SELECT count(*) INTO v_count FROM public.accounting_opening_balance_lines WHERE batch_id=v_batch;
 IF v_count <> 2 THEN RAISE EXCEPTION 'Opening batch line count is incorrect'; END IF;

 IF EXISTS (SELECT 1 FROM public.journal_entries) THEN
  RAISE EXCEPTION 'Opening balance staging must not create journal entries';
 END IF;
END;
$functional$;

ROLLBACK;
