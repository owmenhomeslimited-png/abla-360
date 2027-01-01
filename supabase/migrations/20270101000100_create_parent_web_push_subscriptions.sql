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
  next_attempt_at timestamptz not null default now(),
  processing_started_at timestamptz,
  claim_token uuid,
  last_error text,
  created_at timestamptz not null default now(),
  processed_at timestamptz,
  unique (announcement_id, guardian_id)
);

create index if not exists guardian_web_push_deliveries_queue_idx
  on public.guardian_web_push_deliveries (next_attempt_at, created_at, id)
  where status = 'queued';

create index if not exists guardian_web_push_deliveries_processing_idx
  on public.guardian_web_push_deliveries (processing_started_at, id)
  where status = 'processing';

alter table public.guardian_web_push_deliveries enable row level security;
revoke all on table public.guardian_web_push_deliveries from anon, authenticated;
grant all on table public.guardian_web_push_deliveries to service_role;

-- Enqueue all-parent announcements at publication time. For selected-parent
-- announcements, the publishing RPC inserts the announcement before its
-- recipient rows, so a separate recipient trigger below enqueues each eligible
-- selected guardian when that row is inserted.
create or replace function public.enqueue_parent_announcement_web_push()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status = 'published'
     and (tg_op = 'INSERT' or old.status is distinct from 'published' or old.audience is distinct from new.audience) then

    if new.audience = 'all_parents' then
      insert into public.guardian_web_push_deliveries (announcement_id, guardian_id)
      select new.id, eligible.guardian_id
      from (
        select distinct ga.guardian_id
        from public.guardian_accounts ga
        join public.student_guardians sg on sg.guardian_id = ga.guardian_id
        join public.students s on s.id = sg.student_id
        where ga.is_active = true
          and lower(btrim(s.enrolment_status)) = 'active'
          and s.admission_number !~* '\m(test|demo|sample)\M'
          and s.full_name !~* '\m(test|demo|sample)\M'
      ) eligible
      on conflict (announcement_id, guardian_id) do nothing;

    elsif new.audience = 'selected_parents' then
      insert into public.guardian_web_push_deliveries (announcement_id, guardian_id)
      select new.id, eligible.guardian_id
      from (
        select distinct ar.guardian_id
        from public.announcement_recipients ar
        join public.guardian_accounts ga on ga.guardian_id = ar.guardian_id
        join public.student_guardians sg on sg.guardian_id = ga.guardian_id
        join public.students s on s.id = sg.student_id
        where ar.announcement_id = new.id
          and ga.is_active = true
          and lower(btrim(s.enrolment_status)) = 'active'
          and s.admission_number !~* '\m(test|demo|sample)\M'
          and s.full_name !~* '\m(test|demo|sample)\M'
      ) eligible
      on conflict (announcement_id, guardian_id) do nothing;
    end if;
  end if;
  return new;
end;
$function$;

revoke all on function public.enqueue_parent_announcement_web_push() from public, anon, authenticated;
drop trigger if exists trg_enqueue_parent_announcement_web_push on public.school_announcements;
create trigger trg_enqueue_parent_announcement_web_push
after insert or update of status, audience on public.school_announcements
for each row execute function public.enqueue_parent_announcement_web_push();


-- Selected-recipient rows are inserted after the announcement row by
-- staff_portal_publish_announcement(). Enqueue here so selected-parent pushes
-- are not lost because the publication trigger ran before recipients existed.
create or replace function public.enqueue_selected_parent_announcement_web_push()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  insert into public.guardian_web_push_deliveries (announcement_id, guardian_id)
  select a.id, new.guardian_id
  from public.school_announcements a
  join public.guardian_accounts ga on ga.guardian_id = new.guardian_id
  join public.student_guardians sg on sg.guardian_id = ga.guardian_id
  join public.students s on s.id = sg.student_id
  where a.id = new.announcement_id
    and a.status = 'published'
    and a.audience = 'selected_parents'
    and ga.is_active = true
    and lower(btrim(s.enrolment_status)) = 'active'
    and s.admission_number !~* '\m(test|demo|sample)\M'
    and s.full_name !~* '\m(test|demo|sample)\M'
  on conflict (announcement_id, guardian_id) do nothing;

  return new;
end;
$function$;

revoke all on function public.enqueue_selected_parent_announcement_web_push() from public, anon, authenticated;
drop trigger if exists trg_enqueue_selected_parent_announcement_web_push on public.announcement_recipients;
create trigger trg_enqueue_selected_parent_announcement_web_push
after insert or update of announcement_id, guardian_id on public.announcement_recipients
for each row execute function public.enqueue_selected_parent_announcement_web_push();

-- Atomically claim work, reclaim abandoned processing rows, and apply bounded
-- retry scheduling. The dispatcher is the only intended caller.
create or replace function public.claim_parent_web_push_deliveries(p_batch_size integer default 20)
returns setof public.guardian_web_push_deliveries
language plpgsql
security definer
set search_path = ''
as $function$
begin
  -- A crashed worker gets five attempts at most; retire exhausted stale claims.
  update public.guardian_web_push_deliveries
  set status = 'failed',
      processing_started_at = null,
      claim_token = null,
      processed_at = now(),
      last_error = 'Maximum attempts reached after abandoned processing claim.'
  where status = 'processing'
    and processing_started_at < now() - interval '5 minutes'
    and attempts >= 5;

  return query
  with candidates as (
    select d.id
    from public.guardian_web_push_deliveries d
    where (
      (d.status = 'queued' and d.next_attempt_at <= now())
      or (d.status = 'processing' and d.processing_started_at < now() - interval '5 minutes')
    )
      and d.attempts < 5
    order by d.next_attempt_at, d.created_at, d.id
    for update skip locked
    limit greatest(1, least(coalesce(p_batch_size, 20), 50))
  )
  update public.guardian_web_push_deliveries d
  set status = 'processing',
      attempts = d.attempts + 1,
      processing_started_at = now(),
      claim_token = gen_random_uuid(),
      last_error = case
        when d.status = 'processing' then 'Recovered abandoned processing claim.'
        else null
      end
  from candidates c
  where d.id = c.id
  returning d.*;
end;
$function$;

revoke all on function public.claim_parent_web_push_deliveries(integer) from public, anon, authenticated;
grant execute on function public.claim_parent_web_push_deliveries(integer) to service_role;
