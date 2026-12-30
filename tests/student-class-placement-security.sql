-- Read-only security boundary checks for student class placement.
DO $$
BEGIN
  IF to_regclass('public.student_class_placements') IS NULL THEN
    RAISE EXCEPTION 'Missing student_class_placements table';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname = 'student_class_placements'
      AND c.relrowsecurity
  ) THEN
    RAISE EXCEPTION 'RLS is not enabled on student_class_placements';
  END IF;
  IF has_table_privilege('anon','public.student_class_placements','SELECT')
     OR has_table_privilege('anon','public.student_class_placements','INSERT')
     OR has_table_privilege('authenticated','public.student_class_placements','INSERT')
     OR has_table_privilege('authenticated','public.student_class_placements','UPDATE')
     OR has_table_privilege('authenticated','public.student_class_placements','DELETE') THEN
    RAISE EXCEPTION 'Placement history must be read-only through the Data API';
  END IF;
  IF NOT has_table_privilege('authenticated','public.student_class_placements','SELECT') THEN
    RAISE EXCEPTION 'Authenticated staff cannot read permitted placement history';
  END IF;
  IF NOT has_function_privilege('authenticated','public.staff_record_student_class_placement(uuid,uuid,date,text)','EXECUTE')
     OR has_function_privilege('anon','public.staff_record_student_class_placement(uuid,uuid,date,text)','EXECUTE') THEN
    RAISE EXCEPTION 'Placement RPC execute grants are incorrect';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public'
      AND tablename='student_class_placements'
      AND policyname='student_class_placements_staff_read'
      AND cmd='SELECT'
  ) THEN
    RAISE EXCEPTION 'Staff read policy is missing';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgname='students_guard_class_change'
      AND tgrelid='public.students'::regclass
      AND NOT tgisinternal
  ) THEN
    RAISE EXCEPTION 'Class-change guard trigger is missing';
  END IF;
END $$;

SELECT 'PASS: class-placement table, RLS, RPC grants and class-change guard' AS result;
