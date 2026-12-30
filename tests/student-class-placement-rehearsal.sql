-- Rollback-only integration rehearsal. Run ONLY on a disposable restored database.
BEGIN;

SELECT set_config(
  'request.jwt.claim.sub',
  (SELECT sp.user_id::text
   FROM public.staff_profiles AS sp
   WHERE sp.is_active = true AND sp.role = 'proprietor'
   ORDER BY sp.created_at
   LIMIT 1),
  true
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE
  v_student_id uuid;
  v_original_class_id uuid;
  v_target_class_id uuid;
  v_target_class_name text;
  v_other_class_id uuid;
  v_first jsonb;
  v_second jsonb;
  v_count integer;
  v_current_class_id uuid;
  v_previous_until date;
BEGIN
  SELECT s.id, s.academic_class_id
    INTO v_student_id, v_original_class_id
  FROM public.students AS s
  WHERE s.enrolment_status = 'Active'
  ORDER BY s.created_at
  LIMIT 1;

  IF v_student_id IS NULL OR v_original_class_id IS NULL THEN
    RAISE EXCEPTION 'Rehearsal needs an active pupil with a configured class';
  END IF;

  SELECT c.id, c.class_name INTO v_target_class_id, v_target_class_name
  FROM public.academic_classes AS c
  WHERE c.is_active = true AND c.id <> v_original_class_id
  ORDER BY c.display_order
  LIMIT 1;

  IF v_target_class_id IS NULL THEN
    RAISE EXCEPTION 'Rehearsal needs at least two active classes';
  END IF;

  SELECT c.id INTO v_other_class_id
  FROM public.academic_classes AS c
  WHERE c.is_active = true
    AND c.id NOT IN (v_original_class_id, v_target_class_id)
  ORDER BY c.display_order
  LIMIT 1;

  IF v_other_class_id IS NULL THEN
    RAISE EXCEPTION 'Rehearsal needs at least three active classes';
  END IF;

  v_first := public.staff_record_student_class_placement(
    v_student_id, v_target_class_id, CURRENT_DATE, 'Isolated rollback rehearsal: first class move'
  );

  IF (v_first->>'success')::boolean IS DISTINCT FROM true
     OR (v_first->>'unchanged')::boolean IS DISTINCT FROM false THEN
    RAISE EXCEPTION 'First placement RPC did not confirm a change: %', v_first;
  END IF;

  SELECT academic_class_id INTO v_current_class_id
  FROM public.students WHERE id = v_student_id;

  IF v_current_class_id <> v_target_class_id THEN
    RAISE EXCEPTION 'Current pupil class was not updated atomically';
  END IF;

  SELECT effective_until INTO v_previous_until
  FROM public.student_class_placements
  WHERE student_id = v_student_id
    AND academic_class_id = v_original_class_id
  ORDER BY created_at DESC
  LIMIT 1;

  IF v_previous_until <> CURRENT_DATE - 1 THEN
    RAISE EXCEPTION 'Previous placement was not closed on the day before the new placement';
  END IF;

  v_second := public.staff_record_student_class_placement(
    v_student_id, v_other_class_id, CURRENT_DATE + 1, 'Isolated rollback rehearsal: second class move'
  );

  -- The RPC deliberately rejects future effective dates; this branch must fail.
  RAISE EXCEPTION 'Future-effective class placement was unexpectedly accepted';
EXCEPTION
  WHEN raise_exception THEN
    IF SQLERRM = 'Future-effective class placement was unexpectedly accepted' THEN
      RAISE;
    END IF;
    IF position('only be recorded on or after its effective date' in SQLERRM) = 0 THEN
      RAISE;
    END IF;
END $$;

ROLLBACK;

SELECT 'PASS: class-placement transactional rehearsal rolled back' AS result;
