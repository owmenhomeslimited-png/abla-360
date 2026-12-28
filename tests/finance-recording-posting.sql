-- ABLA 360 finance receipt/expense posting integration rehearsal.
-- Run only against the disposable database restored by the finance CI workflow.
-- Inserts two synthetic records, verifies their posted journals, then rolls back.
BEGIN;

DO $structure$
BEGIN
  IF to_regprocedure('public.process_accounting_payment_receipts(integer)') IS NULL
     OR to_regprocedure('public.process_accounting_school_expenses(integer)') IS NULL THEN
    RAISE EXCEPTION 'Required finance accounting processors are missing';
  END IF;
  IF position(
       'has_staff_role(ARRAY['
       IN pg_get_functiondef('public.process_accounting_school_expenses(integer)'::regprocedure)
     ) = 0
     OR position(
       'has_staff_role(''proprietor'''
       IN pg_get_functiondef('public.process_accounting_school_expenses(integer)'::regprocedure)
     ) > 0 THEN
    RAISE EXCEPTION 'School expense processor must pass an explicit text[] to has_staff_role';
  END IF;
  IF has_function_privilege('anon','public.process_accounting_payment_receipts(integer)','EXECUTE')
     OR has_function_privilege('anon','public.process_accounting_school_expenses(integer)','EXECUTE') THEN
    RAISE EXCEPTION 'Anonymous users must not execute finance accounting processors';
  END IF;
  IF NOT has_function_privilege('authenticated','public.process_accounting_payment_receipts(integer)','EXECUTE')
     OR NOT has_function_privilege('authenticated','public.process_accounting_school_expenses(integer)','EXECUTE') THEN
    RAISE EXCEPTION 'Authenticated finance processor grants are missing';
  END IF;
  IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid='public.payments'::regclass)
     OR NOT (SELECT relrowsecurity FROM pg_class WHERE oid='public.school_expenses'::regclass)
     OR NOT (SELECT relrowsecurity FROM pg_class WHERE oid='public.accounting_event_queue'::regclass)
     OR NOT (SELECT relrowsecurity FROM pg_class WHERE oid='public.journal_entries'::regclass)
     OR NOT (SELECT relrowsecurity FROM pg_class WHERE oid='public.journal_lines'::regclass) THEN
    RAISE EXCEPTION 'A finance posting table has RLS disabled';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.triggers
    WHERE event_object_schema='public'
      AND event_object_table='payments'
      AND trigger_name='trg_accounting_event_capture'
  ) OR NOT EXISTS (
    SELECT 1 FROM information_schema.triggers
    WHERE event_object_schema='public'
      AND event_object_table='school_expenses'
      AND trigger_name='trg_accounting_event_capture'
  ) THEN
    RAISE EXCEPTION 'Finance source event-capture triggers are missing';
  END IF;
END;
$structure$;

DO $functional$
DECLARE
  v_actor uuid;
  v_cash uuid;
  v_expense_account uuid;
  v_payment_id uuid;
  v_expense_id uuid;
  v_payment_result jsonb;
  v_expense_result jsonb;
  v_journal_id uuid;
  v_count integer;
  v_debits numeric;
  v_credits numeric;
BEGIN
  SELECT user_id INTO v_actor
  FROM public.staff_profiles
  WHERE role IN ('proprietor','administrator','finance')
    AND is_active IS TRUE
  ORDER BY CASE role WHEN 'proprietor' THEN 1 WHEN 'administrator' THEN 2 ELSE 3 END, created_at
  LIMIT 1;

  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'No active finance-authorised test identity exists in the isolated backup';
  END IF;

  -- Never let this rehearsal process unrelated historical transactions.
  IF EXISTS (
    SELECT 1 FROM public.accounting_event_queue
    WHERE source_schema='public'
      AND source_table IN ('payments','school_expenses')
      AND event_type IN ('payment_received','school_expense_recorded')
      AND status IN ('pending','failed')
  ) THEN
    RAISE EXCEPTION 'Isolated backup contains unrelated pending finance events; refusing to process them';
  END IF;

  SELECT id INTO v_cash
  FROM public.chart_of_accounts
  WHERE account_code='1110' AND account_type='asset'
    AND is_active IS TRUE AND is_posting_account IS TRUE;
  SELECT id INTO v_expense_account
  FROM public.chart_of_accounts
  WHERE account_code='5201' AND account_type='expense'
    AND is_active IS TRUE AND is_posting_account IS TRUE;

  IF v_cash IS NULL OR v_expense_account IS NULL THEN
    RAISE EXCEPTION 'Required active cash or expense posting account is missing';
  END IF;

  PERFORM pg_catalog.set_config('request.jwt.claim.sub',v_actor::text,true);

  INSERT INTO public.payments (
    receipt_number,payer_name,payment_method,amount,received_at,
    recorded_by,deposit_account_id,payment_purpose
  ) VALUES (
    'ABLA-ISO-RCPT-20261228-001',
    'Isolated accounting rehearsal payer',
    'cash',1.00,'2026-12-15 10:00:00+00',
    v_actor,v_cash,'unallocated'
  ) RETURNING id INTO v_payment_id;

  INSERT INTO public.school_expenses (
    expense_date,category,description,payee,amount,payment_method,
    recorded_by,expense_account_id,paid_from_account_id
  ) VALUES (
    DATE '2026-12-15','teaching_learning',
    'Isolated accounting rehearsal expense',
    'Isolated accounting rehearsal supplier',
    1.00,'cash',v_actor,v_expense_account,v_cash
  ) RETURNING id INTO v_expense_id;

  IF NOT EXISTS (
    SELECT 1 FROM public.accounting_event_queue
    WHERE source_table='payments' AND source_record_id=v_payment_id
      AND event_type='payment_received' AND status='pending'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.accounting_event_queue
    WHERE source_table='school_expenses' AND source_record_id=v_expense_id
      AND event_type='school_expense_recorded' AND status='pending'
  ) THEN
    RAISE EXCEPTION 'A newly recorded transaction did not enter the accounting event queue';
  END IF;

  v_payment_result := public.process_accounting_payment_receipts(50);
  v_expense_result := public.process_accounting_school_expenses(50);

  IF coalesce((v_payment_result->>'posted')::integer,0) < 1
     OR coalesce((v_payment_result->>'failed')::integer,0) <> 0 THEN
    RAISE EXCEPTION 'Payment receipt did not post cleanly: %',v_payment_result;
  END IF;
  IF coalesce((v_expense_result->>'processed')::integer,0) < 1
     OR coalesce((v_expense_result->>'failed')::integer,0) <> 0 THEN
    RAISE EXCEPTION 'School expense did not post cleanly: %',v_expense_result;
  END IF;

  SELECT id INTO v_journal_id
  FROM public.journal_entries
  WHERE source_schema='public' AND source_table='payments'
    AND source_record_id=v_payment_id AND status='posted';
  IF v_journal_id IS NULL THEN
    RAISE EXCEPTION 'Posted payment journal is missing';
  END IF;

  SELECT count(*),coalesce(sum(debit),0),coalesce(sum(credit),0)
  INTO v_count,v_debits,v_credits
  FROM public.journal_lines WHERE journal_entry_id=v_journal_id;
  IF v_count < 2 OR v_debits <> v_credits OR v_debits <> 1.00 THEN
    RAISE EXCEPTION 'Payment journal is not balanced: lines %, debits %, credits %',v_count,v_debits,v_credits;
  END IF;

  SELECT id INTO v_journal_id
  FROM public.journal_entries
  WHERE source_schema='public' AND source_table='school_expenses'
    AND source_record_id=v_expense_id AND status='posted';
  IF v_journal_id IS NULL THEN
    RAISE EXCEPTION 'Posted school-expense journal is missing';
  END IF;

  SELECT count(*),coalesce(sum(debit),0),coalesce(sum(credit),0)
  INTO v_count,v_debits,v_credits
  FROM public.journal_lines WHERE journal_entry_id=v_journal_id;
  IF v_count < 2 OR v_debits <> v_credits OR v_debits <> 1.00 THEN
    RAISE EXCEPTION 'Expense journal is not balanced: lines %, debits %, credits %',v_count,v_debits,v_credits;
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.accounting_event_queue
    WHERE source_record_id IN (v_payment_id,v_expense_id)
      AND status <> 'processed'
  ) THEN
    RAISE EXCEPTION 'A tested finance event did not reach processed status';
  END IF;
END;
$functional$;

ROLLBACK;
