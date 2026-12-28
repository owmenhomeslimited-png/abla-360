-- Bank and Mobile Money reconciliation regression checks.
DO $$
DECLARE
    validator text := pg_get_functiondef('public.validate_bank_reconciliation_match()'::regprocedure);
    importer text := pg_get_functiondef('public.import_bank_statement_v1(uuid,text,date,date,numeric,numeric,text,text,jsonb)'::regprocedure);
    matcher text := pg_get_functiondef('public.create_bank_reconciliation_match_v1(uuid,uuid,text)'::regprocedure);
BEGIN
    IF position('coa.account_code' IN validator) = 0
       OR position('coa.code' IN validator) > 0 THEN
        RAISE EXCEPTION 'Reconciliation validator does not use the live chart-of-accounts column.';
    END IF;
    IF position('statement_difference' IN importer) = 0
       OR position('5000' IN importer) = 0
       OR position('bank_statement_transactions' IN importer) = 0 THEN
        RAISE EXCEPTION 'Atomic statement import validation is incomplete.';
    END IF;
    IF position('bank_reconciliation_matches' IN matcher) = 0
       OR position('matched_by' IN matcher) = 0 THEN
        RAISE EXCEPTION 'Audited reconciliation match RPC is incomplete.';
    END IF;
    IF has_table_privilege('authenticated','public.bank_statement_imports','INSERT')
       OR has_table_privilege('authenticated','public.bank_statement_transactions','INSERT')
       OR has_table_privilege('authenticated','public.bank_reconciliation_matches','INSERT') THEN
        RAISE EXCEPTION 'Direct finance statement or match writes remain enabled.';
    END IF;
    IF NOT has_function_privilege('authenticated','public.import_bank_statement_v1(uuid,text,date,date,numeric,numeric,text,text,jsonb)','EXECUTE')
       OR NOT has_function_privilege('authenticated','public.create_bank_reconciliation_match_v1(uuid,uuid,text)','EXECUTE') THEN
        RAISE EXCEPTION 'Authenticated finance RPC execution is not granted.';
    END IF;
END;
$$;

BEGIN;

DO $functional$
DECLARE
    v_actor uuid;
    v_guardian uuid;
    v_student uuid;
    v_bank uuid;
    v_payment uuid;
    v_journal_line uuid;
    v_import jsonb;
    v_import_id uuid;
    v_statement_transaction uuid;
    v_match_id uuid;
    v_result jsonb;
    v_duplicate_rejected boolean := false;
BEGIN
    SELECT user_id INTO v_actor
    FROM public.staff_profiles
    WHERE role='proprietor' AND is_active IS TRUE
    ORDER BY created_at
    LIMIT 1;
    IF v_actor IS NULL THEN RAISE EXCEPTION 'No active proprietor identity in isolated backup'; END IF;
    PERFORM set_config('request.jwt.claim.sub',v_actor::text,true);

    SELECT sg.guardian_id,s.id
    INTO v_guardian,v_student
    FROM public.student_guardians sg
    JOIN public.students s ON s.id=sg.student_id
    WHERE s.enrolment_status='Active'
    ORDER BY sg.created_at
    LIMIT 1;
    IF v_guardian IS NULL OR v_student IS NULL THEN
        RAISE EXCEPTION 'An active pupil with a linked guardian is required for bank matching rehearsal.';
    END IF;

    SELECT id INTO v_bank
    FROM public.chart_of_accounts
    WHERE account_code='1121' AND account_type='asset'
      AND is_active IS TRUE AND is_posting_account IS TRUE;
    IF v_bank IS NULL THEN RAISE EXCEPTION 'Approved bank account 1121 is unavailable.'; END IF;

    INSERT INTO public.payments (
        receipt_number,guardian_id,payer_name,payment_method,transaction_reference,
        amount,received_at,recorded_by,deposit_account_id,payment_purpose
    ) VALUES (
        'ABLA-RCPT-ISOLATED-BANK-001',v_guardian,'Rehearsal Parent','bank_transfer','ISOLATED-BANK-001',
        1.00,now(),v_actor,v_bank,'unallocated'
    ) RETURNING id INTO v_payment;

    v_result := public.process_accounting_payment_receipts(50);
    IF COALESCE((v_result->>'failed')::integer,0) <> 0
       OR COALESCE((v_result->>'posted')::integer,0) < 1 THEN
        RAISE EXCEPTION 'Bank-deposited parent receipt did not post: %',v_result;
    END IF;

    SELECT jl.id INTO v_journal_line
    FROM public.journal_entries je
    JOIN public.journal_lines jl ON jl.journal_entry_id=je.id
    WHERE je.source_table='payments'
      AND je.source_record_id=v_payment
      AND je.status='posted'
      AND jl.account_id=v_bank
      AND jl.debit=1.00
      AND jl.credit=0
    LIMIT 1;
    IF v_journal_line IS NULL THEN RAISE EXCEPTION 'Posted bank cashbook line was not created.'; END IF;

    v_import := public.import_bank_statement_v1(
        v_bank,
        'ISOLATED-BANK-STATEMENT-001',
        DATE '2026-12-28',
        DATE '2026-12-28',
        0.00,
        1.00,
        'bank-statement.csv',
        repeat('a',64),
        jsonb_build_array(jsonb_build_object(
            'transaction_date','2026-12-28',
            'description','Incoming parent fee receipt',
            'transaction_reference','ISOLATED-BANK-001',
            'statement_debit',0,
            'statement_credit',1.00,
            'running_balance',1.00,
            'raw_statement_data',jsonb_build_object('date','2026-12-28','credit','1.00')
        ))
    );
    v_import_id := (v_import->>'statement_import_id')::uuid;
    SELECT id INTO v_statement_transaction
    FROM public.bank_statement_transactions
    WHERE statement_import_id=v_import_id
    ORDER BY line_number
    LIMIT 1;
    IF v_statement_transaction IS NULL THEN RAISE EXCEPTION 'Imported statement transaction was not stored.'; END IF;

    v_match_id := public.create_bank_reconciliation_match_v1(
        v_statement_transaction,
        v_journal_line,
        'Isolated bank reconciliation match'
    );
    IF NOT EXISTS (
        SELECT 1 FROM public.bank_reconciliation_matches
        WHERE id=v_match_id
          AND statement_transaction_id=v_statement_transaction
          AND journal_line_id=v_journal_line
          AND match_method='manual'
          AND matched_by=v_actor
    ) THEN RAISE EXCEPTION 'Manual bank reconciliation match was not saved correctly.'; END IF;

    BEGIN
        PERFORM public.import_bank_statement_v1(
            v_bank,
            'ISOLATED-BANK-STATEMENT-001',
            DATE '2026-12-28',
            DATE '2026-12-28',
            0.00,
            1.00,
            'bank-statement.csv',
            repeat('a',64),
            jsonb_build_array(jsonb_build_object(
                'transaction_date','2026-12-28','description','Duplicate import',
                'statement_debit',0,'statement_credit',1.00
            ))
        );
    EXCEPTION WHEN OTHERS THEN
        v_duplicate_rejected := SQLERRM LIKE 'This statement file has already been imported%';
    END;
    IF NOT v_duplicate_rejected THEN
        RAISE EXCEPTION 'Duplicate statement file import was not rejected.';
    END IF;
END;
$functional$;

ROLLBACK;
