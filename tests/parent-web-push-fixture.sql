-- Synthetic PostgreSQL 17 fixture for the Parent Web Push migration.
-- No production pupil, guardian, auth or announcement records are copied.
CREATE ROLE anon NOLOGIN;
CREATE ROLE authenticated NOLOGIN;
CREATE ROLE service_role NOLOGIN BYPASSRLS;

CREATE SCHEMA auth;
CREATE TABLE auth.users (id uuid PRIMARY KEY);
CREATE TABLE public.guardians (id uuid PRIMARY KEY);
CREATE TABLE public.students (
  id uuid PRIMARY KEY,
  admission_number text NOT NULL,
  full_name text NOT NULL,
  enrolment_status text NOT NULL
);
CREATE TABLE public.guardian_accounts (
  guardian_id uuid NOT NULL UNIQUE REFERENCES public.guardians(id),
  user_id uuid NOT NULL UNIQUE REFERENCES auth.users(id),
  is_active boolean NOT NULL DEFAULT true
);
CREATE TABLE public.student_guardians (
  student_id uuid NOT NULL REFERENCES public.students(id),
  guardian_id uuid NOT NULL REFERENCES public.guardians(id),
  PRIMARY KEY (student_id, guardian_id)
);
CREATE TABLE public.school_announcements (
  id uuid PRIMARY KEY,
  status text NOT NULL,
  audience text NOT NULL
);
CREATE TABLE public.announcement_recipients (
  announcement_id uuid NOT NULL REFERENCES public.school_announcements(id) ON DELETE CASCADE,
  guardian_id uuid NOT NULL REFERENCES public.guardians(id) ON DELETE CASCADE,
  PRIMARY KEY (announcement_id, guardian_id)
);
