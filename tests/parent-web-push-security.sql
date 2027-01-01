-- Read-only privilege and object checks after the staged migration.
DO $$
BEGIN
  IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid='public.guardian_web_push_subscriptions'::regclass) THEN
    RAISE EXCEPTION 'Subscription RLS is not enabled';
  END IF;
  IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid='public.guardian_web_push_consent_events'::regclass) THEN
    RAISE EXCEPTION 'Consent-event RLS is not enabled';
  END IF;
  IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid='public.guardian_web_push_deliveries'::regclass) THEN
    RAISE EXCEPTION 'Delivery-outbox RLS is not enabled';
  END IF;
  IF has_table_privilege('anon','public.guardian_web_push_subscriptions','SELECT')
     OR has_table_privilege('authenticated','public.guardian_web_push_subscriptions','SELECT')
     OR has_table_privilege('authenticated','public.guardian_web_push_subscriptions','INSERT')
     OR has_table_privilege('anon','public.guardian_web_push_deliveries','SELECT')
     OR has_table_privilege('authenticated','public.guardian_web_push_deliveries','SELECT') THEN
    RAISE EXCEPTION 'Browser roles unexpectedly have direct push-table access';
  END IF;
  IF NOT has_table_privilege('service_role','public.guardian_web_push_subscriptions','SELECT')
     OR NOT has_table_privilege('service_role','public.guardian_web_push_deliveries','UPDATE') THEN
    RAISE EXCEPTION 'Service role is missing required push-table access';
  END IF;
  IF has_function_privilege('anon','public.claim_parent_web_push_deliveries(integer)','EXECUTE')
     OR has_function_privilege('authenticated','public.claim_parent_web_push_deliveries(integer)','EXECUTE')
     OR NOT has_function_privilege('service_role','public.claim_parent_web_push_deliveries(integer)','EXECUTE') THEN
    RAISE EXCEPTION 'Queue claim RPC execute grants are incorrect';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes
    WHERE schemaname='public'
      AND indexname='guardian_web_push_deliveries_queue_idx'
      AND indexdef LIKE '%next_attempt_at%'
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_indexes
    WHERE schemaname='public'
      AND indexname='guardian_web_push_deliveries_processing_idx'
      AND indexdef LIKE '%processing_started_at%'
  ) THEN
    RAISE EXCEPTION 'Queue claim and stale-lease indexes are missing';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgname='trg_enqueue_parent_announcement_web_push'
      AND tgrelid='public.school_announcements'::regclass AND NOT tgisinternal
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgname='trg_enqueue_selected_parent_announcement_web_push'
      AND tgrelid='public.announcement_recipients'::regclass AND NOT tgisinternal
  ) THEN
    RAISE EXCEPTION 'Announcement outbox triggers are missing';
  END IF;
END $$;
SELECT 'PASS: RLS, grants, service-only claim RPC and both enqueue triggers' AS result;
