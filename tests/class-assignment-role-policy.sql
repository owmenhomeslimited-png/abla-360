-- Regression guard for the class-assignment role policy.
-- Run against an isolated database after applying the forward migration.
-- This inspects the installed function definition; it creates no school records.

DO $test$
DECLARE
    v_definition text;
BEGIN
    SELECT pg_catalog.pg_get_functiondef(
        'public.staff_class_assignment_create_v1(text,uuid,date,date)'::regprocedure
    )
    INTO v_definition;

    IF v_definition IS NULL THEN
        RAISE EXCEPTION 'Class assignment function is missing';
    END IF;

    IF position(
        'sp.role IN (''teacher'', ''proprietor'', ''administrator'')'
        IN v_definition
    ) = 0 THEN
        RAISE EXCEPTION 'Assignee role allowlist is missing or incorrect';
    END IF;

    IF position(
        'sp.role IN (''proprietor'', ''administrator'')'
        IN v_definition
    ) = 0 THEN
        RAISE EXCEPTION 'Assignment-management actor restriction is missing';
    END IF;

    IF position(
        'sp.is_active = true'
        IN v_definition
    ) = 0 THEN
        RAISE EXCEPTION 'Active-staff requirement is missing';
    END IF;
END;
$test$;
