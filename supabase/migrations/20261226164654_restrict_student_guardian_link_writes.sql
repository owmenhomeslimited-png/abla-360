-- ABLA 360: only proprietor and administrator may create or change
-- pupil-to-guardian relationships. Finance retains read access for billing.
-- Existing family links and guardian records are not modified.

DROP POLICY IF EXISTS student_guardians_authorised_insert
ON public.student_guardians;

CREATE POLICY student_guardians_authorised_insert
ON public.student_guardians
FOR INSERT
TO authenticated
WITH CHECK (
  public.has_staff_role(ARRAY['proprietor', 'administrator']::text[])
);

DROP POLICY IF EXISTS student_guardians_authorised_update
ON public.student_guardians;

CREATE POLICY student_guardians_authorised_update
ON public.student_guardians
FOR UPDATE
TO authenticated
USING (
  public.has_staff_role(ARRAY['proprietor', 'administrator']::text[])
)
WITH CHECK (
  public.has_staff_role(ARRAY['proprietor', 'administrator']::text[])
);
