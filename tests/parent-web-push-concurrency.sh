#!/usr/bin/env bash
set -euo pipefail

guardian_id='51000000-0000-4000-8000-000000000001'
announcement_id='52000000-0000-4000-8000-000000000001'
delivery_id='53000000-0000-4000-8000-000000000001'

psql -v ON_ERROR_STOP=1 <<SQL
INSERT INTO public.guardians(id) VALUES ('$guardian_id');
INSERT INTO public.school_announcements(id,status,audience)
VALUES ('$announcement_id','published','selected_parents');
INSERT INTO public.guardian_web_push_deliveries(announcement_id,guardian_id,id)
VALUES ('$announcement_id','$guardian_id','$delivery_id');
SQL

# Hold the target row lock in one database session. The claim RPC in the
# second session must use SKIP LOCKED and return promptly with zero rows.
psql -v ON_ERROR_STOP=1 > /tmp/parent-push-lock.log 2>&1 <<SQL &
BEGIN;
SELECT id FROM public.guardian_web_push_deliveries
WHERE id='$delivery_id' FOR UPDATE;
SELECT pg_sleep(4);
COMMIT;
SQL
lock_pid=$!
sleep 1

skipped=$(psql -At -v ON_ERROR_STOP=1 -c \
  "SELECT count(*) FROM public.claim_parent_web_push_deliveries(10) WHERE id='$delivery_id';")
if [[ "$skipped" != "0" ]]; then
  echo "Expected concurrent claim to skip the row locked by another worker; got $skipped"
  wait "$lock_pid" || true
  exit 1
fi

wait "$lock_pid"
claimed=$(psql -At -v ON_ERROR_STOP=1 -c \
  "SELECT count(*) FROM public.claim_parent_web_push_deliveries(10) WHERE id='$delivery_id' AND claim_token IS NOT NULL;")
if [[ "$claimed" != "1" ]]; then
  echo "Expected released row to be claimed exactly once with a fencing token; got $claimed"
  exit 1
fi

echo "PASS: concurrent worker skips a locked row and claims it once after release."

# Regression: the dispatcher now asks the claim RPC for exactly one row per
# invocation. Two available guardian deliveries must therefore be acquired
# by separate calls, never as one pre-leased sequential batch.
guardian_two='51000000-0000-4000-8000-000000000002'
announcement_two='52000000-0000-4000-8000-000000000002'
announcement_three='52000000-0000-4000-8000-000000000003'
delivery_two='53000000-0000-4000-8000-000000000002'
delivery_three='53000000-0000-4000-8000-000000000003'

psql -v ON_ERROR_STOP=1 <<SQL
INSERT INTO public.guardians(id) VALUES ('$guardian_two');
INSERT INTO public.school_announcements(id,status,audience) VALUES
 ('$announcement_two','published','selected_parents'),
 ('$announcement_three','published','selected_parents');
INSERT INTO public.guardian_web_push_deliveries(announcement_id,guardian_id,id) VALUES
 ('$announcement_two','$guardian_two','$delivery_two'),
 ('$announcement_three','$guardian_two','$delivery_three');
SQL

first_claim=$(psql -At -v ON_ERROR_STOP=1 -c \
  "SELECT id FROM public.claim_parent_web_push_deliveries(1);")
second_claim=$(psql -At -v ON_ERROR_STOP=1 -c \
  "SELECT id FROM public.claim_parent_web_push_deliveries(1);")
third_claim=$(psql -At -v ON_ERROR_STOP=1 -c \
  "SELECT id FROM public.claim_parent_web_push_deliveries(1);")

if [[ -z "$first_claim" || -z "$second_claim" || "$first_claim" == "$second_claim" || -n "$third_claim" ]]; then
  echo "Expected two distinct one-row claims followed by an empty claim; got [$first_claim], [$second_claim], [$third_claim]"
  exit 1
fi

echo "PASS: one-row claims acquire two available deliveries separately, with no third row pre-claimed."


# Regression: two different parent accounts concurrently attempt to claim the
# same browser endpoint. The first insert holds its transaction open while the
# second request reaches the unique endpoint constraint. The loser must observe
# the committed owner and reject; it must never transfer or refresh that row.
owner_a='54000000-0000-4000-8000-000000000001'
guardian_a='55000000-0000-4000-8000-000000000001'
owner_b='54000000-0000-4000-8000-000000000002'
guardian_b='55000000-0000-4000-8000-000000000002'
shared_endpoint='https://fcm.googleapis.com/fcm/send/concurrent-ownership-race'

psql -v ON_ERROR_STOP=1 <<SQL
INSERT INTO auth.users(id) VALUES ('$owner_a'),('$owner_b');
INSERT INTO public.guardians(id) VALUES ('$guardian_a'),('$guardian_b');
SQL

ownership_attempt() {
  local user_id="$1"
  local guardian_id="$2"
  local logfile="$3"
  psql -v ON_ERROR_STOP=1 >"$logfile" 2>&1 <<SQL
BEGIN;
DO \$ownership\$
DECLARE
  inserted_count integer;
  current_user_id uuid;
  current_guardian_id uuid;
  changed_count integer;
BEGIN
  INSERT INTO public.guardian_web_push_subscriptions
    (guardian_id,user_id,endpoint,p256dh,auth)
  VALUES
    ('$guardian_id','$user_id','$shared_endpoint',
     'synthetic-p256dh-key-material-123456','synthetic-auth-key-123456')
  ON CONFLICT (endpoint) DO NOTHING;
  GET DIAGNOSTICS inserted_count = ROW_COUNT;

  IF inserted_count = 1 THEN
    RAISE NOTICE 'OWNERSHIP_RESULT=ACCEPTED';
    -- Keep the unique-key insert uncommitted so the competing request overlaps.
    PERFORM pg_sleep(3);
  ELSE
    SELECT user_id,guardian_id
      INTO current_user_id,current_guardian_id
      FROM public.guardian_web_push_subscriptions
      WHERE endpoint='$shared_endpoint';

    IF current_user_id = '$user_id'::uuid
       AND current_guardian_id = '$guardian_id'::uuid THEN
      UPDATE public.guardian_web_push_subscriptions
      SET p256dh='synthetic-refreshed-p256dh-123456',
          auth='synthetic-refreshed-auth-123456',
          updated_at=now()
      WHERE endpoint='$shared_endpoint'
        AND user_id='$user_id'::uuid
        AND guardian_id='$guardian_id'::uuid;
      GET DIAGNOSTICS changed_count = ROW_COUNT;
      IF changed_count <> 1 THEN
        RAISE EXCEPTION 'Owner-scoped refresh did not update exactly one row';
      END IF;
      RAISE NOTICE 'OWNERSHIP_RESULT=OWNER_REFRESHED';
    ELSE
      RAISE NOTICE 'OWNERSHIP_RESULT=REJECTED_CONFLICT';
    END IF;
  END IF;
END
\$ownership\$;
COMMIT;
SQL
}

ownership_attempt "$owner_a" "$guardian_a" /tmp/parent-push-owner-a.log &
owner_a_pid=$!
sleep 0.3
ownership_attempt "$owner_b" "$guardian_b" /tmp/parent-push-owner-b.log &
owner_b_pid=$!
wait "$owner_a_pid"
wait "$owner_b_pid"

if ! grep -q 'OWNERSHIP_RESULT=ACCEPTED' /tmp/parent-push-owner-a.log ||
   ! grep -q 'OWNERSHIP_RESULT=REJECTED_CONFLICT' /tmp/parent-push-owner-b.log; then
  echo "Expected first parent to claim endpoint and concurrent second parent to be rejected."
  cat /tmp/parent-push-owner-a.log /tmp/parent-push-owner-b.log
  exit 1
fi

psql -v ON_ERROR_STOP=1 <<SQL
DO \$verify\$
DECLARE
  row_count integer;
  actual_user uuid;
  actual_guardian uuid;
BEGIN
  SELECT count(*),min(user_id::text)::uuid,min(guardian_id::text)::uuid
    INTO row_count,actual_user,actual_guardian
    FROM public.guardian_web_push_subscriptions
    WHERE endpoint='$shared_endpoint';
  IF row_count <> 1 OR actual_user <> '$owner_a'::uuid OR actual_guardian <> '$guardian_a'::uuid THEN
    RAISE EXCEPTION 'Endpoint ownership changed during concurrent subscribe requests';
  END IF;
END
\$verify\$;
SQL

echo "PASS: competing parent subscribe requests cannot transfer endpoint ownership."


# Regression: one parent may refresh two independently registered devices.
# Refreshing a known endpoint is owner-scoped, and opting out on one device
# must not revoke the parent's other active device.
device_b_endpoint='https://fcm.googleapis.com/fcm/send/second-device'
psql -v ON_ERROR_STOP=1 <<SQL
INSERT INTO public.guardian_web_push_subscriptions
  (guardian_id,user_id,endpoint,p256dh,auth)
VALUES
  ('$guardian_a','$owner_a','$device_b_endpoint',
   'synthetic-device-b-p256dh-123456','synthetic-device-b-auth-123456');
DO \$multi_device\$
DECLARE
  inserted_count integer;
  changed_count integer;
  active_count integer;
  revoked_count integer;
BEGIN
  -- Same-owner refresh of device A: ON CONFLICT does not overwrite the row;
  -- the subsequent update is constrained by endpoint + user + guardian.
  INSERT INTO public.guardian_web_push_subscriptions
    (guardian_id,user_id,endpoint,p256dh,auth)
  VALUES
    ('$guardian_a','$owner_a','$shared_endpoint',
     'synthetic-refresh-p256dh-123456','synthetic-refresh-auth-123456')
  ON CONFLICT (endpoint) DO NOTHING;
  GET DIAGNOSTICS inserted_count = ROW_COUNT;
  IF inserted_count <> 0 THEN
    RAISE EXCEPTION 'Expected existing device A endpoint during refresh';
  END IF;

  UPDATE public.guardian_web_push_subscriptions
  SET p256dh='synthetic-refreshed-device-a-p256dh',
      auth='synthetic-refreshed-device-a-auth',
      revoked_at=null,
      updated_at=now()
  WHERE endpoint='$shared_endpoint'
    AND user_id='$owner_a'::uuid
    AND guardian_id='$guardian_a'::uuid;
  GET DIAGNOSTICS changed_count = ROW_COUNT;
  IF changed_count <> 1 THEN
    RAISE EXCEPTION 'Same-owner device refresh did not update exactly one endpoint';
  END IF;

  -- Opt out device A only. Device B must remain active.
  UPDATE public.guardian_web_push_subscriptions
  SET revoked_at=now(),updated_at=now()
  WHERE endpoint='$shared_endpoint'
    AND user_id='$owner_a'::uuid
    AND revoked_at is null;
  GET DIAGNOSTICS changed_count = ROW_COUNT;
  IF changed_count <> 1 THEN
    RAISE EXCEPTION 'Device A opt-out did not revoke exactly one endpoint';
  END IF;

  SELECT count(*) INTO active_count
  FROM public.guardian_web_push_subscriptions
  WHERE user_id='$owner_a'::uuid AND revoked_at is null;
  SELECT count(*) INTO revoked_count
  FROM public.guardian_web_push_subscriptions
  WHERE user_id='$owner_a'::uuid AND revoked_at is not null;
  IF active_count <> 1 OR revoked_count <> 1 THEN
    RAISE EXCEPTION 'Per-device opt-out affected the wrong number of devices';
  END IF;

  -- Re-enabling device A via same-owner refresh restores only A.
  UPDATE public.guardian_web_push_subscriptions
  SET revoked_at=null,updated_at=now()
  WHERE endpoint='$shared_endpoint'
    AND user_id='$owner_a'::uuid
    AND guardian_id='$guardian_a'::uuid;
  GET DIAGNOSTICS changed_count = ROW_COUNT;
  IF changed_count <> 1 THEN
    RAISE EXCEPTION 'Same-owner re-subscription did not restore device A';
  END IF;

  -- Opt out device B; device A remains active.
  UPDATE public.guardian_web_push_subscriptions
  SET revoked_at=now(),updated_at=now()
  WHERE endpoint='$device_b_endpoint'
    AND user_id='$owner_a'::uuid
    AND revoked_at is null;
  GET DIAGNOSTICS changed_count = ROW_COUNT;
  IF changed_count <> 1 THEN
    RAISE EXCEPTION 'Device B opt-out did not revoke exactly one endpoint';
  END IF;

  SELECT count(*) INTO active_count
  FROM public.guardian_web_push_subscriptions
  WHERE user_id='$owner_a'::uuid AND revoked_at is null;
  IF active_count <> 1 OR NOT EXISTS (
    SELECT 1 FROM public.guardian_web_push_subscriptions
    WHERE endpoint='$shared_endpoint' AND user_id='$owner_a'::uuid AND revoked_at is null
  ) THEN
    RAISE EXCEPTION 'Opting out device B incorrectly disabled device A';
  END IF;
END
\$multi_device\$;
SQL

echo "PASS: owner refresh and opt-out remain scoped to each registered device."
