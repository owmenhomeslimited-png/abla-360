\set ON_ERROR_STOP on
BEGIN;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='anon') THEN CREATE ROLE anon NOLOGIN; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
END $$;

CREATE SCHEMA IF NOT EXISTS auth;
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid
LANGUAGE sql STABLE
AS $$ SELECT NULLIF(current_setting('request.jwt.claim.sub', true), '')::uuid $$;

CREATE TABLE public.students (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  admission_number text NOT NULL UNIQUE,
  full_name text NOT NULL,
  date_of_birth date,
  gender text,
  class_name text,
  admission_date date,
  enrolment_status text NOT NULL DEFAULT 'Active',
  interests text, hobbies text, talents text, favourite_subject_activity text,
  aspirations text, learning_preferences text, positive_character_observations text,
  conduct_development_notes text, other_notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.guardians (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  full_name text NOT NULL,
  relationship text,
  phone text,
  alternative_phone text,
  address text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.student_guardians (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  student_id uuid NOT NULL REFERENCES public.students(id) ON DELETE RESTRICT,
  guardian_id uuid NOT NULL REFERENCES public.guardians(id) ON DELETE RESTRICT,
  is_primary boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(student_id, guardian_id)
);

CREATE OR REPLACE FUNCTION public.has_staff_role(required_roles text[])
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=''
AS $ SELECT current_setting('test.staff_role', true) = ANY(required_roles) $;

\i supabase/migrations/20261226000100_add_two_parent_registration.sql

SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
SELECT set_config('test.staff_role','proprietor',true);

DO $$
DECLARE
  v_result jsonb;
  v_student uuid;
  v_mother uuid;
  v_father uuid;
  v_other uuid;
  v_count integer;
  v_primary_count integer;
BEGIN
  v_result := public.staff_save_student_registration_two_parents(
    '{"admission_number":"TEST-001","full_name":"Test Pupil","class_name":"N1","enrolment_status":"Active"}'::jsonb,
    NULL,
    '{"full_name":"Test Mother","phone":"0200000001","email":"mother@example.test"}'::jsonb,
    '{"full_name":"Test Father","phone":"0200000002","email":"father@example.test"}'::jsonb,
    NULL,NULL
  );
  v_student := (v_result->>'student_id')::uuid;
  v_mother := (v_result->>'mother_id')::uuid;
  v_father := (v_result->>'father_id')::uuid;
  IF v_student IS NULL OR v_mother IS NULL OR v_father IS NULL THEN RAISE EXCEPTION 'New two-parent registration failed'; END IF;
  IF (SELECT email FROM public.guardians WHERE id=v_mother) <> 'mother@example.test' THEN RAISE EXCEPTION 'Mother email was not saved'; END IF;
  IF (SELECT email FROM public.guardians WHERE id=v_father) <> 'father@example.test' THEN RAISE EXCEPTION 'Father email was not saved'; END IF;
  IF NOT (SELECT is_primary FROM public.student_guardians WHERE student_id=v_student AND guardian_id=v_mother) THEN RAISE EXCEPTION 'Mother should be primary when both parents are supplied'; END IF;
  IF (SELECT is_primary FROM public.student_guardians WHERE student_id=v_student AND guardian_id=v_father) THEN RAISE EXCEPTION 'Father should be linked as non-primary when both parents are supplied'; END IF;

  INSERT INTO public.guardians(full_name,relationship) VALUES('Other Guardian','Guardian') RETURNING id INTO v_other;
  INSERT INTO public.student_guardians(student_id,guardian_id,is_primary) VALUES(v_student,v_other,false);

  PERFORM public.staff_save_student_registration_two_parents(
    '{"admission_number":"TEST-001","full_name":"Test Pupil Updated","class_name":"N2","enrolment_status":"Active"}'::jsonb,
    v_student,NULL,NULL,v_mother,v_father
  );
  SELECT count(*) INTO v_count FROM public.student_guardians WHERE student_id=v_student;
  IF v_count <> 3 THEN RAISE EXCEPTION 'Existing guardian link was deleted'; END IF;
  SELECT count(*) INTO v_primary_count FROM public.student_guardians WHERE student_id=v_student AND is_primary;
  IF v_primary_count <> 1 THEN RAISE EXCEPTION 'Expected exactly one primary guardian after update'; END IF;

  v_result := public.staff_save_student_registration_two_parents(
    '{"admission_number":"TEST-002","full_name":"Father Only Pupil","class_name":"N1","enrolment_status":"Active"}'::jsonb,
    NULL,NULL,NULL,NULL,v_father
  );
  v_student := (v_result->>'student_id')::uuid;
  IF NOT (SELECT is_primary FROM public.student_guardians WHERE student_id=v_student AND guardian_id=v_father) THEN RAISE EXCEPTION 'Father should be primary when he is the only supplied parent'; END IF;
END $$;

SELECT set_config('test.staff_role','teacher',true);
DO $$
DECLARE v_blocked boolean := false;
BEGIN
  BEGIN
    PERFORM public.staff_save_student_registration_two_parents(
      '{"admission_number":"TEST-UNAUTH","full_name":"Unauthorised Pupil"}'::jsonb
    );
  EXCEPTION WHEN insufficient_privilege THEN v_blocked := true;
  END;
  IF NOT v_blocked THEN RAISE EXCEPTION 'Unauthorised registration was not blocked'; END IF;
  IF EXISTS (SELECT 1 FROM public.students WHERE admission_number='TEST-UNAUTH') THEN
    RAISE EXCEPTION 'Unauthorised pupil record was created';
  END IF;
END $$;

ROLLBACK;
