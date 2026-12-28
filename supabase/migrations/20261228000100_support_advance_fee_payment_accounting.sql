-- Support both receipt classifications while preserving their separate liability accounts.
-- Unallocated parent payments stay in 2402; advance school-fee payments stay in 2401
-- until a valid pupil fee allocation releases the liability.
CREATE OR REPLACE FUNCTION public.process_accounting_payment_receipts(p_limit integer DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
r record;
v_attempted integer := 0;
v_posted integer := 0;
v_failed integer := 0;

v_amount numeric(12,2);
v_deposit_account_id uuid;
v_liability_account_id uuid;
v_payment_date date;

v_period_count integer;
v_year_id uuid;
v_period_id uuid;

v_journal_id uuid;
v_existing_journal_id uuid;
v_existing_status text;
v_posting_result jsonb;
v_error text;
BEGIN
IF auth.uid() IS NULL
OR NOT public.has_staff_role(
ARRAY['proprietor', 'administrator', 'finance']::text[]
) THEN
RAISE EXCEPTION 'Not authorised to process accounting events.';
END IF;

IF p_limit IS NULL OR p_limit < 1 OR p_limit > 100 THEN
RAISE EXCEPTION 'Batch limit must be between 1 and 100.';
END IF;

FOR r IN
SELECT q.*
FROM public.accounting_event_queue q
WHERE q.source_schema = 'public'
AND q.source_table = 'payments'
AND q.event_type = 'payment_received'
AND q.status IN ('pending', 'failed')
AND q.available_at <= now()
AND q.event_data ->> 'payment_purpose' IN ('unallocated', 'advance_school_fees')
ORDER BY q.created_at, q.id
LIMIT p_limit
FOR UPDATE SKIP LOCKED
LOOP
v_attempted := v_attempted + 1;

UPDATE public.accounting_event_queue
SET status = 'processing',
attempts = attempts + 1,
locked_at = now(),
locked_by = auth.uid(),
last_error = NULL
WHERE id = r.id;

BEGIN
v_amount := (r.event_data ->> 'amount')::numeric;
v_deposit_account_id :=
(r.event_data ->> 'deposit_account_id')::uuid;

v_payment_date :=
(r.event_data ->> 'received_at')::timestamptz::date;

IF v_amount IS NULL OR v_amount <= 0
OR v_deposit_account_id IS NULL
OR v_payment_date IS NULL THEN
RAISE EXCEPTION 'Invalid payment event data.';
END IF;

IF NOT EXISTS (
SELECT 1
FROM public.chart_of_accounts
WHERE id = v_deposit_account_id
AND is_active = true
AND is_posting_account = true
) THEN
RAISE EXCEPTION
'Payment receiving account is inactive or invalid.';
END IF;

SELECT id
INTO v_liability_account_id
FROM public.chart_of_accounts
WHERE account_code = public.get_payment_purpose_liability_account_code(r.event_data ->> 'payment_purpose')
AND is_active = true
AND is_posting_account = true;

IF NOT FOUND THEN
RAISE EXCEPTION
'Payment purpose liability account is unavailable.';
END IF;

SELECT COUNT(*)::integer
INTO v_period_count
FROM public.accounting_periods p
JOIN public.accounting_years y
ON y.id = p.accounting_year_id
WHERE p.status = 'open'
AND y.status = 'open'
AND v_payment_date BETWEEN p.start_date AND p.end_date
AND v_payment_date BETWEEN y.start_date AND y.end_date;

IF v_period_count <> 1 THEN
RAISE EXCEPTION
'Payment date must have exactly one open accounting period. Found: %',
v_period_count;
END IF;

SELECT p.accounting_year_id, p.id
INTO v_year_id, v_period_id
FROM public.accounting_periods p
JOIN public.accounting_years y
ON y.id = p.accounting_year_id
WHERE p.status = 'open'
AND y.status = 'open'
AND v_payment_date BETWEEN p.start_date AND p.end_date
AND v_payment_date BETWEEN y.start_date AND y.end_date;

SELECT id, status
INTO v_existing_journal_id, v_existing_status
FROM public.journal_entries
WHERE source_schema = 'public'
AND source_table = 'payments'
AND source_record_id = r.source_record_id
LIMIT 1;

IF FOUND THEN
IF v_existing_status = 'posted' THEN
UPDATE public.accounting_event_queue
SET status = 'processed',
journal_entry_id = v_existing_journal_id,
processed_at = now(),
locked_at = NULL,
locked_by = NULL
WHERE id = r.id;

v_posted := v_posted + 1;
CONTINUE;
ELSE
RAISE EXCEPTION
'Existing journal requires manual reconciliation: %',
v_existing_journal_id;
END IF;
END IF;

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
v_payment_date,
CASE WHEN r.event_data ->> 'payment_purpose' = 'advance_school_fees' THEN 'Advance school fees received' ELSE 'Parent payment received' END,
'draft',
'public',
'payments',
r.source_record_id,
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
v_deposit_account_id,
'Payment received into school account',
v_amount,
0
),
(
v_journal_id,
2,
v_liability_account_id,
CASE WHEN r.event_data ->> 'payment_purpose' = 'advance_school_fees' THEN 'Advance school fees received' ELSE 'Unallocated parent payment' END,
0,
v_amount
);

v_posting_result :=
public.post_journal_entry(v_journal_id);

IF v_posting_result ->> 'status' <> 'posted' THEN
RAISE EXCEPTION
'Journal posting was not confirmed: %',
v_posting_result;
END IF;

UPDATE public.accounting_event_queue
SET status = 'processed',
journal_entry_id = v_journal_id,
processed_at = now(),
locked_at = NULL,
locked_by = NULL,
last_error = NULL
WHERE id = r.id;

v_posted := v_posted + 1;

EXCEPTION WHEN OTHERS THEN
GET STACKED DIAGNOSTICS
v_error = MESSAGE_TEXT;

UPDATE public.accounting_event_queue
SET status = 'failed',
last_error = v_error,
locked_at = NULL,
locked_by = NULL,
available_at = now() + interval '5 minutes'
WHERE id = r.id;

v_failed := v_failed + 1;
END;
END LOOP;

RETURN jsonb_build_object(
'status', 'completed',
'attempted', v_attempted,
'posted', v_posted,
'failed', v_failed
);
END;
$function$;

CREATE OR REPLACE FUNCTION public.process_accounting_payment_allocations(p_limit integer DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
r record;
v_attempted integer := 0;
v_posted integer := 0;
v_failed integer := 0;

v_allocation_id uuid;
v_payment_id uuid;
v_charge_id uuid;
v_amount numeric(12,2);
v_allocation_date date;

v_payment_purpose text;
v_category text;
v_receivable_code text;
v_receivable_account_id uuid;
v_unallocated_account_id uuid;

v_receipt_journal_id uuid;
v_existing_journal_id uuid;
v_existing_status text;
v_journal_id uuid;

v_year_id uuid;
v_period_id uuid;
v_period_count integer;

v_posting_result jsonb;
v_error text;
BEGIN
IF auth.uid() IS NULL
OR NOT public.has_staff_role(
ARRAY['proprietor', 'administrator', 'finance']::text[]
) THEN
RAISE EXCEPTION 'Not authorised to process accounting events.';
END IF;

IF p_limit IS NULL OR p_limit < 1 OR p_limit > 100 THEN
RAISE EXCEPTION 'Batch limit must be between 1 and 100.';
END IF;

FOR r IN
SELECT q.*
FROM public.accounting_event_queue q
WHERE q.source_schema = 'public'
AND q.source_table = 'payment_allocations'
AND q.event_type = 'payment_allocated'
AND q.status IN ('pending', 'failed')
AND q.available_at <= now()
ORDER BY q.created_at, q.id
LIMIT p_limit
FOR UPDATE SKIP LOCKED
LOOP
v_attempted := v_attempted + 1;

UPDATE public.accounting_event_queue
SET status = 'processing',
attempts = attempts + 1,
locked_at = now(),
locked_by = auth.uid(),
last_error = NULL
WHERE id = r.id;

BEGIN
v_allocation_id := r.source_record_id;

SELECT
pa.payment_id,
pa.charge_id,
pa.amount,
pa.created_at::date
INTO
v_payment_id,
v_charge_id,
v_amount,
v_allocation_date
FROM public.payment_allocations pa
WHERE pa.id = v_allocation_id;

IF NOT FOUND THEN
RAISE EXCEPTION 'Original allocation record not found.';
END IF;

IF v_amount IS NULL OR v_amount <= 0
OR v_payment_id IS NULL
OR v_charge_id IS NULL
OR v_allocation_date IS NULL THEN
RAISE EXCEPTION 'Invalid allocation record.';
END IF;

IF public.is_accounting_source_excluded(
'payment_allocations',
v_allocation_id
) THEN
UPDATE public.accounting_event_queue
SET status = 'ignored',
processed_at = now(),
locked_at = NULL,
locked_by = NULL,
last_error = 'Excluded accounting source.'
WHERE id = r.id;

CONTINUE;
END IF;

SELECT id, status
INTO v_existing_journal_id, v_existing_status
FROM public.journal_entries
WHERE source_schema = 'public'
AND source_table = 'payment_allocations'
AND source_record_id = v_allocation_id
LIMIT 1;

IF FOUND THEN
IF v_existing_status = 'posted' THEN
UPDATE public.accounting_event_queue
SET status = 'processed',
journal_entry_id = v_existing_journal_id,
processed_at = now(),
locked_at = NULL,
locked_by = NULL
WHERE id = r.id;

v_posted := v_posted + 1;
CONTINUE;
ELSE
RAISE EXCEPTION
'Existing allocation journal requires manual reconciliation.';
END IF;
END IF;

SELECT p.payment_purpose
INTO v_payment_purpose
FROM public.payments p
WHERE p.id = v_payment_id
FOR UPDATE;

IF NOT FOUND THEN
RAISE EXCEPTION 'Original payment not found.';
END IF;

IF public.has_prior_unprocessed_payment_event(
v_payment_id,
r.id
) THEN
RAISE EXCEPTION
'An earlier accounting event for this payment must be processed first.';
END IF;

IF v_payment_purpose IS NULL
OR v_payment_purpose NOT IN ('unallocated', 'advance_school_fees') THEN
RAISE EXCEPTION
'Unsupported payment purpose for allocation: %',
v_payment_purpose;
END IF;

SELECT je.id
INTO v_receipt_journal_id
FROM public.journal_entries je
WHERE je.source_schema = 'public'
AND je.source_table = 'payments'
AND je.source_record_id = v_payment_id
AND je.status = 'posted'
LIMIT 1;

IF NOT FOUND THEN
RAISE EXCEPTION
'Original payment receipt journal has not been posted.';
END IF;

SELECT c.charge_category
INTO v_category
FROM public.fee_charges c
WHERE c.id = v_charge_id;

IF NOT FOUND THEN
RAISE EXCEPTION 'Original fee charge not found.';
END IF;

v_receivable_code := CASE v_category
WHEN 'tuition' THEN '1211'
WHEN 'admission' THEN '1212'
WHEN 'development' THEN '1213'
WHEN 'canteen' THEN '1214'
WHEN 'extra_class' THEN '1215'
WHEN 'uniform' THEN '1216'
WHEN 'other' THEN '1217'
ELSE NULL
END;

IF v_receivable_code IS NULL THEN
RAISE EXCEPTION
'Unsupported fee category: %', v_category;
END IF;

SELECT id
INTO v_receivable_account_id
FROM public.chart_of_accounts
WHERE account_code = v_receivable_code
AND is_active = true
AND is_posting_account = true;

IF NOT FOUND THEN
RAISE EXCEPTION
'Receivable account % is unavailable.',
v_receivable_code;
END IF;

SELECT id
INTO v_unallocated_account_id
FROM public.chart_of_accounts
WHERE account_code = public.get_payment_purpose_liability_account_code(v_payment_purpose)
AND is_active = true
AND is_posting_account = true;

IF NOT FOUND THEN
RAISE EXCEPTION
'Payment purpose liability account is unavailable.';
END IF;

SELECT COUNT(*)::integer
INTO v_period_count
FROM public.accounting_periods p
JOIN public.accounting_years y
ON y.id = p.accounting_year_id
WHERE p.status = 'open'
AND y.status = 'open'
AND v_allocation_date BETWEEN p.start_date AND p.end_date
AND v_allocation_date BETWEEN y.start_date AND y.end_date;

IF v_period_count <> 1 THEN
RAISE EXCEPTION
'Allocation date must have exactly one open accounting period.';
END IF;

SELECT p.accounting_year_id, p.id
INTO v_year_id, v_period_id
FROM public.accounting_periods p
JOIN public.accounting_years y
ON y.id = p.accounting_year_id
WHERE p.status = 'open'
AND y.status = 'open'
AND v_allocation_date BETWEEN p.start_date AND p.end_date
AND v_allocation_date BETWEEN y.start_date AND y.end_date;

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
v_allocation_date,
CASE WHEN v_payment_purpose = 'advance_school_fees' THEN 'Advance school fees allocated to pupil fee charge' ELSE 'Parent payment allocated to pupil fee charge' END,
'draft',
'public',
'payment_allocations',
v_allocation_id,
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
v_unallocated_account_id,
CASE WHEN v_payment_purpose = 'advance_school_fees' THEN 'Apply advance school fees' ELSE 'Reduce unallocated parent payment' END,
v_amount,
0
),
(
v_journal_id,
2,
v_receivable_account_id,
'Settle pupil fee receivable',
0,
v_amount
);

v_posting_result :=
public.post_journal_entry(v_journal_id);

IF v_posting_result ->> 'status' <> 'posted' THEN
RAISE EXCEPTION
'Allocation journal posting not confirmed: %',
v_posting_result;
END IF;

UPDATE public.accounting_event_queue
SET status = 'processed',
journal_entry_id = v_journal_id,
processed_at = now(),
locked_at = NULL,
locked_by = NULL,
last_error = NULL
WHERE id = r.id;

v_posted := v_posted + 1;

EXCEPTION WHEN OTHERS THEN
GET STACKED DIAGNOSTICS
v_error = MESSAGE_TEXT;

UPDATE public.accounting_event_queue
SET status = 'failed',
last_error = v_error,
locked_at = NULL,
locked_by = NULL,
available_at = now() + interval '5 minutes'
WHERE id = r.id;

v_failed := v_failed + 1;
END;
END LOOP;

RETURN jsonb_build_object(
'status', 'completed',
'attempted', v_attempted,
'posted', v_posted,
'failed', v_failed
);
END;
$function$;

-- Parent fee receipts must identify the guardian so allocation can be checked
-- against that guardian's linked pupil(s). Legacy unclassified demo rows remain untouched.
DO $constraint$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_catalog.pg_constraint
        WHERE conname = 'payments_parent_fee_guardian_required'
          AND conrelid = 'public.payments'::regclass
    ) THEN
        ALTER TABLE public.payments
        ADD CONSTRAINT payments_parent_fee_guardian_required
        CHECK (
            payment_purpose IS NULL
            OR payment_purpose NOT IN ('unallocated','advance_school_fees')
            OR guardian_id IS NOT NULL
        ) NOT VALID;
    END IF;
END;
$constraint$;

ALTER TABLE public.payments
VALIDATE CONSTRAINT payments_parent_fee_guardian_required;
