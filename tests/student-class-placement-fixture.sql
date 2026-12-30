-- Minimal PostgreSQL 17 fixture for isolated class-placement migration tests.
-- This is not a copy of production pupil data.
CREATE ROLE anon NOLOGIN;
CREATE ROLE authenticated NOLOGIN;

CREATE SCHEMA auth;
CREATE TABLE auth.users (id uuid PRIMARY KEY);
CREATE OR REPLACE FUNCTION auth.uid()
RETURNS uuid
LANGUAGE sql
STABLE
AS $function$
  SELECT NULLIF(current_setting('request.jwt.claim.sub', true), '')::uuid;
$function$;
GRANT USAGE ON SCHEMA auth TO authenticated;
GRANT EXECUTE ON FUNCTION auth.uid() TO authenticated;

CREATE TABLE public.staff_profiles (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id),
  role text NOT NULL,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE OR REPLACE FUNCTION public.has_staff_role(p_roles text[])
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.staff_profiles AS sp
    WHERE sp.user_id = auth.uid()
      AND sp.is_active = true
      AND sp.role = ANY(p_roles)
  );
$function$;
GRANT EXECUTE ON FUNCTION public.has_staff_role(text[]) TO authenticated;

CREATE TABLE public.academic_classes (
  id uuid PRIMARY KEY,
  class_name text NOT NULL UNIQUE,
  is_active boolean NOT NULL DEFAULT true,
  display_order integer NOT NULL
);

CREATE TABLE public.students (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  admission_number text NOT NULL UNIQUE,
  full_name text NOT NULL,
  class_name text,
  academic_class_id uuid REFERENCES public.academic_classes(id),
  admission_date date,
  enrolment_status text NOT NULL DEFAULT 'Active',
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.audit_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id uuid REFERENCES auth.users(id),
  action text NOT NULL,
  table_name text NOT NULL,
  record_id uuid,
  details jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

GRANT USAGE ON SCHEMA public TO authenticated;
GRANT SELECT, UPDATE ON public.students TO authenticated;
GRANT SELECT ON public.academic_classes TO authenticated;
GRANT SELECT ON public.staff_profiles TO authenticated;

INSERT INTO auth.users(id)
VALUES ('30000000-0000-4000-8000-000000000001');

INSERT INTO public.staff_profiles(user_id, role, is_active)
VALUES ('30000000-0000-4000-8000-000000000001', 'proprietor', true);

INSERT INTO public.academic_classes(id, class_name, is_active, display_order)
VALUES
 ('10000000-0000-4000-8000-000000000001', 'Nursery 1', true, 1),
 ('10000000-0000-4000-8000-000000000002', 'Nursery 2', true, 2),
 ('10000000-0000-4000-8000-000000000003', 'KG 2', true, 3);

-- Existing pupil baseline to prove migration backfill does not invent a date.
INSERT INTO public.students(
  id, admission_number, full_name, class_name, academic_class_id,
  admission_date, enrolment_status
)
VALUES (
  '20000000-0000-4000-8000-000000000001',
  'FIXTURE-LEGACY-001', 'Legacy Fixture Pupil', 'Nursery 1',
  '10000000-0000-4000-8000-000000000001',
  DATE '2026-09-07', 'Active'
);

-- Registration RPC stub with the same signature and the class fields used by
-- the live registration function. The migration's insert triggers are real.
CREATE OR REPLACE FUNCTION public.staff_save_student_registration_two_parents(
  p_student jsonb,
  p_student_id uuid DEFAULT NULL,
  p_mother jsonb DEFAULT NULL,
  p_father jsonb DEFAULT NULL,
  p_mother_id uuid DEFAULT NULL,
  p_father_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_student_id uuid;
BEGIN
  IF auth.uid() IS NULL
     OR NOT public.has_staff_role(ARRAY['proprietor','administrator']::text[]) THEN
    RAISE EXCEPTION 'Not authorised to register pupils' USING ERRCODE = '42501';
  END IF;
  INSERT INTO public.students(
    admission_number, full_name, class_name, admission_date, enrolment_status
  )
  VALUES (
    p_student->>'admission_number',
    p_student->>'full_name',
    p_student->>'class_name',
    NULLIF(p_student->>'admission_date','')::date,
    COALESCE(NULLIF(p_student->>'enrolment_status',''), 'Active')
  )
  RETURNING id INTO v_student_id;
  RETURN jsonb_build_object('success', true, 'student_id', v_student_id);
END;
$function$;
GRANT EXECUTE ON FUNCTION public.staff_save_student_registration_two_parents(jsonb,uuid,jsonb,jsonb,uuid,uuid) TO authenticated;
