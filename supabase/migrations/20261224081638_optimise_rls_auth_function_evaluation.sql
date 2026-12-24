DO $$
DECLARE
  p record;
  v_sql text;
  v_qual text;
  v_check text;
BEGIN
  FOR p IN
    SELECT schemaname, tablename, policyname, qual, with_check
    FROM pg_policies
    WHERE schemaname = 'public'
      AND (
        coalesce(qual, '') ~* 'auth\.(uid|role|jwt)\s*\(\)'
        OR coalesce(with_check, '') ~* 'auth\.(uid|role|jwt)\s*\(\)'
        OR coalesce(qual, '') ~* 'current_setting\s*\('
        OR coalesce(with_check, '') ~* 'current_setting\s*\('
      )
  LOOP
    v_qual := CASE WHEN p.qual IS NULL THEN NULL ELSE
      regexp_replace(p.qual, 'auth\.(uid|role|jwt)\s*\(\)', '(select auth.\1())', 'gi') END;
    v_check := CASE WHEN p.with_check IS NULL THEN NULL ELSE
      regexp_replace(p.with_check, 'auth\.(uid|role|jwt)\s*\(\)', '(select auth.\1())', 'gi') END;
    v_sql := format('ALTER POLICY %I ON %I.%I', p.policyname, p.schemaname, p.tablename);
    IF v_qual IS NOT NULL THEN
      v_sql := v_sql || format(' USING (%s)', v_qual);
    END IF;
    IF v_check IS NOT NULL THEN
      v_sql := v_sql || format(' WITH CHECK (%s)', v_check);
    END IF;
    EXECUTE v_sql;
  END LOOP;
END
$$;
