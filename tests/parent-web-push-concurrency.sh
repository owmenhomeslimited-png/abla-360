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
