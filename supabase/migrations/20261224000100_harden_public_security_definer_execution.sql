-- Tighten exposed SECURITY DEFINER function execution.
-- Trigger functions remain attached to their existing triggers; authenticated
-- grants are retained for compatibility with authorised application workflows.
DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT p.oid::regprocedure AS signature
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.prosecdef
      AND has_function_privilege('anon', p.oid, 'EXECUTE')
  LOOP
    EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon', r.signature);
  END LOOP;
END
$$;

CREATE OR REPLACE FUNCTION public.generate_abla_invoice_number()
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF auth.uid() IS NULL
     OR NOT public.has_staff_role(ARRAY['proprietor', 'administrator', 'finance']::text[]) THEN
    RAISE EXCEPTION 'You are not authorised to generate an ABLA invoice number.';
  END IF;

  RETURN 'ABLA-INV-' || pg_catalog.to_char(current_date, 'YYYY') || '-' ||
         pg_catalog.lpad(pg_catalog.nextval('public.abla_invoice_number_seq'::regclass)::text, 6, '0');
END;
$$;

GRANT EXECUTE ON FUNCTION public.generate_abla_invoice_number() TO authenticated;
ALTER FUNCTION public.set_updated_at() SET search_path = pg_catalog;
