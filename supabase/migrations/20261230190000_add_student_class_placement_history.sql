-- ABLA 360: dated, auditable class-placement history.
-- Forward-only. Existing pupil class values are retained; legacy history rows
-- explicitly show that the original effective date was not recorded.

CREATE TABLE public.student_class_placements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  student_id uuid NOT NULL REFERENCES public.students(id) ON DELETE RESTRICT,
  academic_class_id uuid NOT NULL REFERENCES public.academic_classes(id) ON DELETE RESTRICT,
  effective_from date,
  effective_until date,
  reason text,
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT student_class_placements_dates_check
    CHECK (effective_until IS NULL OR effective_from IS NULL OR effective_until >= effective_from),
  CONSTRAINT student_class_placements_reason_length_check
    CHECK (reason IS NULL OR length(btrim(reason)) BETWEEN 3 AND 500)
);

CREATE UNIQUE INDEX student_class_placements_one_open_record
  ON public.student_class_placements(student_id)
  WHERE effective_until IS NULL;

CREATE INDEX student_class_placements_student_history_idx
  ON public.student_class_placements(student_id, effective_from DESC NULLS LAST, created_at DESC);

ALTER TABLE public.student_class_placements ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.student_class_placements FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.student_class_placements TO authenticated;

CREATE POLICY student_class_placements_staff_read
  ON public.student_class_placements
  FOR SELECT TO authenticated
  USING (public.has_staff_role(ARRAY['proprietor','administrator','teacher','finance']::text[]));

-- Existing pupils already have an authoritative academic_class_id. Seed one
-- baseline row without inventing a historical effective date.
INSERT INTO public.student_class_placements (
  student_id, academic_class_id, effective_from, effective_until, reason, created_by
)
SELECT s.id, s.academic_class_id, NULL, NULL,
       'Legacy baseline: original class effective date was not recorded.',
       NULL
FROM public.students AS s
WHERE s.academic_class_id IS NOT NULL
  AND NOT EXISTS (
    SELECT 1
    FROM public.student_class_placements AS p
    WHERE p.student_id = s.id
      AND p.effective_until IS NULL
  );

-- Keep registration compatible: new pupils receive the configured class ID
-- and an initial placement record in the same registration transaction.
CREATE OR REPLACE FUNCTION public.set_student_academic_class_before_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_class_id uuid;
  v_class_name text;
BEGIN
  IF NULLIF(btrim(NEW.class_name), '') IS NULL THEN
    RAISE EXCEPTION 'A class is required for pupil registration';
  END IF;

  SELECT c.id, c.class_name
    INTO v_class_id, v_class_name
  FROM public.academic_classes AS c
  WHERE lower(btrim(c.class_name)) = lower(btrim(NEW.class_name))
    AND c.is_active = true
  LIMIT 1;

  IF v_class_id IS NULL THEN
    RAISE EXCEPTION 'The selected class is not configured as an active academic class';
  END IF;

  IF NEW.academic_class_id IS NOT NULL AND NEW.academic_class_id <> v_class_id THEN
    RAISE EXCEPTION 'The class name and academic class reference do not match';
  END IF;

  NEW.academic_class_id := v_class_id;
  NEW.class_name := v_class_name;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.record_initial_student_class_placement()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
  INSERT INTO public.student_class_placements (
    student_id, academic_class_id, effective_from, reason, created_by
  )
  VALUES (
    NEW.id, NEW.academic_class_id,
    COALESCE(NEW.admission_date, CURRENT_DATE),
    'Initial class placement at pupil registration.',
    auth.uid()
  );
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.guard_student_class_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_allowed text;
  v_class_name text;
BEGIN
  IF NEW.academic_class_id IS NOT DISTINCT FROM OLD.academic_class_id
     AND NEW.class_name IS NOT DISTINCT FROM OLD.class_name THEN
    RETURN NEW;
  END IF;

  v_allowed := current_setting('abla.allow_student_class_placement', true);
  IF v_allowed IS DISTINCT FROM 'on' THEN
    RAISE EXCEPTION 'Class changes must be recorded through the authorised Class Placement Centre'
      USING ERRCODE = '42501';
  END IF;

  SELECT c.class_name INTO v_class_name
  FROM public.academic_classes AS c
  WHERE c.id = NEW.academic_class_id
    AND c.is_active = true;

  IF v_class_name IS NULL OR lower(btrim(v_class_name)) <> lower(btrim(NEW.class_name)) THEN
    RAISE EXCEPTION 'The selected class reference and class name do not match';
  END IF;

  RETURN NEW;
END;
$function$;

CREATE TRIGGER students_set_academic_class_before_insert
  BEFORE INSERT ON public.students
  FOR EACH ROW EXECUTE FUNCTION public.set_student_academic_class_before_insert();

CREATE TRIGGER students_record_initial_class_after_insert
  AFTER INSERT ON public.students
  FOR EACH ROW EXECUTE FUNCTION public.record_initial_student_class_placement();

CREATE TRIGGER students_guard_class_change
  BEFORE UPDATE OF academic_class_id, class_name ON public.students
  FOR EACH ROW EXECUTE FUNCTION public.guard_student_class_change();

CREATE OR REPLACE FUNCTION public.staff_record_student_class_placement(
  p_student_id uuid,
  p_academic_class_id uuid,
  p_effective_from date,
  p_reason text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_student public.students%ROWTYPE;
  v_class public.academic_classes%ROWTYPE;
  v_current public.student_class_placements%ROWTYPE;
  v_placement_id uuid;
  v_reason text;
BEGIN
  IF auth.uid() IS NULL
     OR NOT public.has_staff_role(ARRAY['proprietor','administrator']::text[]) THEN
    RAISE EXCEPTION 'Not authorised to record class placements'
      USING ERRCODE = '42501';
  END IF;

  IF p_student_id IS NULL OR p_academic_class_id IS NULL OR p_effective_from IS NULL THEN
    RAISE EXCEPTION 'Pupil, class and effective date are required';
  END IF;

  IF p_effective_from > CURRENT_DATE THEN
    RAISE EXCEPTION 'A class placement can only be recorded on or after its effective date';
  END IF;

  v_reason := NULLIF(btrim(p_reason), '');
  IF v_reason IS NOT NULL AND length(v_reason) > 500 THEN
    RAISE EXCEPTION 'Placement reason must not exceed 500 characters';
  END IF;

  SELECT s.* INTO v_student
  FROM public.students AS s
  WHERE s.id = p_student_id
    AND s.enrolment_status = 'Active'
  FOR UPDATE;

  IF v_student.id IS NULL THEN
    RAISE EXCEPTION 'Active pupil record not found';
  END IF;

  SELECT c.* INTO v_class
  FROM public.academic_classes AS c
  WHERE c.id = p_academic_class_id
    AND c.is_active = true;

  IF v_class.id IS NULL THEN
    RAISE EXCEPTION 'The selected academic class is not active';
  END IF;

  SELECT p.* INTO v_current
  FROM public.student_class_placements AS p
  WHERE p.student_id = p_student_id
    AND p.effective_until IS NULL
  FOR UPDATE;

  IF v_current.id IS NOT NULL AND v_current.academic_class_id = p_academic_class_id THEN
    RETURN jsonb_build_object(
      'success', true, 'unchanged', true,
      'student_id', p_student_id, 'academic_class_id', p_academic_class_id
    );
  END IF;

  IF v_current.id IS NOT NULL
     AND v_current.effective_from IS NOT NULL
     AND p_effective_from <= v_current.effective_from THEN
    RAISE EXCEPTION 'The new effective date must be later than the current placement date';
  END IF;

  IF v_current.id IS NOT NULL THEN
    UPDATE public.student_class_placements
    SET effective_until = p_effective_from - 1
    WHERE id = v_current.id;
  END IF;

  INSERT INTO public.student_class_placements (
    student_id, academic_class_id, effective_from, reason, created_by
  )
  VALUES (
    p_student_id, p_academic_class_id, p_effective_from,
    v_reason, auth.uid()
  )
  RETURNING id INTO v_placement_id;

  PERFORM set_config('abla.allow_student_class_placement', 'on', true);

  UPDATE public.students
  SET academic_class_id = v_class.id,
      class_name = v_class.class_name
  WHERE id = p_student_id;

  PERFORM set_config('abla.allow_student_class_placement', 'off', true);

  INSERT INTO public.audit_logs (
    actor_id, action, table_name, record_id, details
  )
  VALUES (
    auth.uid(),
    'class_placement_recorded',
    'student_class_placements',
    v_placement_id,
    jsonb_build_object(
      'student_id', p_student_id,
      'previous_class_id', v_current.academic_class_id,
      'new_class_id', v_class.id,
      'new_class_name', v_class.class_name,
      'effective_from', p_effective_from,
      'reason', v_reason
    )
  );

  RETURN jsonb_build_object(
    'success', true, 'unchanged', false,
    'student_id', p_student_id,
    'placement_id', v_placement_id,
    'academic_class_id', v_class.id,
    'class_name', v_class.class_name,
    'effective_from', p_effective_from
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.set_student_academic_class_before_insert() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.record_initial_student_class_placement() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.guard_student_class_change() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.staff_record_student_class_placement(uuid, uuid, date, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.staff_record_student_class_placement(uuid, uuid, date, text) TO authenticated;
