DROP POLICY IF EXISTS "Authorised staff can view academic terms" ON public.academic_terms;
DROP POLICY IF EXISTS academic_terms_teacher_read ON public.academic_terms;
CREATE POLICY academic_terms_authenticated_read
ON public.academic_terms
FOR SELECT TO authenticated
USING (public.has_staff_role(ARRAY['proprietor'::text,'administrator'::text,'finance'::text,'teacher'::text]));

DROP POLICY IF EXISTS lesson_plan_reviews_author_read ON public.lesson_plan_reviews;
DROP POLICY IF EXISTS lesson_plan_reviews_leadership_read ON public.lesson_plan_reviews;
CREATE POLICY lesson_plan_reviews_authenticated_read
ON public.lesson_plan_reviews
FOR SELECT TO authenticated
USING (
  public.has_staff_role(ARRAY['proprietor'::text,'administrator'::text])
  OR EXISTS (
    SELECT 1
    FROM public.lesson_plans lp
    WHERE lp.id = lesson_plan_reviews.lesson_plan_id
      AND lp.author_staff_profile_id IN (
        SELECT sp.id
        FROM public.staff_profiles sp
        WHERE sp.user_id = (SELECT auth.uid())
          AND sp.is_active
      )
  )
);
