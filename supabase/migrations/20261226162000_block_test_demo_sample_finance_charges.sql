-- ABLA 360: block test/demo/sample charges from entering live finance.
-- Preserve all existing charges and invoices; this only protects future writes.
-- Rewrite the current function definitions in place so all existing validation,
-- role checks, signatures, and grants remain unchanged.

DO $migration$
DECLARE
  v_batch_definition text;
  v_invoice_definition text;
  v_rewritten text;
BEGIN
  v_batch_definition := pg_get_functiondef(
    'public.create_fee_charge_batch(text,text,text,text,text,text,numeric,uuid[],text,date)'::regprocedure
  );

  v_rewritten := regexp_replace(
    v_batch_definition,
    'IF p_amount IS NULL OR p_amount <= 0 THEN[[:space:]]+RAISE EXCEPTION ''Charge amount must be greater than zero.'';[[:space:]]+END IF;',
    $replacement$IF p_amount IS NULL OR p_amount <= 0 THEN
      RAISE EXCEPTION 'Charge amount must be greater than zero.';
    END IF;

    -- ABLA_TEST_CHARGE_SAFEGUARD
    IF lower(coalesce(p_batch_reference, '')) ~ '(^|[^[:alnum:]])(test|demo|sample)([^[:alnum:]]|$)'
       OR lower(coalesce(p_description, '')) ~ '(^|[^[:alnum:]])(test|demo|sample)([^[:alnum:]]|$)' THEN
      RAISE EXCEPTION 'Test, demo or sample charges cannot be added to live pupil accounts.';
    END IF;$replacement$,
    'i'
  );

  IF v_rewritten = v_batch_definition
     OR position('ABLA_TEST_CHARGE_SAFEGUARD' in v_rewritten) = 0 THEN
    RAISE EXCEPTION 'Could not safely locate the fee batch validation point; no changes applied.';
  END IF;

  EXECUTE v_rewritten;

  v_invoice_definition := pg_get_functiondef(
    'public.create_abla_invoice(uuid,text,text,uuid[],date,date)'::regprocedure
  );

  v_rewritten := regexp_replace(
    v_invoice_definition,
    'IF p_due_date IS NOT NULL[[:space:]]+AND p_due_date < p_issue_date THEN[[:space:]]+RAISE EXCEPTION ''Due date cannot be before issue date.'';[[:space:]]+END IF;',
    $replacement$IF p_due_date IS NOT NULL
       AND p_due_date < p_issue_date
    THEN
      RAISE EXCEPTION 'Due date cannot be before issue date.';
    END IF;

    -- ABLA_TEST_INVOICE_SAFEGUARD
    IF EXISTS (
      SELECT 1
      FROM public.fee_charges fc
      LEFT JOIN public.fee_charge_batches b ON b.id = fc.batch_id
      WHERE fc.id = ANY(p_fee_charge_ids)
        AND (
          lower(coalesce(fc.description, '')) ~ '(^|[^[:alnum:]])(test|demo|sample)([^[:alnum:]]|$)'
          OR lower(coalesce(b.batch_reference, '')) ~ '(^|[^[:alnum:]])(test|demo|sample)([^[:alnum:]]|$)'
          OR lower(coalesce(b.description, '')) ~ '(^|[^[:alnum:]])(test|demo|sample)([^[:alnum:]]|$)'
        )
    ) THEN
      RAISE EXCEPTION 'Test, demo or sample charges cannot be invoiced or collected.';
    END IF;$replacement$,
    'i'
  );

  IF v_rewritten = v_invoice_definition
     OR position('ABLA_TEST_INVOICE_SAFEGUARD' in v_rewritten) = 0 THEN
    RAISE EXCEPTION 'Could not safely locate the invoice validation point; no changes applied.';
  END IF;

  EXECUTE v_rewritten;
END
$migration$;
