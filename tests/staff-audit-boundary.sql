-- Isolated regression checks for the ABLA 360 staff audit write/read boundary.
-- This test inspects schema and grants only; it inserts no audit or school records.
DO $test$
DECLARE
  v_rls boolean;
  v_policy text;
BEGIN
  SELECT c.relrowsecurity INTO v_rls
  FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
  WHERE n.nspname='public' AND c.relname='audit_logs';
  IF v_rls IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'audit_logs must have row-level security enabled';
  END IF;

  IF NOT has_table_privilege('service_role','public.audit_logs','INSERT') THEN
    RAISE EXCEPTION 'service_role must be able to insert audit events';
  END IF;
  IF has_table_privilege('anon','public.audit_logs','SELECT')
     OR has_table_privilege('anon','public.audit_logs','INSERT')
     OR has_table_privilege('anon','public.audit_logs','UPDATE')
     OR has_table_privilege('anon','public.audit_logs','DELETE') THEN
    RAISE EXCEPTION 'anon must not have audit_logs table privileges';
  END IF;
  IF has_table_privilege('authenticated','public.audit_logs','INSERT')
     OR has_table_privilege('authenticated','public.audit_logs','UPDATE')
     OR has_table_privilege('authenticated','public.audit_logs','DELETE') THEN
    RAISE EXCEPTION 'authenticated users must not write or delete audit rows directly';
  END IF;
  IF NOT has_table_privilege('authenticated','public.audit_logs','SELECT') THEN
    RAISE EXCEPTION 'authenticated leadership read policy requires SELECT privilege';
  END IF;

  SELECT pg_get_expr(pol.polqual,pol.polrelid) INTO v_policy
  FROM pg_policy pol
  JOIN pg_class c ON c.oid=pol.polrelid
  JOIN pg_namespace n ON n.oid=c.relnamespace
  WHERE n.nspname='public' AND c.relname='audit_logs'
    AND pol.polname='audit_logs_leadership_read' AND pol.polcmd='r';
  IF v_policy IS NULL
     OR position('proprietor' IN v_policy)=0
     OR position('administrator' IN v_policy)=0 THEN
    RAISE EXCEPTION 'Leadership-only audit read policy is missing or incomplete';
  END IF;
END;
$test$;
