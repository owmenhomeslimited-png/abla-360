-- Structural and privilege regression guard for controlled accounting-year transition.
-- Run against the restored isolated database after applying the forward migration.
-- This test creates no accounting years, periods, journals, balances or school records.

BEGIN;

DO $test$
DECLARE
    v_definition text;
    v_security_definer boolean;
    v_search_path text[];
BEGIN
    SELECT pg_catalog.pg_get_functiondef(
        'public.prepare_accounting_year_transition_v1(text,text,date,date)'::regprocedure
    )
    INTO v_definition;

    IF v_definition IS NULL THEN
        RAISE EXCEPTION 'Controlled accounting-year transition function is missing';
    END IF;

    SELECT prosecdef, proconfig
    INTO v_security_definer, v_search_path
    FROM pg_catalog.pg_proc
    WHERE oid = 'public.prepare_accounting_year_transition_v1(text,text,date,date)'::regprocedure;

    IF v_security_definer IS DISTINCT FROM true THEN
        RAISE EXCEPTION 'Transition function must remain SECURITY DEFINER';
    END IF;

    IF NOT (v_search_path @> ARRAY['search_path=""']) THEN
        RAISE EXCEPTION 'Transition function must pin an empty search_path';
    END IF;

    IF position('public.has_staff_role' IN v_definition) = 0
       OR position('proprietor' IN v_definition) = 0
       OR position('administrator' IN v_definition) = 0 THEN
        RAISE EXCEPTION 'Leadership-only authorisation check is missing';
    END IF;

    IF position('Africa/Accra' IN v_definition) = 0
       OR position('generate_series' IN v_definition) = 0
       OR position('monthly_periods' IN v_definition) = 0 THEN
        RAISE EXCEPTION 'Accra date handling or twelve-month preparation is missing';
    END IF;

    IF position('previous_year_preserved_open' IN v_definition) = 0
       OR position('SET status' IN v_definition) > 0
       OR position('SET is_current = false' IN v_definition) = 0
       OR position('SET is_current = true' IN v_definition) = 0 THEN
        RAISE EXCEPTION 'Safe current-year transition or prior-year preservation guard is missing';
    END IF;

    IF has_function_privilege('anon',
       'public.prepare_accounting_year_transition_v1(text,text,date,date)'::regprocedure,
       'EXECUTE') THEN
        RAISE EXCEPTION 'Anonymous execution must be revoked';
    END IF;

    IF NOT has_function_privilege('authenticated',
       'public.prepare_accounting_year_transition_v1(text,text,date,date)'::regprocedure,
       'EXECUTE') THEN
        RAISE EXCEPTION 'Authenticated execution grant is missing';
    END IF;
END;
$test$;

-- Exercise future-year preparation, idempotency and date-gated activation.
-- The restored backup is disposable; this entire test transaction is rolled back.
DO $functional$
DECLARE
    v_actor uuid;
    v_result jsonb;
    v_should_activate boolean :=
        (now() AT TIME ZONE 'Africa/Accra')::date BETWEEN DATE '2027-01-01' AND DATE '2027-12-31';
    v_expected_current_code text := CASE WHEN
        (now() AT TIME ZONE 'Africa/Accra')::date BETWEEN DATE '2027-01-01' AND DATE '2027-12-31'
        THEN 'FY2027' ELSE 'FY2026' END;
    v_count integer;
BEGIN
    SELECT user_id INTO v_actor
    FROM public.staff_profiles
    WHERE role = 'proprietor' AND is_active IS TRUE
    ORDER BY created_at
    LIMIT 1;

    IF v_actor IS NULL THEN
        RAISE EXCEPTION 'Isolated backup has no active proprietor test identity';
    END IF;

    PERFORM pg_catalog.set_config('request.jwt.claim.sub', v_actor::text, true);

    v_result := public.prepare_accounting_year_transition_v1(
        'FY2027', '2027 Financial Year', DATE '2027-01-01', DATE '2027-12-31'
    );

    IF (v_result ->> 'activated')::boolean IS DISTINCT FROM v_should_activate THEN
        RAISE EXCEPTION 'Year activation did not follow the Accra-local date gate';
    END IF;

    SELECT count(*) INTO v_count
    FROM public.accounting_periods ap
    JOIN public.accounting_years ay ON ay.id = ap.accounting_year_id
    WHERE ay.year_code = 'FY2027' AND ap.status = 'open';

    IF v_count <> 12 THEN
        RAISE EXCEPTION 'FY2027 preparation did not create twelve open monthly periods';
    END IF;

    -- Repeating the operation must not duplicate the year or its periods.
    v_result := public.prepare_accounting_year_transition_v1(
        'FY2027', '2027 Financial Year', DATE '2027-01-01', DATE '2027-12-31'
    );

    SELECT count(*) INTO v_count FROM public.accounting_years WHERE year_code = 'FY2027';
    IF v_count <> 1 THEN
        RAISE EXCEPTION 'Repeated preparation duplicated FY2027';
    END IF;

    SELECT count(*) INTO v_count
    FROM public.accounting_periods ap
    JOIN public.accounting_years ay ON ay.id = ap.accounting_year_id
    WHERE ay.year_code = 'FY2027';

    IF v_count <> 12 THEN
        RAISE EXCEPTION 'Repeated preparation duplicated or damaged FY2027 periods';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM public.accounting_years
        WHERE year_code = 'FY2026' AND status = 'open'
    ) THEN
        RAISE EXCEPTION 'FY2026 must remain open after transition';
    END IF;

    IF (SELECT count(*) FROM public.accounting_years WHERE is_current IS TRUE) <> 1
       OR (SELECT count(*) FROM public.accounting_periods WHERE is_current IS TRUE) <> 1
       OR NOT EXISTS (
           SELECT 1 FROM public.accounting_years
           WHERE year_code = v_expected_current_code AND is_current IS TRUE
       ) THEN
        RAISE EXCEPTION 'Current accounting year/period flags are inconsistent';
    END IF;
END;
$functional$;

ROLLBACK;
