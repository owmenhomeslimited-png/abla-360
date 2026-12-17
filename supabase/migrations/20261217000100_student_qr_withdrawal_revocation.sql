-- ABLA 360: QR credential revocation on pupil withdrawal.
-- Existing credentials are retained for audit; only revoked_at is set.

CREATE TABLE IF NOT EXISTS abla_private.student_qr_credential_events (
  event_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  credential_id uuid NOT NULL,
  student_id uuid NOT NULL,
  event_type text NOT NULL CHECK (event_type IN ('revoked')),
  reason text NOT NULL CHECK (length(btrim(reason)) BETWEEN 3 AND 250),
  actor_user_id uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE abla_private.student_qr_credential_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE abla_private.student_qr_credential_events FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.staff_revoke_student_qr_credential(
  p_student_id uuid,
  p_reason text
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_revoked_count integer := 0;
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1
    FROM public.staff_profiles sp
    WHERE sp.user_id = auth.uid()
      AND sp.is_active = true
      AND sp.role IN ('proprietor', 'administrator')
  ) THEN
    RAISE EXCEPTION 'Only active school leadership may revoke pupil QR credentials.';
  END IF;

  IF p_student_id IS NULL OR p_reason IS NULL
     OR length(btrim(p_reason)) < 3 OR length(btrim(p_reason)) > 250 THEN
    RAISE EXCEPTION 'A pupil ID and revocation reason of 3 to 250 characters are required.';
  END IF;

  WITH revoked AS (
    UPDATE abla_private.student_qr_credentials q
       SET revoked_at = now()
     WHERE q.student_id = p_student_id
       AND q.revoked_at IS NULL
    RETURNING q.credential_id, q.student_id
  ),
  audited AS (
    INSERT INTO abla_private.student_qr_credential_events
      (credential_id, student_id, event_type, reason, actor_user_id)
    SELECT r.credential_id, r.student_id, 'revoked', btrim(p_reason), auth.uid()
    FROM revoked r
    RETURNING event_id
  )
  SELECT count(*)::integer INTO v_revoked_count FROM audited;

  RETURN v_revoked_count;
END;
$function$;

REVOKE ALL ON FUNCTION public.staff_revoke_student_qr_credential(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.staff_revoke_student_qr_credential(uuid, text) TO authenticated;

CREATE OR REPLACE FUNCTION abla_private.auto_revoke_student_qr_credentials()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_student_id uuid;
  v_reason text;
BEGIN
  IF TG_OP = 'DELETE' THEN
    v_student_id := OLD.id;
    v_reason := 'Automatically revoked because the pupil record was deleted.';
  ELSE
    IF OLD.enrolment_status = 'Active' AND NEW.enrolment_status IS DISTINCT FROM 'Active' THEN
      v_student_id := NEW.id;
      v_reason := 'Automatically revoked because enrolment status changed from Active to ' ||
        coalesce(NEW.enrolment_status, 'NULL') || '.';
    ELSE
      RETURN NEW;
    END IF;
  END IF;

  WITH revoked AS (
    UPDATE abla_private.student_qr_credentials q
       SET revoked_at = now()
     WHERE q.student_id = v_student_id
       AND q.revoked_at IS NULL
    RETURNING q.credential_id, q.student_id
  )
  INSERT INTO abla_private.student_qr_credential_events
    (credential_id, student_id, event_type, reason, actor_user_id)
  SELECT r.credential_id, r.student_id, 'revoked', v_reason, auth.uid()
  FROM revoked r;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS students_auto_revoke_qr_on_withdrawal ON public.students;
CREATE TRIGGER students_auto_revoke_qr_on_withdrawal
AFTER UPDATE OF enrolment_status ON public.students
FOR EACH ROW
WHEN (OLD.enrolment_status = 'Active' AND NEW.enrolment_status IS DISTINCT FROM 'Active')
EXECUTE FUNCTION abla_private.auto_revoke_student_qr_credentials();

DROP TRIGGER IF EXISTS students_auto_revoke_qr_before_delete ON public.students;
CREATE TRIGGER students_auto_revoke_qr_before_delete
BEFORE DELETE ON public.students
FOR EACH ROW
EXECUTE FUNCTION abla_private.auto_revoke_student_qr_credentials();
