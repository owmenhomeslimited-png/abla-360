-- ABLA 360: two-parent pupil registration support.
-- Safe additive change: existing guardian rows and the legacy registration RPC remain intact.
ALTER TABLE public.guardians ADD COLUMN IF NOT EXISTS email text;

CREATE OR REPLACE FUNCTION public.staff_save_student_registration_two_parents(
 p_student jsonb, p_student_id uuid DEFAULT NULL,
 p_mother jsonb DEFAULT NULL, p_father jsonb DEFAULT NULL,
 p_mother_id uuid DEFAULT NULL, p_father_id uuid DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
 v_student_id uuid; v_mother_id uuid; v_father_id uuid;
 v_admission_number text; v_full_name text;
BEGIN
 IF auth.uid() IS NULL OR NOT public.has_staff_role(ARRAY['proprietor','administrator']::text[]) THEN
  RAISE EXCEPTION 'Not authorised to register pupils' USING ERRCODE='42501';
 END IF;
 IF jsonb_typeof(p_student) IS DISTINCT FROM 'object' THEN RAISE EXCEPTION 'Student details are required'; END IF;
 v_admission_number:=NULLIF(btrim(p_student->>'admission_number'),'');
 v_full_name:=NULLIF(btrim(p_student->>'full_name'),'');
 IF v_admission_number IS NULL OR v_full_name IS NULL THEN RAISE EXCEPTION 'Admission number and full name are required'; END IF;
 IF (p_mother IS NOT NULL AND p_mother_id IS NOT NULL) OR (p_father IS NOT NULL AND p_father_id IS NOT NULL) THEN
  RAISE EXCEPTION 'Choose an existing parent or enter new details, not both';
 END IF;
 IF p_mother_id IS NOT NULL AND p_father_id IS NOT NULL AND p_mother_id=p_father_id THEN
  RAISE EXCEPTION 'Mother and father must be separate guardian records';
 END IF;

 IF p_student_id IS NULL THEN
  INSERT INTO public.students(admission_number,full_name,date_of_birth,gender,class_name,admission_date,enrolment_status,interests,hobbies,talents,favourite_subject_activity,aspirations,learning_preferences,positive_character_observations,conduct_development_notes,other_notes)
  VALUES(v_admission_number,v_full_name,NULLIF(p_student->>'date_of_birth','')::date,NULLIF(p_student->>'gender',''),NULLIF(p_student->>'class_name',''),NULLIF(p_student->>'admission_date','')::date,NULLIF(p_student->>'enrolment_status',''),NULLIF(p_student->>'interests',''),NULLIF(p_student->>'hobbies',''),NULLIF(p_student->>'talents',''),NULLIF(p_student->>'favourite_subject_activity',''),NULLIF(p_student->>'aspirations',''),NULLIF(p_student->>'learning_preferences',''),NULLIF(p_student->>'positive_character_observations',''),NULLIF(p_student->>'conduct_development_notes',''),NULLIF(p_student->>'other_notes',''))
  RETURNING id INTO v_student_id;
 ELSE
  UPDATE public.students SET admission_number=v_admission_number,full_name=v_full_name,date_of_birth=NULLIF(p_student->>'date_of_birth','')::date,gender=NULLIF(p_student->>'gender',''),class_name=NULLIF(p_student->>'class_name',''),admission_date=NULLIF(p_student->>'admission_date','')::date,enrolment_status=NULLIF(p_student->>'enrolment_status',''),interests=NULLIF(p_student->>'interests',''),hobbies=NULLIF(p_student->>'hobbies',''),talents=NULLIF(p_student->>'talents',''),favourite_subject_activity=NULLIF(p_student->>'favourite_subject_activity',''),aspirations=NULLIF(p_student->>'aspirations',''),learning_preferences=NULLIF(p_student->>'learning_preferences',''),positive_character_observations=NULLIF(p_student->>'positive_character_observations',''),conduct_development_notes=NULLIF(p_student->>'conduct_development_notes',''),other_notes=NULLIF(p_student->>'other_notes','')
  WHERE id=p_student_id RETURNING id INTO v_student_id;
  IF v_student_id IS NULL THEN RAISE EXCEPTION 'The pupil record was not found'; END IF;
 END IF;

 IF p_mother_id IS NOT NULL THEN
  SELECT id INTO v_mother_id FROM public.guardians WHERE id=p_mother_id AND lower(coalesce(relationship,''))='mother';
  IF v_mother_id IS NULL THEN RAISE EXCEPTION 'Selected mother not found or relationship is not Mother'; END IF;
 ELSIF p_mother IS NOT NULL THEN
  IF jsonb_typeof(p_mother) IS DISTINCT FROM 'object' OR NULLIF(btrim(p_mother->>'full_name'),'') IS NULL THEN RAISE EXCEPTION 'A valid mother name is required'; END IF;
  INSERT INTO public.guardians(full_name,relationship,phone,alternative_phone,email,address)
  VALUES(btrim(p_mother->>'full_name'),'Mother',NULLIF(btrim(p_mother->>'phone'),''),NULLIF(btrim(p_mother->>'alternative_phone'),''),NULLIF(lower(btrim(p_mother->>'email')),''),NULLIF(btrim(p_mother->>'address'),'')) RETURNING id INTO v_mother_id;
 END IF;
 IF p_father_id IS NOT NULL THEN
  SELECT id INTO v_father_id FROM public.guardians WHERE id=p_father_id AND lower(coalesce(relationship,''))='father';
  IF v_father_id IS NULL THEN RAISE EXCEPTION 'Selected father not found or relationship is not Father'; END IF;
 ELSIF p_father IS NOT NULL THEN
  IF jsonb_typeof(p_father) IS DISTINCT FROM 'object' OR NULLIF(btrim(p_father->>'full_name'),'') IS NULL THEN RAISE EXCEPTION 'A valid father name is required'; END IF;
  INSERT INTO public.guardians(full_name,relationship,phone,alternative_phone,email,address)
  VALUES(btrim(p_father->>'full_name'),'Father',NULLIF(btrim(p_father->>'phone'),''),NULLIF(btrim(p_father->>'alternative_phone'),''),NULLIF(lower(btrim(p_father->>'email')),''),NULLIF(btrim(p_father->>'address'),'')) RETURNING id INTO v_father_id;
 END IF;

 -- Add/update only supplied parent links; never delete or silently replace existing links.
 IF v_mother_id IS NOT NULL OR v_father_id IS NOT NULL THEN
  UPDATE public.student_guardians SET is_primary=false WHERE student_id=v_student_id;
 END IF;
 IF v_mother_id IS NOT NULL THEN
  INSERT INTO public.student_guardians(student_id,guardian_id,is_primary) VALUES(v_student_id,v_mother_id,true)
  ON CONFLICT(student_id,guardian_id) DO UPDATE SET is_primary=true;
 END IF;
 IF v_father_id IS NOT NULL THEN
  INSERT INTO public.student_guardians(student_id,guardian_id,is_primary) VALUES(v_student_id,v_father_id,v_mother_id IS NULL)
  ON CONFLICT(student_id,guardian_id) DO UPDATE SET is_primary=CASE WHEN v_mother_id IS NULL THEN true ELSE public.student_guardians.is_primary END;
 END IF;
 RETURN jsonb_build_object('success',true,'student_id',v_student_id,'mother_id',v_mother_id,'father_id',v_father_id);
END;
$function$;

REVOKE ALL ON FUNCTION public.staff_save_student_registration_two_parents(jsonb,uuid,jsonb,jsonb,uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.staff_save_student_registration_two_parents(jsonb,uuid,jsonb,jsonb,uuid,uuid) TO authenticated;
