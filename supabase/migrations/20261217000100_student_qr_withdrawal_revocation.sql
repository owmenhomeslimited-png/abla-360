-- ABLA 360: QR credential revocation on pupil withdrawal.
-- Existing credentials are retained for audit; only revoked_at is set.
-- Hard deletion of pupils remains blocked by the existing restrictive FK.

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

-- Revoke any legacy active credential belonging to a pupil who is not Active.
WITH revoked AS (
  UPDATE abla_private.student_qr_credentials q
     SET revoked_at = now(),
         revocation_reason = 'Automatically revoked during QR lifecycle rollout because enrolment status was not Active.'
    FROM public.students s
   WHERE s.id = q.student_id
     AND s.enrolment_status IS DISTINCT FROM 'Active'
     AND q.revoked_at IS NULL
  RETURNING q.id, q.student_id
)
INSERT INTO abla_private.student_qr_credential_events
  (credential_id, student_id, event_type, reason, actor_user_id)
SELECT r.id, r.student_id, 'revoked',
       'Automatically revoked during QR lifecycle rollout because enrolment status was not Active.',
       NULL
FROM revoked r;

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
       SET revoked_at = now(),
           revocation_reason = btrim(p_reason)
     WHERE q.student_id = p_student_id
       AND q.revoked_at IS NULL
    RETURNING q.id, q.student_id
  ),
  audited AS (
    INSERT INTO abla_private.student_qr_credential_events
      (credential_id, student_id, event_type, reason, actor_user_id)
    SELECT r.id, r.student_id, 'revoked', btrim(p_reason), auth.uid()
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
  v_reason text;
BEGIN
  IF OLD.enrolment_status = 'Active' AND NEW.enrolment_status IS DISTINCT FROM 'Active' THEN
    v_reason := 'Automatically revoked because enrolment status changed from Active to ' ||
      coalesce(NEW.enrolment_status, 'NULL') || '.';

    WITH revoked AS (
      UPDATE abla_private.student_qr_credentials q
         SET revoked_at = now(),
             revocation_reason = v_reason
       WHERE q.student_id = NEW.id
         AND q.revoked_at IS NULL
      RETURNING q.id, q.student_id
    )
    INSERT INTO abla_private.student_qr_credential_events
      (credential_id, student_id, event_type, reason, actor_user_id)
    SELECT r.id, r.student_id, 'revoked', v_reason, auth.uid()
    FROM revoked r;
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
