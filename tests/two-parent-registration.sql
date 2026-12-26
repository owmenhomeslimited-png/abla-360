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
AS $$ SELECT current_setting('test.staff_role', true) = ANY(required_roles) $$;

\i supabase/migrations/20261226000100_add_two_parent_registration.sql

ALTER TABLE public.student_guardians ENABLE ROW LEVEL SECURITY;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.student_guardians TO authenticated;
CREATE POLICY student_guardians_authorised_read ON public.student_guardians FOR SELECT TO authenticated USING (public.has_staff_role(ARRAY['proprietor','administrator','finance']::text[]));
CREATE POLICY student_guardians_authorised_delete ON public.student_guardians FOR DELETE TO authenticated USING (public.has_staff_role(ARRAY['proprietor','administrator']::text[]));
\i supabase/migrations/20261226164654_restrict_student_guardian_link_writes.sql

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


-- Verify that finance retains read access but cannot add or change family links.
INSERT INTO public.students(admission_number,full_name) VALUES('TEST-RLS-001','RLS Pupil') RETURNING id \gset pupil_
SELECT set_config('test.student_id', :'pupil_id', true);
INSERT INTO public.guardians(full_name,relationship) VALUES('RLS Guardian One','Mother') RETURNING id \gset guardian_one_
SELECT set_config('test.guardian_one_id', :'guardian_one_id', true);
INSERT INTO public.guardians(full_name,relationship) VALUES('RLS Guardian Two','Father') RETURNING id \gset guardian_two_
SELECT set_config('test.guardian_two_id', :'guardian_two_id', true);
INSERT INTO public.student_guardians(student_id,guardian_id,is_primary)
VALUES (:'pupil_id', :'guardian_one_id', true);

SELECT set_config('test.staff_role','finance',true);
SET ROLE authenticated;
DO $$
DECLARE v_blocked boolean := false; v_rows integer;
BEGIN
  IF (SELECT count(*) FROM public.student_guardians) < 1 THEN
    RAISE EXCEPTION 'Finance role should retain read access to family links';
  END IF;
  BEGIN
    INSERT INTO public.student_guardians(student_id,guardian_id,is_primary)
    VALUES (current_setting('test.student_id')::uuid, current_setting('test.guardian_two_id')::uuid, false);
  EXCEPTION WHEN insufficient_privilege THEN v_blocked := true;
  END;
  IF NOT v_blocked THEN RAISE EXCEPTION 'Finance role was able to create a family link'; END IF;

  UPDATE public.student_guardians
  SET is_primary=false
  WHERE student_id=current_setting('test.student_id')::uuid AND guardian_id=current_setting('test.guardian_one_id')::uuid;
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  IF v_rows <> 0 THEN RAISE EXCEPTION 'Finance role was able to update a family link'; END IF;
END $$;
RESET ROLE;

SELECT set_config('test.staff_role','administrator',true);
SET ROLE authenticated;
INSERT INTO public.student_guardians(student_id,guardian_id,is_primary)
VALUES (current_setting('test.student_id')::uuid, current_setting('test.guardian_two_id')::uuid, false);
UPDATE public.student_guardians
SET is_primary=false
WHERE student_id=current_setting('test.student_id')::uuid AND guardian_id=current_setting('test.guardian_one_id')::uuid;
RESET ROLE;

DO $$
BEGIN
  IF (SELECT count(*) FROM public.student_guardians WHERE student_id=current_setting('test.student_id')::uuid) <> 2 THEN
    RAISE EXCEPTION 'Administrator should be able to maintain family links';
  END IF;
  IF EXISTS (SELECT 1 FROM public.student_guardians WHERE student_id=current_setting('test.student_id')::uuid AND guardian_id=current_setting('test.guardian_one_id')::uuid AND is_primary) THEN
    RAISE EXCEPTION 'Administrator update did not apply';
  END IF;
END $$;

ROLLBACK;
