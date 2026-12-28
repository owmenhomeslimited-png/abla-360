-- Regression checks for receipt-purpose accounting support.
-- Executed only against the disposable encrypted-backup rehearsal database.
DO $$
DECLARE
    receipt_definition text := pg_get_functiondef('public.process_accounting_payment_receipts(integer)'::regprocedure);
    allocation_definition text := pg_get_functiondef('public.process_accounting_payment_allocations(integer)'::regprocedure);
    expense_definition text := pg_get_functiondef('public.process_accounting_school_expenses(integer)'::regprocedure);
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname='payments_parent_fee_guardian_required'
          AND conrelid='public.payments'::regclass
          AND convalidated IS TRUE
    ) THEN
        RAISE EXCEPTION 'Parent fee receipt guardian-link constraint is missing or unvalidated.';
    END IF;
    IF public.get_payment_purpose_liability_account_code('unallocated') <> '2402'
       OR public.get_payment_purpose_liability_account_code('advance_school_fees') <> '2401' THEN
        RAISE EXCEPTION 'Payment purpose liability account mapping is incorrect.';
    END IF;
    IF position('advance_school_fees' IN receipt_definition) = 0
       OR position('get_payment_purpose_liability_account_code' IN receipt_definition) = 0 THEN
        RAISE EXCEPTION 'Receipt worker does not support advance school-fee liability posting.';
    END IF;
    IF position('advance_school_fees' IN allocation_definition) = 0
       OR position('get_payment_purpose_liability_account_code' IN allocation_definition) = 0 THEN
        RAISE EXCEPTION 'Allocation worker does not release advance school-fee liabilities.';
    END IF;
    IF position('school_expenses' IN expense_definition) = 0
       OR position('post_journal_entry' IN expense_definition) = 0
       OR position('has_staff_role(ARRAY[' IN expense_definition) = 0 THEN
        RAISE EXCEPTION 'Expense worker is missing its source, journal-posting path or valid staff-role guard.';
    END IF;
END;
$$;

BEGIN;

DO $functional$
DECLARE
    v_actor uuid;
    v_student uuid;
    v_guardian uuid;
    v_cash uuid;
    v_expense_account uuid;
    v_charge_advance uuid;
    v_charge_unallocated uuid;
    v_payment_advance uuid;
    v_payment_unallocated uuid;
    v_allocation_advance uuid;
    v_allocation_unallocated uuid;
    v_expense uuid;
    v_result jsonb;
    v_count integer;
BEGIN
    SELECT user_id INTO v_actor
    FROM public.staff_profiles
    WHERE role='proprietor' AND is_active IS TRUE
    ORDER BY created_at
    LIMIT 1;
    IF v_actor IS NULL THEN RAISE EXCEPTION 'No active proprietor identity in isolated backup'; END IF;
    PERFORM set_config('request.jwt.claim.sub',v_actor::text,true);

    SELECT sg.student_id,sg.guardian_id
    INTO v_student,v_guardian
    FROM public.student_guardians sg
    JOIN public.students s ON s.id=sg.student_id
    WHERE s.enrolment_status='Active'
    ORDER BY sg.created_at
    LIMIT 1;
    IF v_student IS NULL OR v_guardian IS NULL THEN
        RAISE EXCEPTION 'An active pupil with a linked guardian is required for the isolated allocation rehearsal.';
    END IF;

    SELECT id INTO v_cash
    FROM public.chart_of_accounts
    WHERE account_code='1110' AND is_active IS TRUE AND is_posting_account IS TRUE;
    SELECT id INTO v_expense_account
    FROM public.chart_of_accounts
    WHERE account_type='expense' AND is_active IS TRUE AND is_posting_account IS TRUE
    ORDER BY account_code
    LIMIT 1;
    IF v_cash IS NULL OR v_expense_account IS NULL THEN
        RAISE EXCEPTION 'Required cash or expense posting account is unavailable.';
    END IF;

    INSERT INTO public.fee_charges (
        student_id,charge_category,description,academic_year,term,amount,due_date,created_by
    ) VALUES (
        v_student,'tuition','Tuition fee Term 1 opening rehearsal','2026/2027','First Term',1.00,DATE '2026-12-31',v_actor
    ) RETURNING id INTO v_charge_advance;

    INSERT INTO public.fee_charges (
        student_id,charge_category,description,academic_year,term,amount,due_date,created_by
    ) VALUES (
        v_student,'tuition','Tuition fee Term 1 additional rehearsal','2026/2027','First Term',2.00,DATE '2026-12-31',v_actor
    ) RETURNING id INTO v_charge_unallocated;

    v_result := public.process_accounting_fee_charges(50);
    IF COALESCE((v_result->>'failed')::integer,0) <> 0
       OR COALESCE((v_result->>'posted')::integer,0) < 2 THEN
        RAISE EXCEPTION 'Fee charge worker did not post both rehearsal charges: %',v_result;
    END IF;

    INSERT INTO public.payments (
        receipt_number,guardian_id,payer_name,payment_method,transaction_reference,
        amount,received_at,recorded_by,deposit_account_id,payment_purpose
    ) VALUES (
        'ABLA-RCPT-ISOLATED-ADV-001',v_guardian,'Rehearsal Parent','cash','ISOLATED-ADV-001',
        1.00,now(),v_actor,v_cash,'advance_school_fees'
    ) RETURNING id INTO v_payment_advance;

    INSERT INTO public.payments (
        receipt_number,guardian_id,payer_name,payment_method,transaction_reference,
        amount,received_at,recorded_by,deposit_account_id,payment_purpose
    ) VALUES (
        'ABLA-RCPT-ISOLATED-UNALLOC-002',v_guardian,'Rehearsal Parent','cash','ISOLATED-UNALLOC-002',
        2.00,now(),v_actor,v_cash,'unallocated'
    ) RETURNING id INTO v_payment_unallocated;

    v_result := public.process_accounting_payment_receipts(50);
    IF COALESCE((v_result->>'failed')::integer,0) <> 0
       OR COALESCE((v_result->>'posted')::integer,0) < 2 THEN
        RAISE EXCEPTION 'Payment receipt worker did not post both purposes: %',v_result;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.journal_entries je
        JOIN public.journal_lines jl ON jl.journal_entry_id=je.id
        JOIN public.chart_of_accounts coa ON coa.id=jl.account_id
        WHERE je.source_table='payments'
          AND je.source_record_id=v_payment_advance
          AND je.status='posted'
          AND coa.account_code='2401'
          AND jl.credit=1.00
    ) THEN RAISE EXCEPTION 'Advance school-fee receipt did not credit liability account 2401.'; END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.journal_entries je
        JOIN public.journal_lines jl ON jl.journal_entry_id=je.id
        JOIN public.chart_of_accounts coa ON coa.id=jl.account_id
        WHERE je.source_table='payments'
          AND je.source_record_id=v_payment_unallocated
          AND je.status='posted'
          AND coa.account_code='2402'
          AND jl.credit=2.00
    ) THEN RAISE EXCEPTION 'Unallocated parent receipt did not credit liability account 2402.'; END IF;

    INSERT INTO public.payment_allocations(payment_id,charge_id,amount)
    VALUES (v_payment_advance,v_charge_advance,1.00) RETURNING id INTO v_allocation_advance;

    INSERT INTO public.payment_allocations(payment_id,charge_id,amount)
    VALUES (v_payment_unallocated,v_charge_unallocated,2.00) RETURNING id INTO v_allocation_unallocated;

    v_result := public.process_accounting_payment_allocations(50);
    IF COALESCE((v_result->>'failed')::integer,0) <> 0
       OR COALESCE((v_result->>'posted')::integer,0) < 2 THEN
        RAISE EXCEPTION 'Payment allocation worker did not post both payment purposes: %',v_result;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.journal_entries je
        JOIN public.journal_lines jl ON jl.journal_entry_id=je.id
        JOIN public.chart_of_accounts coa ON coa.id=jl.account_id
        WHERE je.source_table='payment_allocations'
          AND je.source_record_id IN (SELECT id FROM public.payment_allocations WHERE payment_id=v_payment_advance)
          AND je.status='posted'
          AND coa.account_code='2401'
          AND jl.debit=1.00
    ) THEN RAISE EXCEPTION 'Advance school-fee allocation did not release liability account 2401.'; END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.journal_entries je
        JOIN public.journal_lines jl ON jl.journal_entry_id=je.id
        JOIN public.chart_of_accounts coa ON coa.id=jl.account_id
        WHERE je.source_table='payment_allocations'
          AND je.source_record_id IN (SELECT id FROM public.payment_allocations WHERE payment_id=v_payment_unallocated)
          AND je.status='posted'
          AND coa.account_code='2402'
          AND jl.debit=2.00
    ) THEN RAISE EXCEPTION 'Unallocated payment allocation did not release liability account 2402.'; END IF;

    INSERT INTO public.school_expenses (
        expense_date,category,description,payee,amount,payment_method,
        transaction_reference,receipt_reference,recorded_by,expense_account_id,paid_from_account_id
    ) VALUES (
        DATE '2026-12-28','maintenance','Routine maintenance rehearsal','Local Supplier',0.50,'cash',
        'ISOLATED-EXP-001','VOUCHER-ISOLATED-001',v_actor,v_expense_account,v_cash
    ) RETURNING id INTO v_expense;

    v_result := public.process_accounting_school_expenses(50);
    IF COALESCE((v_result->>'failed')::integer,0) <> 0
       OR COALESCE((v_result->>'posted')::integer,0) < 1 THEN
        RAISE EXCEPTION 'School expense worker did not post the isolated expense: %',v_result;
    END IF;

    SELECT count(*) INTO v_count
    FROM public.journal_entries
    WHERE source_table='school_expenses' AND source_record_id=v_expense AND status='posted';
    IF v_count <> 1 THEN RAISE EXCEPTION 'Expense posting was not uniquely confirmed.'; END IF;

    IF EXISTS (
        SELECT 1
        FROM public.journal_entries je
        JOIN public.journal_lines jl ON jl.journal_entry_id=je.id
        WHERE je.source_record_id IN (v_payment_advance,v_payment_unallocated,v_charge_advance,v_charge_unallocated,v_allocation_advance,v_allocation_unallocated,v_expense)
        GROUP BY je.id
        HAVING sum(jl.debit) <> sum(jl.credit)
    ) THEN RAISE EXCEPTION 'An isolated finance journal is not balanced.'; END IF;
END;
$functional$;

ROLLBACK;
