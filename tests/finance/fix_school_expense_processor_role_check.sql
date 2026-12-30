-- Isolated forward patch for the school-expense accounting worker.
-- The live function called has_staff_role(text) even though the helper accepts text[].
-- This replacement preserves the worker's existing accounting logic and role boundary.

CREATE OR REPLACE FUNCTION public.process_accounting_school_expenses(
    p_limit integer DEFAULT 50
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
    v_event public.accounting_event_queue%ROWTYPE;
    v_expense public.school_expenses%ROWTYPE;

    v_period_id uuid;
    v_year_id uuid;
    v_journal_id uuid;

    v_existing_count integer;
    v_existing_status text;
    v_period_count integer;

    v_expense_valid boolean;
    v_payment_valid boolean;

    v_error text;

    v_processed integer := 0;
    v_already_processed integer := 0;
    v_ignored integer := 0;
    v_failed integer := 0;
BEGIN
    IF auth.uid() IS NULL
       OR NOT public.has_staff_role(
           ARRAY['proprietor', 'administrator', 'finance']::text[]
       )
    THEN
        RAISE EXCEPTION 'You are not authorised to process school expenses.';
    END IF;

    IF p_limit IS NULL OR p_limit < 1 OR p_limit > 100 THEN
        RAISE EXCEPTION 'Batch limit must be between 1 and 100.';
    END IF;

    FOR v_event IN
        SELECT q.*
        FROM public.accounting_event_queue q
        WHERE q.source_schema = 'public'
          AND q.source_table = 'school_expenses'
          AND q.event_type = 'school_expense_recorded'
          AND q.status IN ('pending', 'failed')
          AND q.available_at <= now()
        ORDER BY q.created_at, q.id
        LIMIT p_limit
        FOR UPDATE SKIP LOCKED
    LOOP
        UPDATE public.accounting_event_queue
        SET
            status = 'processing',
            attempts = attempts + 1,
            locked_at = now(),
            locked_by = auth.uid(),
            last_error = NULL
        WHERE id = v_event.id;

        BEGIN
            IF public.is_accounting_source_excluded(
                'school_expenses',
                v_event.source_record_id
            ) THEN
                UPDATE public.accounting_event_queue
                SET
                    status = 'ignored',
                    processed_at = now(),
                    locked_at = NULL,
                    locked_by = NULL,
                    last_error = 'Source excluded from accounting.'
                WHERE id = v_event.id;

                v_ignored := v_ignored + 1;
                CONTINUE;
            END IF;

            SELECT *
            INTO v_expense
            FROM public.school_expenses
            WHERE id = v_event.source_record_id;

            IF NOT FOUND THEN
                RAISE EXCEPTION 'Source school expense record was not found.';
            END IF;

            IF v_expense.amount IS NULL
               OR v_expense.amount <= 0
               OR v_expense.expense_date IS NULL
               OR v_expense.expense_account_id IS NULL
               OR v_expense.paid_from_account_id IS NULL
            THEN
                RAISE EXCEPTION 'School expense contains incomplete or invalid accounting information.';
            END IF;

            SELECT EXISTS (
                SELECT 1
                FROM public.chart_of_accounts coa
                WHERE coa.id = v_expense.expense_account_id
                  AND coa.account_type = 'expense'
                  AND coa.is_active = true
                  AND coa.is_posting_account = true
            )
            INTO v_expense_valid;

            SELECT EXISTS (
                SELECT 1
                FROM public.chart_of_accounts coa
                WHERE coa.id = v_expense.paid_from_account_id
                  AND coa.account_type = 'asset'
                  AND coa.is_active = true
                  AND coa.is_posting_account = true
                  AND coa.account_code IN (
                      '1110', '1121', '1122',
                      '1131', '1132', '1140'
                  )
            )
            INTO v_payment_valid;

            IF NOT v_expense_valid THEN
                RAISE EXCEPTION 'Expense account is not an active posting expense account.';
            END IF;

            IF NOT v_payment_valid THEN
                RAISE EXCEPTION 'Payment account is not a valid active posting asset account.';
            END IF;

            SELECT COUNT(*)
            INTO v_existing_count
            FROM public.journal_entries
            WHERE source_schema = 'public'
              AND source_table = 'school_expenses'
              AND source_record_id = v_expense.id;

            IF v_existing_count > 1 THEN
                RAISE EXCEPTION 'Multiple journals exist for this expense. Manual reconciliation required.';
            END IF;

            IF v_existing_count = 1 THEN
                SELECT id, status
                INTO v_journal_id, v_existing_status
                FROM public.journal_entries
                WHERE source_schema = 'public'
                  AND source_table = 'school_expenses'
                  AND source_record_id = v_expense.id
                LIMIT 1;

                IF v_existing_status = 'posted' THEN
                    UPDATE public.accounting_event_queue
                    SET
                        status = 'processed',
                        journal_entry_id = v_journal_id,
                        processed_at = now(),
                        locked_at = NULL,
                        locked_by = NULL,
                        last_error = NULL
                    WHERE id = v_event.id;

                    v_already_processed := v_already_processed + 1;
                    CONTINUE;
                ELSE
                    RAISE EXCEPTION 'An existing non-posted expense journal requires manual reconciliation.';
                END IF;
            END IF;

            SELECT COUNT(*)
            INTO v_period_count
            FROM public.accounting_periods ap
            JOIN public.accounting_years ay
              ON ay.id = ap.accounting_year_id
            WHERE v_expense.expense_date BETWEEN ap.start_date AND ap.end_date
              AND v_expense.expense_date BETWEEN ay.start_date AND ay.end_date
              AND ap.status = 'open'
              AND ay.status = 'open';

            IF v_period_count <> 1 THEN
                RAISE EXCEPTION
                    'Expected exactly one open accounting period for expense date %, found %.',
                    v_expense.expense_date,
                    v_period_count;
            END IF;

            SELECT ap.id, ay.id
            INTO v_period_id, v_year_id
            FROM public.accounting_periods ap
            JOIN public.accounting_years ay
              ON ay.id = ap.accounting_year_id
            WHERE v_expense.expense_date BETWEEN ap.start_date AND ap.end_date
              AND v_expense.expense_date BETWEEN ay.start_date AND ay.end_date
              AND ap.status = 'open'
              AND ay.status = 'open';

            INSERT INTO public.journal_entries (
                accounting_year_id,
                accounting_period_id,
                journal_date,
                description,
                status,
                source_schema,
                source_table,
                source_record_id,
                created_by
            )
            VALUES (
                v_year_id,
                v_period_id,
                v_expense.expense_date,
                'School expense: ' ||
                    COALESCE(
                        NULLIF(v_expense.payee, ''),
                        NULLIF(v_expense.description, ''),
                        v_expense.category
                    ),
                'draft',
                'public',
                'school_expenses',
                v_expense.id,
                auth.uid()
            )
            RETURNING id INTO v_journal_id;

            INSERT INTO public.journal_lines (
                journal_entry_id,
                line_number,
                account_id,
                description,
                debit,
                credit
            )
            VALUES
            (
                v_journal_id,
                1,
                v_expense.expense_account_id,
                'School expense: ' || v_expense.category,
                v_expense.amount,
                0
            ),
            (
                v_journal_id,
                2,
                v_expense.paid_from_account_id,
                'Payment for school expense',
                0,
                v_expense.amount
            );

            PERFORM public.post_journal_entry(v_journal_id);

            UPDATE public.accounting_event_queue
            SET
                status = 'processed',
                journal_entry_id = v_journal_id,
                processed_at = now(),
                locked_at = NULL,
                locked_by = NULL,
                last_error = NULL
            WHERE id = v_event.id;

            v_processed := v_processed + 1;

        EXCEPTION WHEN OTHERS THEN
            GET STACKED DIAGNOSTICS
                v_error = MESSAGE_TEXT;

            UPDATE public.accounting_event_queue
            SET
                status = 'failed',
                available_at = now() + interval '5 minutes',
                locked_at = NULL,
                locked_by = NULL,
                last_error = v_error
            WHERE id = v_event.id;

            v_failed := v_failed + 1;
        END;
    END LOOP;

    RETURN jsonb_build_object(
        'status', 'completed',
        'posted', v_processed,
        'already_processed', v_already_processed,
        'ignored', v_ignored,
        'failed', v_failed
    );
END;
$function$;

REVOKE ALL ON FUNCTION public.process_accounting_school_expenses(integer)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.process_accounting_school_expenses(integer)
TO authenticated;
