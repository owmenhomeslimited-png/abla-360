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
  v_initial_class_id uuid;
  v_target_class_id uuid;
  v_target_class_name text;
  v_registration jsonb;
  v_first jsonb;
  v_same jsonb;
  v_history_count integer;
  v_current_class_id uuid;
  v_current_class_name text;
  v_previous_until date;
  v_test_admission text;
BEGIN
  SELECT c.id INTO v_initial_class_id
  FROM public.academic_classes AS c
  WHERE c.is_active = true
  ORDER BY c.display_order
  LIMIT 1;

  SELECT c.id, c.class_name INTO v_target_class_id, v_target_class_name
  FROM public.academic_classes AS c
  WHERE c.is_active = true
    AND c.id <> v_initial_class_id
  ORDER BY c.display_order
  LIMIT 1;

  IF v_initial_class_id IS NULL OR v_target_class_id IS NULL THEN
    RAISE EXCEPTION 'Rehearsal needs at least two active academic classes';
  END IF;

  v_test_admission := 'REHEARSAL-CLASS-' || replace(gen_random_uuid()::text, '-', '');

  -- Exercise the existing registration RPC. The new triggers must populate
  -- academic_class_id and create an initial placement without extra UI calls.
  v_registration := public.staff_save_student_registration_two_parents(
    jsonb_build_object(
      'admission_number', v_test_admission,
      'full_name', 'Class Placement Rehearsal Pupil',
      'class_name', (SELECT c.class_name FROM public.academic_classes c WHERE c.id = v_initial_class_id),
      'admission_date', (CURRENT_DATE - 30)::text,
      'enrolment_status', 'Active'
    ),
    NULL, NULL, NULL, NULL, NULL
  );

  IF (v_registration->>'success')::boolean IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'Existing registration RPC did not confirm the rehearsal pupil';
  END IF;

  v_student_id := (v_registration->>'student_id')::uuid;

  SELECT academic_class_id, class_name
    INTO v_current_class_id, v_current_class_name
  FROM public.students
  WHERE id = v_student_id;

  IF v_current_class_id <> v_initial_class_id THEN
    RAISE EXCEPTION 'Registration did not assign the configured academic class';
  END IF;

  SELECT count(*) INTO v_history_count
  FROM public.student_class_placements
  WHERE student_id = v_student_id
    AND effective_until IS NULL;

  IF v_history_count <> 1 THEN
    RAISE EXCEPTION 'Registration did not create exactly one initial class placement';
  END IF;

  v_first := public.staff_record_student_class_placement(
    v_student_id, v_target_class_id, CURRENT_DATE,
    'Isolated rollback rehearsal: class progression'
  );

  IF (v_first->>'success')::boolean IS DISTINCT FROM true
     OR (v_first->>'unchanged')::boolean IS DISTINCT FROM false THEN
    RAISE EXCEPTION 'Placement RPC did not confirm a class change: %', v_first;
  END IF;

  SELECT academic_class_id, class_name
    INTO v_current_class_id, v_current_class_name
  FROM public.students
  WHERE id = v_student_id;

  IF v_current_class_id <> v_target_class_id
     OR v_current_class_name <> v_target_class_name THEN
    RAISE EXCEPTION 'Current pupil class was not updated atomically';
  END IF;

  SELECT effective_until INTO v_previous_until
  FROM public.student_class_placements
  WHERE student_id = v_student_id
    AND academic_class_id = v_initial_class_id
  ORDER BY created_at DESC
  LIMIT 1;

  IF v_previous_until <> CURRENT_DATE - 1 THEN
    RAISE EXCEPTION 'Previous placement was not closed on the day before the new placement';
  END IF;

  SELECT count(*) INTO v_history_count
  FROM public.student_class_placements
  WHERE student_id = v_student_id;

  IF v_history_count <> 2 THEN
    RAISE EXCEPTION 'The pupil should have exactly two placement history rows';
  END IF;

  v_same := public.staff_record_student_class_placement(
    v_student_id, v_target_class_id, CURRENT_DATE,
    'Duplicate no-op check'
  );

  IF (v_same->>'unchanged')::boolean IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'Selecting the current class should be an idempotent no-op';
  END IF;

  -- The guard must reject class changes made outside the placement RPC.
  BEGIN
    UPDATE public.students
    SET academic_class_id = v_initial_class_id,
        class_name = (SELECT c.class_name FROM public.academic_classes c WHERE c.id = v_initial_class_id)
    WHERE id = v_student_id;
    RAISE EXCEPTION 'Direct class change unexpectedly succeeded';
  EXCEPTION
    WHEN insufficient_privilege THEN
      NULL;
  END;

  -- The effective date must be strictly later than the current placement.
  BEGIN
    PERFORM public.staff_record_student_class_placement(
      v_student_id, v_initial_class_id, CURRENT_DATE,
      'Rejected non-chronological move'
    );
    RAISE EXCEPTION 'Non-chronological class move unexpectedly succeeded';
  EXCEPTION
    WHEN raise_exception THEN
      IF SQLERRM = 'Non-chronological class move unexpectedly succeeded' THEN
        RAISE;
      END IF;
      IF position('must be later than the current placement date' in SQLERRM) = 0 THEN
        RAISE;
      END IF;
  END;

  -- Future-dated moves are not accepted by this first release.
  BEGIN
    PERFORM public.staff_record_student_class_placement(
      v_student_id, v_initial_class_id, CURRENT_DATE + 1,
      'Rejected future-dated move'
    );
    RAISE EXCEPTION 'Future-effective class placement unexpectedly succeeded';
  EXCEPTION
    WHEN raise_exception THEN
      IF SQLERRM = 'Future-effective class placement unexpectedly succeeded' THEN
        RAISE;
      END IF;
      IF position('only be recorded on or after its effective date' in SQLERRM) = 0 THEN
        RAISE;
      END IF;
  END;
END $$;

ROLLBACK;

SELECT 'PASS: registration, class placement, history, guard and date validation; all test data rolled back' AS result;
