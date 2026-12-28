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
       OR position('post_journal_entry' IN expense_definition) = 0 THEN
        RAISE EXCEPTION 'Expense worker is missing its source or journal-posting path.';
    END IF;
END;
$$;
