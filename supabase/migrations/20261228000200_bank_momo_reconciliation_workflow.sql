-- Secure, atomic bank and Mobile Money statement import and manual matching.
-- Finance staff can read the records but all writes pass through audited RPCs.
CREATE OR REPLACE FUNCTION public.import_bank_statement_v1(
    p_account_id uuid,
    p_statement_reference text,
    p_statement_start_date date,
    p_statement_end_date date,
    p_opening_balance numeric,
    p_closing_balance numeric,
    p_source_file_name text,
    p_source_file_hash text,
    p_transactions jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
    v_actor uuid := auth.uid();
    v_account_code text;
    v_count integer;
    v_total_debits numeric(14,2) := 0;
    v_total_credits numeric(14,2) := 0;
    v_calculated_closing numeric(14,2);
    v_difference numeric(14,2);
    v_import_id uuid;
    v_item jsonb;
    v_line integer;
    v_date date;
    v_value_date date;
    v_description text;
    v_reference text;
    v_debit numeric(14,2);
    v_credit numeric(14,2);
    v_running_balance numeric(14,2);
BEGIN
    IF v_actor IS NULL
       OR NOT public.has_staff_role(ARRAY['proprietor','administrator','finance']::text[]) THEN
        RAISE EXCEPTION 'Only authorised finance staff can import statements.';
    END IF;

    IF p_account_id IS NULL
       OR p_statement_reference IS NULL
       OR length(btrim(p_statement_reference)) NOT BETWEEN 2 AND 160
       OR p_statement_start_date IS NULL
       OR p_statement_end_date IS NULL
       OR p_statement_end_date < p_statement_start_date
       OR p_opening_balance IS NULL
       OR p_closing_balance IS NULL
       OR p_source_file_name IS NULL
       OR length(btrim(p_source_file_name)) NOT BETWEEN 1 AND 255
       OR p_source_file_hash IS NULL
       OR p_source_file_hash !~ '^[0-9a-fA-F]{64}$'
       OR jsonb_typeof(p_transactions) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION 'Statement header or transaction data is incomplete.';
    END IF;

    SELECT coa.account_code
    INTO v_account_code
    FROM public.chart_of_accounts coa
    WHERE coa.id = p_account_id
      AND coa.account_type = 'asset'
      AND coa.is_active IS TRUE
      AND coa.is_posting_account IS TRUE
      AND coa.account_code IN ('1121','1122','1131','1132');

    IF v_account_code IS NULL THEN
        RAISE EXCEPTION 'Choose an active approved bank or Mobile Money account.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.bank_statement_imports bi
        WHERE bi.account_id = p_account_id
          AND bi.source_file_hash = lower(p_source_file_hash)
    ) THEN
        RAISE EXCEPTION 'This statement file has already been imported for this account.';
    END IF;

    v_count := jsonb_array_length(p_transactions);
    IF v_count < 1 OR v_count > 5000 THEN
        RAISE EXCEPTION 'A statement must contain between 1 and 5000 transactions.';
    END IF;

    FOR v_item, v_line IN
        SELECT item, ordinality::integer
        FROM jsonb_array_elements(p_transactions) WITH ORDINALITY AS x(item, ordinality)
    LOOP
        v_date := NULLIF(v_item->>'transaction_date','')::date;
        v_value_date := NULLIF(v_item->>'value_date','')::date;
        v_description := NULLIF(btrim(v_item->>'description'),'');
        v_reference := NULLIF(btrim(v_item->>'transaction_reference'),'');
        v_debit := COALESCE(NULLIF(v_item->>'statement_debit','')::numeric,0);
        v_credit := COALESCE(NULLIF(v_item->>'statement_credit','')::numeric,0);
        v_running_balance := NULLIF(v_item->>'running_balance','')::numeric;

        IF v_date IS NULL
           OR v_date < p_statement_start_date
           OR v_date > p_statement_end_date
           OR v_description IS NULL
           OR length(v_description) > 500
           OR v_debit < 0
           OR v_credit < 0
           OR NOT ((v_debit > 0 AND v_credit = 0) OR (v_credit > 0 AND v_debit = 0)) THEN
            RAISE EXCEPTION 'Statement line % has an invalid date, description or debit/credit amount.', v_line;
        END IF;

        IF v_reference IS NOT NULL AND length(v_reference) > 160 THEN
            RAISE EXCEPTION 'Statement line % has an overlong transaction reference.', v_line;
        END IF;

        v_total_debits := v_total_debits + v_debit;
        v_total_credits := v_total_credits + v_credit;
    END LOOP;

    v_calculated_closing := p_opening_balance + v_total_credits - v_total_debits;
    v_difference := p_closing_balance - v_calculated_closing;

    IF abs(v_difference) > 0.01 THEN
        RAISE EXCEPTION 'Statement closing balance does not reconcile. Difference: %', v_difference;
    END IF;

    INSERT INTO public.bank_statement_imports (
        account_id, statement_reference, statement_start_date, statement_end_date,
        opening_balance, closing_balance, currency, source_file_name, source_file_hash, imported_by
    )
    VALUES (
        p_account_id, btrim(p_statement_reference), p_statement_start_date, p_statement_end_date,
        p_opening_balance, p_closing_balance, 'GHS', btrim(p_source_file_name), lower(p_source_file_hash), v_actor
    )
    RETURNING id INTO v_import_id;

    FOR v_item, v_line IN
        SELECT item, ordinality::integer
        FROM jsonb_array_elements(p_transactions) WITH ORDINALITY AS x(item, ordinality)
    LOOP
        INSERT INTO public.bank_statement_transactions (
            statement_import_id, line_number, transaction_date, value_date, description,
            transaction_reference, statement_debit, statement_credit, running_balance, raw_statement_data
        )
        VALUES (
            v_import_id,
            v_line,
            NULLIF(v_item->>'transaction_date','')::date,
            NULLIF(v_item->>'value_date','')::date,
            btrim(v_item->>'description'),
            NULLIF(btrim(v_item->>'transaction_reference'),''),
            COALESCE(NULLIF(v_item->>'statement_debit','')::numeric,0),
            COALESCE(NULLIF(v_item->>'statement_credit','')::numeric,0),
            NULLIF(v_item->>'running_balance','')::numeric,
            COALESCE(v_item->'raw_statement_data',v_item)
        );
    END LOOP;

    RETURN pg_catalog.jsonb_build_object(
        'status','imported',
        'statement_import_id',v_import_id,
        'transaction_count',v_count,
        'total_debits',v_total_debits,
        'total_credits',v_total_credits,
        'calculated_closing_balance',v_calculated_closing,
        'statement_difference',v_difference,
        'currency','GHS'
    );
END;
$function$;

CREATE OR REPLACE FUNCTION public.create_bank_reconciliation_match_v1(
    p_statement_transaction_id uuid,
    p_journal_line_id uuid,
    p_notes text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
    v_actor uuid := auth.uid();
    v_match_id uuid;
BEGIN
    IF v_actor IS NULL
       OR NOT public.has_staff_role(ARRAY['proprietor','administrator','finance']::text[]) THEN
        RAISE EXCEPTION 'Only authorised finance staff can create reconciliation matches.';
    END IF;

    IF p_statement_transaction_id IS NULL OR p_journal_line_id IS NULL
       OR (p_notes IS NOT NULL AND length(btrim(p_notes)) NOT BETWEEN 2 AND 500) THEN
        RAISE EXCEPTION 'Choose a statement transaction and cashbook line; notes must be 2 to 500 characters when supplied.';
    END IF;

    INSERT INTO public.bank_reconciliation_matches (
        statement_transaction_id, journal_line_id, match_method, notes, matched_by
    )
    VALUES (
        p_statement_transaction_id, p_journal_line_id, 'manual', NULLIF(btrim(p_notes),''), v_actor
    )
    RETURNING id INTO v_match_id;

    RETURN v_match_id;
END;
$function$;

-- Correct the live column name used by the existing reconciliation validation trigger.
CREATE OR REPLACE FUNCTION public.validate_bank_reconciliation_match()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_statement public.bank_statement_transactions%ROWTYPE;
    v_statement_account_id uuid;
    v_line public.journal_lines%ROWTYPE;
    v_journal_status text;
    v_account_code text;
BEGIN
    IF auth.uid() IS NULL
       OR NOT public.has_staff_role(
           ARRAY['proprietor','administrator','finance']
       )
    THEN
        RAISE EXCEPTION
            'Only authorised finance staff can create reconciliation matches.';
    END IF;

    IF NEW.matched_by IS DISTINCT FROM auth.uid() THEN
        RAISE EXCEPTION
            'The matching user must be the authenticated user.';
    END IF;

    SELECT st.*
    INTO v_statement
    FROM public.bank_statement_transactions st
    WHERE st.id = NEW.statement_transaction_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Statement transaction does not exist.';
    END IF;

    SELECT bi.account_id
    INTO v_statement_account_id
    FROM public.bank_statement_imports bi
    WHERE bi.id = v_statement.statement_import_id;

    SELECT jl.*
    INTO v_line
    FROM public.journal_lines jl
    WHERE jl.id = NEW.journal_line_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Cashbook journal line does not exist.';
    END IF;

    SELECT je.status
    INTO v_journal_status
    FROM public.journal_entries je
    WHERE je.id = v_line.journal_entry_id
    FOR UPDATE;

    IF v_journal_status IS DISTINCT FROM 'posted' THEN
        RAISE EXCEPTION
            'Only posted journal lines can be reconciled.';
    END IF;

    SELECT coa.account_code
    INTO v_account_code
    FROM public.chart_of_accounts coa
    WHERE coa.id = v_line.account_id;

    IF v_line.account_id IS DISTINCT FROM
       v_statement_account_id
    THEN
        RAISE EXCEPTION
            'Statement and cashbook accounts do not match.';
    END IF;

    IF v_account_code NOT IN ('1121','1122','1131','1132') THEN
        RAISE EXCEPTION
            'Only approved bank and Mobile Money accounts can be reconciled.';
    END IF;

    IF v_statement.statement_debit
       IS DISTINCT FROM v_line.credit
       OR
       v_statement.statement_credit
       IS DISTINCT FROM v_line.debit
    THEN
        RAISE EXCEPTION
            'Statement transaction amounts do not match the cashbook journal line.';
    END IF;

    NEW.matched_at := now();

    RETURN NEW;
END;
$function$;

-- Restrict writes to the audited RPCs; keep finance reads available.
DROP POLICY IF EXISTS bank_statement_imports_finance_insert ON public.bank_statement_imports;
DROP POLICY IF EXISTS bank_statement_transactions_finance_insert ON public.bank_statement_transactions;
DROP POLICY IF EXISTS bank_reconciliation_matches_finance_insert ON public.bank_reconciliation_matches;

REVOKE INSERT, UPDATE, DELETE ON public.bank_statement_imports FROM PUBLIC, anon, authenticated;
REVOKE INSERT, UPDATE, DELETE ON public.bank_statement_transactions FROM PUBLIC, anon, authenticated;
REVOKE INSERT, UPDATE, DELETE ON public.bank_reconciliation_matches FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.bank_statement_imports, public.bank_statement_transactions, public.bank_reconciliation_matches TO authenticated;

REVOKE ALL ON FUNCTION public.import_bank_statement_v1(uuid,text,date,date,numeric,numeric,text,text,jsonb) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.create_bank_reconciliation_match_v1(uuid,uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.import_bank_statement_v1(uuid,text,date,date,numeric,numeric,text,text,jsonb) TO authenticated;
GRANT EXECUTE ON FUNCTION public.create_bank_reconciliation_match_v1(uuid,uuid,text) TO authenticated;

COMMENT ON FUNCTION public.import_bank_statement_v1(uuid,text,date,date,numeric,numeric,text,text,jsonb) IS
 'Atomically imports a GHS bank or Mobile Money statement after validating account, period, transactions and closing balance.';
COMMENT ON FUNCTION public.create_bank_reconciliation_match_v1(uuid,uuid,text) IS
 'Creates an audited manual reconciliation match; the attached validation trigger checks posted journal status, account and exact debit/credit amounts.';
