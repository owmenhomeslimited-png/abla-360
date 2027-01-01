-- Restrict direct student-row reads for teaching staff to assigned classes.
-- Leadership and finance retain the school-wide reads required by registry and finance workflows.
-- This migration changes SELECT access only; student write policies are intentionally untouched.

CREATE OR REPLACE FUNCTION public.can_staff_read_student_class(p_student_class_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT
    EXISTS (
      SELECT 1
      FROM public.staff_profiles AS sp
      WHERE sp.user_id = (SELECT auth.uid())
        AND sp.is_active = true
        AND sp.role IN ('proprietor', 'administrator', 'finance')
    )
    OR (
      p_student_class_id IS NOT NULL
      AND EXISTS (
        SELECT 1
        FROM public.staff_profiles AS sp
        WHERE sp.user_id = (SELECT auth.uid())
          AND sp.is_active = true
          AND sp.role = 'teacher'
          AND (
            EXISTS (
              SELECT 1
              FROM public.academic_class_teacher_assignments AS cta
              WHERE cta.staff_profile_id = sp.id
                AND cta.class_id = p_student_class_id
                AND cta.academic_year = (
                  SELECT at.academic_year
                  FROM public.academic_terms AS at
                  WHERE at.is_current = true
                    AND at.is_active = true
                  ORDER BY at.start_date DESC
                  LIMIT 1
                )
                AND cta.is_active = true
                AND (cta.starts_on IS NULL OR cta.starts_on <= CURRENT_DATE)
                AND (cta.ends_on IS NULL OR cta.ends_on >= CURRENT_DATE)
            )
            OR EXISTS (
              SELECT 1
              FROM public.academic_subject_teacher_assignments AS sta
              JOIN public.class_subjects AS cs
                ON cs.id = sta.class_subject_id
              WHERE sta.staff_profile_id = sp.id
                AND cs.class_id = p_student_class_id
                AND sta.academic_year = (
                  SELECT at.academic_year
                  FROM public.academic_terms AS at
                  WHERE at.is_current = true
                    AND at.is_active = true
                  ORDER BY at.start_date DESC
                  LIMIT 1
                )
                AND cs.academic_year = sta.academic_year
                AND sta.is_active = true
                AND cs.is_active = true
            )
          )
      )
    );
$function$;

REVOKE ALL ON FUNCTION public.can_staff_read_student_class(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.can_staff_read_student_class(uuid) FROM anon;
GRANT EXECUTE ON FUNCTION public.can_staff_read_student_class(uuid) TO authenticated;

DROP POLICY IF EXISTS students_staff_read ON public.students;

CREATE POLICY students_staff_read
ON public.students
FOR SELECT
TO authenticated
USING (public.can_staff_read_student_class(academic_class_id));

COMMENT ON FUNCTION public.can_staff_read_student_class(uuid) IS
  'RLS helper: leadership and finance may read all student rows; teachers may read only students in currently assigned classes or subject classes for the current academic year.';

-- Rollback (run manually only if this migration must be reversed):
-- DROP POLICY IF EXISTS students_staff_read ON public.students;
-- CREATE POLICY students_staff_read
-- ON public.students
-- FOR SELECT TO authenticated
-- USING (public.has_staff_role(ARRAY['proprietor'::text, 'administrator'::text, 'teacher'::text, 'finance'::text]));
-- REVOKE ALL ON FUNCTION public.can_staff_read_student_class(uuid) FROM PUBLIC, anon, authenticated;
-- DROP FUNCTION IF EXISTS public.can_staff_read_student_class(uuid);
