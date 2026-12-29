-- Concurrency-safe assessment portal rate limiting.
-- The Edge Function uses the service role; no client role can invoke this RPC.
create or replace function public.consume_assessment_rate_limit(
  p_fingerprint_hash text,
  p_maximum integer,
  p_now timestamptz
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer;
begin
  if p_fingerprint_hash !~ '^[0-9a-f]{64}$'
     or p_maximum < 1 or p_maximum > 1000
     or p_now is null then
    raise exception 'Invalid assessment rate-limit input';
  end if;

  insert into public.assessment_portal_rate_limits(
    fingerprint_hash, window_started_at, request_count, updated_at
  ) values (
    p_fingerprint_hash, p_now, 1, p_now
  )
  on conflict (fingerprint_hash) do update
    set window_started_at = case
          when public.assessment_portal_rate_limits.window_started_at
               <= excluded.window_started_at - interval '15 minutes'
          then excluded.window_started_at
          else public.assessment_portal_rate_limits.window_started_at
        end,
        request_count = case
          when public.assessment_portal_rate_limits.window_started_at
               <= excluded.window_started_at - interval '15 minutes'
          then 1
          else public.assessment_portal_rate_limits.request_count + 1
        end,
        updated_at = excluded.updated_at
  returning request_count into v_count;

  return v_count <= p_maximum;
end;
$$;

revoke all on function public.consume_assessment_rate_limit(text,integer,timestamptz)
  from public, anon, authenticated;
grant execute on function public.consume_assessment_rate_limit(text,integer,timestamptz)
  to service_role;
