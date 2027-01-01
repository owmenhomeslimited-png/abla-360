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


-- Durable, idempotent outbox for published school announcements.
create table if not exists public.guardian_web_push_deliveries (
  id uuid primary key default gen_random_uuid(),
  announcement_id uuid not null references public.school_announcements(id) on delete cascade,
  guardian_id uuid not null references public.guardians(id) on delete cascade,
  status text not null default 'queued'
    check (status in ('queued','processing','sent','no_device','cancelled','failed')),
  attempts integer not null default 0 check (attempts >= 0),
  last_error text,
  created_at timestamptz not null default now(),
  processed_at timestamptz,
  unique (announcement_id, guardian_id)
);

create index if not exists guardian_web_push_deliveries_queue_idx
  on public.guardian_web_push_deliveries (created_at, id)
  where status = 'queued';

alter table public.guardian_web_push_deliveries enable row level security;
revoke all on table public.guardian_web_push_deliveries from anon, authenticated;
grant all on table public.guardian_web_push_deliveries to service_role;

create or replace function public.enqueue_parent_announcement_web_push()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status = 'published'
     and (tg_op = 'INSERT' or old.status is distinct from 'published') then

    insert into public.guardian_web_push_deliveries (announcement_id, guardian_id)
    select new.id, eligible.guardian_id
    from (
      select distinct ga.guardian_id
      from public.guardian_accounts ga
      join public.student_guardians sg on sg.guardian_id = ga.guardian_id
      join public.students s on s.id = sg.student_id
      where ga.is_active = true
        and s.enrolment_status = 'active'
        and s.admission_number !~* '(test|demo|sample)'
        and s.full_name !~* '(test|demo|sample)'
        and (
          new.audience = 'all_parents'
          or (new.audience = 'selected_parents' and exists (
            select 1
            from public.announcement_recipients ar
            where ar.announcement_id = new.id
              and ar.guardian_id = ga.guardian_id
          ))
        )
    ) eligible
    on conflict (announcement_id, guardian_id) do nothing;
  end if;
  return new;
end;
$function$;

revoke all on function public.enqueue_parent_announcement_web_push() from public, anon, authenticated;
drop trigger if exists trg_enqueue_parent_announcement_web_push on public.school_announcements;
create trigger trg_enqueue_parent_announcement_web_push
after insert or update of status on public.school_announcements
for each row execute function public.enqueue_parent_announcement_web_push();
