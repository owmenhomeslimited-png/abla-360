-- ABLA 360: keep the pupil-withdrawal QR revocation routine trigger-only.
-- PostgreSQL checks function EXECUTE privilege when a trigger is created;
-- revoking direct execution does not detach or disable the existing trigger.
-- The trigger remains owned by the database owner and continues to run on
-- the protected public.students status transition.

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_trigger t
    JOIN pg_proc p ON p.oid = t.tgfoid
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE NOT t.tgisinternal
      AND n.nspname = 'public'
      AND c.relname = 'students'
      AND p.oid = 'abla_private.auto_revoke_student_qr_credentials()'::regprocedure
  ) THEN
    RAISE EXCEPTION
      'Expected pupil-withdrawal QR revocation trigger is not attached; refusing ACL migration.';
  END IF;
END
$$;

REVOKE ALL
ON FUNCTION abla_private.auto_revoke_student_qr_credentials()
FROM PUBLIC, anon, authenticated;
