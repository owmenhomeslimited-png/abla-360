-- Structural and privilege regression guard for controlled accounting-year transition.
-- Run against the restored isolated database after applying the forward migration.
-- This test creates no accounting years, periods, journals, balances or school records.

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
