-- ABLA 360: controlled, audited accounting-year preparation and activation.
-- Forward-only. Preserves the prior year as open; does not close, lock, or post balances.
-- Apply only after the encrypted-backup isolated rehearsal passes and release is authorised.

CREATE OR REPLACE FUNCTION public.prepare_accounting_year_transition_v1(
    p_year_code text,
    p_year_name text,
    p_start_date date,
    p_end_date date
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
    v_actor uuid := auth.uid();
    v_today date := (now() AT TIME ZONE 'Africa/Accra')::date;
    v_year_id uuid;
    v_existing_start date;
    v_existing_end date;
    v_existing_status text;
    v_period_count integer;
    v_period_id uuid;
    v_previous_year_id uuid;
    v_previous_period_year_id uuid;
    v_activated boolean := false;
BEGIN
    IF v_actor IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    IF NOT public.has_staff_role(ARRAY['proprietor', 'administrator']::text[]) THEN
        RAISE EXCEPTION 'Only an active proprietor or administrator may prepare an accounting year';
    END IF;

    IF p_year_code IS NULL OR length(btrim(p_year_code)) = 0
       OR p_year_name IS NULL OR length(btrim(p_year_name)) = 0
       OR p_start_date IS NULL OR p_end_date IS NULL
       OR p_end_date < p_start_date THEN
        RAISE EXCEPTION 'A valid accounting year code, name and date range are required';
    END IF;

    -- This transition helper is deliberately for complete calendar years.
    IF p_start_date <> make_date(extract(year FROM p_start_date)::integer, 1, 1)
       OR p_end_date <> make_date(extract(year FROM p_start_date)::integer, 12, 31)
       OR extract(year FROM p_start_date) <> extract(year FROM p_end_date) THEN
        RAISE EXCEPTION 'The controlled annual transition requires a complete January-to-December calendar year';
    END IF;

    PERFORM pg_catalog.pg_advisory_xact_lock(
        pg_catalog.hashtextextended('abla_accounting_year_transition', 0)
    );

    SELECT id, start_date, end_date, status
      INTO v_year_id, v_existing_start, v_existing_end, v_existing_status
    FROM public.accounting_years
    WHERE year_code = btrim(p_year_code)
    FOR UPDATE;

    IF FOUND THEN
        IF v_existing_start <> p_start_date
           OR v_existing_end <> p_end_date
           OR v_existing_status <> 'open' THEN
            RAISE EXCEPTION 'The existing accounting year code has different dates or is not open';
        END IF;
    ELSE
        INSERT INTO public.accounting_years (
            year_code, year_name, start_date, end_date, status, is_current, created_by
        )
        VALUES (
            btrim(p_year_code), btrim(p_year_name), p_start_date, p_end_date,
            'open', false, v_actor
        )
        RETURNING id INTO v_year_id;
    END IF;

    SELECT count(*)::integer
      INTO v_period_count
    FROM public.accounting_periods
    WHERE accounting_year_id = v_year_id;

    IF v_period_count = 0 THEN
        INSERT INTO public.accounting_periods (
            accounting_year_id, period_code, period_name,
            start_date, end_date, status, is_current, academic_term_id, created_by
        )
        SELECT
            v_year_id,
            btrim(p_year_code) || '-' || lpad(gs.month_no::text, 2, '0'),
            pg_catalog.to_char(gs.month_start, 'FMMonth YYYY'),
            gs.month_start::date,
            ((gs.month_start + interval '1 month')::date - 1),
            'open',
            false,
            NULL,
            v_actor
        FROM pg_catalog.generate_series(
            p_start_date::timestamp,
            p_end_date::timestamp,
            interval '1 month'
        ) WITH ORDINALITY AS gs(month_start, month_no);
        GET DIAGNOSTICS v_period_count = ROW_COUNT;
    END IF;

    IF v_period_count <> 12 OR EXISTS (
        SELECT 1
        FROM pg_catalog.generate_series(1, 12) AS m(month_no)
        WHERE NOT EXISTS (
            SELECT 1
            FROM public.accounting_periods ap
            WHERE ap.accounting_year_id = v_year_id
              AND ap.period_code = btrim(p_year_code) || '-' || lpad(m.month_no::text, 2, '0')
              AND ap.start_date = (p_start_date + ((m.month_no - 1) * interval '1 month'))::date
              AND ap.end_date = ((p_start_date + (m.month_no * interval '1 month'))::date - 1)
              AND ap.status = 'open'
        )
    ) THEN
        RAISE EXCEPTION 'The target accounting year must contain exactly twelve intact open monthly periods';
    END IF;

    -- Prepare future years without disturbing the currently active financial year.
    IF v_today BETWEEN p_start_date AND p_end_date THEN
        SELECT id INTO v_period_id
        FROM public.accounting_periods
        WHERE accounting_year_id = v_year_id
          AND v_today BETWEEN start_date AND end_date
          AND status = 'open'
        FOR UPDATE;

        IF v_period_id IS NULL THEN
            RAISE EXCEPTION 'No open monthly period covers today in the target year';
        END IF;

        SELECT id INTO v_previous_year_id
        FROM public.accounting_years
        WHERE is_current IS TRUE
        FOR UPDATE;

        SELECT accounting_year_id INTO v_previous_period_year_id
        FROM public.accounting_periods
        WHERE is_current IS TRUE
        FOR UPDATE;

        IF v_previous_year_id IS NULL AND v_previous_period_year_id IS NOT NULL THEN
            RAISE EXCEPTION 'A current period exists without a current accounting year';
        END IF;

        IF v_previous_year_id IS NOT NULL
           AND v_previous_year_id IS DISTINCT FROM v_previous_period_year_id THEN
            RAISE EXCEPTION 'The current period does not belong to the current accounting year';
        END IF;

        IF v_previous_year_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM public.accounting_years
            WHERE id = v_previous_year_id AND status = 'open'
        ) THEN
            RAISE EXCEPTION 'The previous accounting year must remain open during transition';
        END IF;

        -- Respect the partial unique indexes: unset old period, then old year,
        -- then mark the target year current, and finally its active month.
        UPDATE public.accounting_periods
        SET is_current = false
        WHERE is_current IS TRUE AND id <> v_period_id;

        UPDATE public.accounting_years
        SET is_current = false
        WHERE is_current IS TRUE AND id <> v_year_id;

        UPDATE public.accounting_years
        SET is_current = true
        WHERE id = v_year_id AND is_current IS DISTINCT FROM true;

        UPDATE public.accounting_periods
        SET is_current = true
        WHERE id = v_period_id AND is_current IS DISTINCT FROM true;

        v_activated := true;
    END IF;

    RETURN pg_catalog.jsonb_build_object(
        'success', true,
        'year_id', v_year_id,
        'year_code', btrim(p_year_code),
        'start_date', p_start_date,
        'end_date', p_end_date,
        'monthly_periods', v_period_count,
        'activated', v_activated,
        'previous_year_preserved_open', true,
        'today_accra', v_today
    );
END;
$function$;

REVOKE ALL ON FUNCTION public.prepare_accounting_year_transition_v1(text, text, date, date)
FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prepare_accounting_year_transition_v1(text, text, date, date)
TO authenticated;

COMMENT ON FUNCTION public.prepare_accounting_year_transition_v1(text, text, date, date)
IS 'Idempotently prepares a complete calendar accounting year and activates its current month only when the Accra date falls inside it. Preserves the prior year open; proprietor/administrator only; audited by existing table triggers.';
