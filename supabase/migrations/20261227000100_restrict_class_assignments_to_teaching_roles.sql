-- Allow only active teaching-capable staff to receive class assignments.
-- Assignment management remains restricted to active proprietors and administrators.
-- Proprietors/administrators may teach as well as manage the school; active teachers
-- may be assigned; finance and other non-teaching staff may not be assigned.
--
-- Forward-only migration. Do not apply directly to production until the isolated
-- restore and clean-install rehearsals pass and the controlled release is authorised.

CREATE OR REPLACE FUNCTION public.staff_class_assignment_create_v1(
    p_class_name text,
    p_staff_user_id uuid,
    p_effective_from date,
    p_effective_to date DEFAULT NULL::date
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
    v_actor uuid := auth.uid();
    v_today date := (now() AT TIME ZONE 'Africa/Accra')::date;
    v_class_name text := btrim(p_class_name);
    v_assignment_id uuid;
    v_status text;
BEGIN
    IF v_actor IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.staff_profiles sp
        WHERE sp.user_id = v_actor
          AND sp.is_active = true
          AND sp.role IN ('proprietor', 'administrator')
    ) THEN
        RAISE EXCEPTION 'Proprietor or administrator access required';
    END IF;

    IF v_class_name IS NULL
       OR length(v_class_name) < 2
       OR p_effective_from IS NULL THEN
        RAISE EXCEPTION 'Valid class and effective start date are required';
    END IF;

    IF p_effective_to IS NOT NULL
       AND p_effective_to < p_effective_from THEN
        RAISE EXCEPTION 'End date cannot be before start date';
    END IF;

    IF p_effective_to IS NOT NULL
       AND p_effective_to < v_today THEN
        RAISE EXCEPTION 'Cannot create an assignment that has already expired';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM abla_private.class_master cm
        WHERE lower(btrim(cm.class_name)) = lower(v_class_name)
          AND cm.is_active = true
    ) THEN
        RAISE EXCEPTION 'Class is not registered or is not operational';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.staff_profiles sp
        WHERE sp.user_id = p_staff_user_id
          AND sp.is_active = true
          AND sp.role IN ('teacher', 'proprietor', 'administrator')
    ) THEN
        RAISE EXCEPTION 'Assigned staff member must be active and have a teaching-capable role';
    END IF;

    PERFORM pg_catalog.pg_advisory_xact_lock(
        pg_catalog.hashtextextended(
            lower(v_class_name),
            0
        )
    );

    UPDATE abla_private.class_teacher_assignments a
    SET assignment_status = 'completed'
    WHERE lower(btrim(a.class_name)) = lower(v_class_name)
      AND a.assignment_status IN ('active', 'scheduled')
      AND a.effective_to IS NOT NULL
      AND a.effective_to < v_today;

    UPDATE abla_private.class_teacher_assignments a
    SET assignment_status = 'active'
    WHERE lower(btrim(a.class_name)) = lower(v_class_name)
      AND a.assignment_status = 'scheduled'
      AND a.effective_from <= v_today
      AND (
          a.effective_to IS NULL
          OR a.effective_to >= v_today
      );

    IF EXISTS (
        SELECT 1
        FROM abla_private.class_teacher_assignments a
        WHERE lower(btrim(a.class_name)) = lower(v_class_name)
          AND a.assignment_status IN ('active', 'scheduled')
          AND daterange(
              a.effective_from,
              COALESCE(a.effective_to, 'infinity'::date),
              '[]'
          ) && daterange(
              p_effective_from,
              COALESCE(p_effective_to, 'infinity'::date),
              '[]'
          )
    ) THEN
        RAISE EXCEPTION 'Another assignment already covers part or all of these dates';
    END IF;

    v_status := CASE
        WHEN p_effective_from <= v_today THEN 'active'
        ELSE 'scheduled'
    END;

    INSERT INTO abla_private.class_teacher_assignments (
        class_name,
        staff_user_id,
        assigned_by,
        effective_from,
        effective_to,
        assignment_status
    )
    VALUES (
        v_class_name,
        p_staff_user_id,
        v_actor,
        p_effective_from,
        p_effective_to,
        v_status
    )
    RETURNING id INTO v_assignment_id;

    RETURN jsonb_build_object(
        'success', true,
        'assignment_id', v_assignment_id,
        'class_name', v_class_name,
        'staff_user_id', p_staff_user_id,
        'assignment_status', v_status,
        'effective_from', p_effective_from,
        'effective_to', p_effective_to
    );
END;
$function$;

COMMENT ON FUNCTION public.staff_class_assignment_create_v1(text, uuid, date, date)
IS 'Creates a class teacher assignment. Actor must be an active proprietor/administrator; assignee must be active and hold teacher, proprietor, or administrator role.';
