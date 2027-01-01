-- ABLA 360 Parent PWA Web Push subscriptions.
-- This migration is staged only. Do not apply until the live migration history
-- has been reconciled with the repository migration baseline.
create table if not exists public.guardian_web_push_subscriptions (
  id uuid primary key default gen_random_uuid(),
  guardian_id uuid not null references public.guardians(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  endpoint text not null unique,
  p256dh text not null,
  auth text not null,
  user_agent text,
  consented_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint guardian_web_push_endpoint_https check (endpoint like 'https://%'),
  constraint guardian_web_push_keys_nonempty check (length(p256dh) > 10 and length(auth) > 5)
);

create index if not exists guardian_web_push_active_guardian_idx
  on public.guardian_web_push_subscriptions (guardian_id, last_seen_at desc)
  where revoked_at is null;

create index if not exists guardian_web_push_active_user_idx
  on public.guardian_web_push_subscriptions (user_id, last_seen_at desc)
  where revoked_at is null;

create table if not exists public.guardian_web_push_consent_events (
  id uuid primary key default gen_random_uuid(),
  guardian_id uuid not null references public.guardians(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  action text not null check (action in ('enabled','disabled','revoked')),
  method text not null default 'parent_portal',
  user_agent text,
  created_at timestamptz not null default now()
);

create index if not exists guardian_web_push_consent_guardian_idx
  on public.guardian_web_push_consent_events (guardian_id, created_at desc);

alter table public.guardian_web_push_subscriptions enable row level security;
alter table public.guardian_web_push_consent_events enable row level security;

-- No browser role receives direct access. The authenticated Edge Function uses
-- the service role only after verifying the caller's parent account and children.
revoke all on table public.guardian_web_push_subscriptions from anon, authenticated;
revoke all on table public.guardian_web_push_consent_events from anon, authenticated;
grant all on table public.guardian_web_push_subscriptions to service_role;
grant all on table public.guardian_web_push_consent_events to service_role;
