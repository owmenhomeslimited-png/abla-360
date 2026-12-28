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
