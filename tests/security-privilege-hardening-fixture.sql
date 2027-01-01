\set ON_ERROR_STOP on
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='anon') THEN CREATE ROLE anon NOLOGIN; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='service_role') THEN CREATE ROLE service_role NOLOGIN BYPASSRLS; END IF;
END $$;
CREATE SCHEMA IF NOT EXISTS auth;
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid
LANGUAGE sql STABLE
AS $$ SELECT nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
GRANT USAGE ON SCHEMA auth TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION auth.uid() TO anon, authenticated, service_role;
CREATE OR REPLACE FUNCTION public.has_staff_role(text[]) RETURNS boolean
LANGUAGE sql STABLE
AS $$ SELECT current_user = 'authenticated' $$;

CREATE TABLE public.school_funds (
  id integer PRIMARY KEY,
  created_by uuid,
  updated_by uuid,
  updated_at timestamptz
);
CREATE TABLE public.school_fund_allocation_rules (id integer PRIMARY KEY);
CREATE TABLE public.school_fund_daily_allocations (id integer PRIMARY KEY);
CREATE TABLE public.school_fund_daily_batches (id integer PRIMARY KEY);
CREATE TABLE public.school_fund_daily_sources (id integer PRIMARY KEY);
CREATE TABLE public.school_class_fee_distribution_settings (id integer PRIMARY KEY);
CREATE TABLE public.school_class_fee_teacher_eligibility (id integer PRIMARY KEY);
CREATE TABLE public.school_class_fee_teacher_shares (id integer PRIMARY KEY);
CREATE TABLE public.school_class_fee_weekly_batches (id integer PRIMARY KEY);

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'school_funds','school_fund_allocation_rules','school_fund_daily_allocations',
    'school_fund_daily_batches','school_fund_daily_sources',
    'school_class_fee_distribution_settings','school_class_fee_teacher_eligibility',
    'school_class_fee_teacher_shares','school_class_fee_weekly_batches'
  ] LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
    EXECUTE format('CREATE POLICY %I ON public.%I FOR ALL TO authenticated USING (true) WITH CHECK (true)', t || '_authenticated_fixture', t);
    EXECUTE format('GRANT ALL ON public.%I TO anon, authenticated, service_role', t);
  END LOOP;
END $$;

CREATE OR REPLACE FUNCTION public.add_school_class_fee_teacher_eligibility(
  p_staff_profile_id uuid, p_effective_from date, p_effective_until date
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$ BEGIN
  IF auth.uid() IS NULL OR NOT public.has_staff_role(ARRAY['proprietor','administrator']) THEN
    RAISE EXCEPTION 'not authorised';
  END IF;
END $$;
CREATE OR REPLACE FUNCTION public.close_school_class_fee_teacher_eligibility(
  p_eligibility_id uuid, p_effective_until date
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$ BEGIN
  IF auth.uid() IS NULL OR NOT public.has_staff_role(ARRAY['proprietor','administrator']) THEN
    RAISE EXCEPTION 'not authorised';
  END IF;
END $$;
CREATE OR REPLACE FUNCTION public.update_school_class_fee_distribution_settings(
  p_development_percentage numeric, p_teachers_percentage numeric
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$ BEGIN
  IF auth.uid() IS NULL OR NOT public.has_staff_role(ARRAY['proprietor','administrator']) THEN
    RAISE EXCEPTION 'not authorised';
  END IF;
END $$;
CREATE OR REPLACE FUNCTION public.set_school_fund_updated_at() RETURNS trigger
LANGUAGE plpgsql
AS $$ BEGIN NEW.updated_at = now(); NEW.updated_by = auth.uid(); RETURN NEW; END $$;
GRANT EXECUTE ON FUNCTION public.add_school_class_fee_teacher_eligibility(uuid,date,date) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.close_school_class_fee_teacher_eligibility(uuid,date) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.update_school_class_fee_distribution_settings(numeric,numeric) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.set_school_fund_updated_at() TO anon, authenticated, service_role;
CREATE TRIGGER school_funds_set_updated_at BEFORE UPDATE ON public.school_funds
FOR EACH ROW EXECUTE FUNCTION public.set_school_fund_updated_at();
INSERT INTO public.school_funds(id,created_by,updated_by) VALUES
(1,'11111111-1111-4111-8111-111111111111','11111111-1111-4111-8111-111111111111');
