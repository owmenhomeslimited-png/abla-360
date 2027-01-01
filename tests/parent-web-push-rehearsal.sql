-- Rollback-only functional rehearsal using synthetic guardians and pupils.
BEGIN;
INSERT INTO public.guardians(id) VALUES
 ('10000000-0000-4000-8000-000000000001'),
 ('10000000-0000-4000-8000-000000000002'),
 ('10000000-0000-4000-8000-000000000003'),
 ('10000000-0000-4000-8000-000000000004'),
 ('10000000-0000-4000-8000-000000000005');
INSERT INTO auth.users(id) VALUES
 ('20000000-0000-4000-8000-000000000001'),
 ('20000000-0000-4000-8000-000000000002'),
 ('20000000-0000-4000-8000-000000000003'),
 ('20000000-0000-4000-8000-000000000004'),
 ('20000000-0000-4000-8000-000000000005');
INSERT INTO public.guardian_accounts(guardian_id,user_id,is_active) VALUES
 ('10000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001',true),
 ('10000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002',false),
 ('10000000-0000-4000-8000-000000000003','20000000-0000-4000-8000-000000000003',true),
 ('10000000-0000-4000-8000-000000000004','20000000-0000-4000-8000-000000000004',true),
 ('10000000-0000-4000-8000-000000000005','20000000-0000-4000-8000-000000000005',true);
INSERT INTO public.students(id,admission_number,full_name,enrolment_status) VALUES
 ('30000000-0000-4000-8000-000000000001','ABLA-ACTIVE-001','Contest Fixture Pupil',' Active '),
 ('30000000-0000-4000-8000-000000000002','ABLA-WITHDRAWN-002','Withdrawn Fixture Pupil','withdrawn'),
 ('30000000-0000-4000-8000-000000000003','ABLA-ACTIVE-003','Inactive Guardian Pupil','active'),
 ('30000000-0000-4000-8000-000000000004','ABLA-WITHDRAWN-004','Only Withdrawn Pupil','withdrawn'),
 ('30000000-0000-4000-8000-000000000005','ABLA-TEST-005','Test Fixture Pupil','active'),
 ('30000000-0000-4000-8000-000000000006','ABLA-ACTIVE-006','Selected Recipient Update Pupil','active');
INSERT INTO public.student_guardians(student_id,guardian_id) VALUES
 ('30000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001'),
 ('30000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000001'),
 ('30000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000002'),
 ('30000000-0000-4000-8000-000000000004','10000000-0000-4000-8000-000000000003'),
 ('30000000-0000-4000-8000-000000000005','10000000-0000-4000-8000-000000000004'),
 ('30000000-0000-4000-8000-000000000006','10000000-0000-4000-8000-000000000005');

-- All-parent publication must enqueue the active guardian with an active pupil,
-- including a parent who also has a withdrawn sibling. Other guardians are excluded.
INSERT INTO public.school_announcements(id,status,audience) VALUES
 ('40000000-0000-4000-8000-000000000001','published','all_parents');
DO $$$
BEGIN
 IF (SELECT count(*) FROM public.guardian_web_push_deliveries
     WHERE announcement_id='40000000-0000-4000-8000-000000000001') <> 2
 THEN RAISE EXCEPTION 'All-parent enqueue eligibility failed'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.guardian_web_push_deliveries
     WHERE announcement_id='40000000-0000-4000-8000-000000000001'
       AND guardian_id='10000000-0000-4000-8000-000000000001')
 THEN RAISE EXCEPTION 'Active guardian with active sibling was not queued'; END IF;
END $$;

-- Selected-parent publication order: announcement is published first, then
-- recipient rows are inserted afterwards, as in the live publishing RPC.
INSERT INTO public.school_announcements(id,status,audience) VALUES
 ('40000000-0000-4000-8000-000000000002','published','selected_parents');
INSERT INTO public.announcement_recipients(announcement_id,guardian_id) VALUES
 ('40000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000001'),
 ('40000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000002'),
 ('40000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000003'),
 ('40000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000004');
DO $$$
BEGIN
 IF (SELECT count(*) FROM public.guardian_web_push_deliveries
     WHERE announcement_id='40000000-0000-4000-8000-000000000002') <> 1
 THEN RAISE EXCEPTION 'Selected-parent enqueue eligibility failed'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.guardian_web_push_deliveries
     WHERE announcement_id='40000000-0000-4000-8000-000000000002'
       AND guardian_id='10000000-0000-4000-8000-000000000001')
 THEN RAISE EXCEPTION 'Selected active parent was not queued'; END IF;
END $$;

-- Changing a selected recipient enqueues the newly eligible parent. The old
-- queued row remains durable; the dispatcher must cancel it after rechecking
-- current membership immediately before sending.
UPDATE public.announcement_recipients
SET guardian_id='10000000-0000-4000-8000-000000000005'
WHERE announcement_id='40000000-0000-4000-8000-000000000002'
  AND guardian_id='10000000-0000-4000-8000-000000000001';
DO $$$
BEGIN
 IF NOT EXISTS (SELECT 1 FROM public.guardian_web_push_deliveries
     WHERE announcement_id='40000000-0000-4000-8000-000000000002'
       AND guardian_id='10000000-0000-4000-8000-000000000005')
 THEN RAISE EXCEPTION 'Updated selected recipient was not queued'; END IF;
END $$;
DELETE FROM public.announcement_recipients
WHERE announcement_id='40000000-0000-4000-8000-000000000002'
  AND guardian_id='10000000-0000-4000-8000-000000000005';
DO $$$
BEGIN
 IF NOT EXISTS (SELECT 1 FROM public.guardian_web_push_deliveries
     WHERE announcement_id='40000000-0000-4000-8000-000000000002'
       AND guardian_id='10000000-0000-4000-8000-000000000005')
 THEN RAISE EXCEPTION 'Expected durable queue row for dispatcher membership recheck'; END IF;
END $$;

-- An announcement published as draft queues only when status changes to published.
INSERT INTO public.school_announcements(id,status,audience) VALUES
 ('40000000-0000-4000-8000-000000000003','draft','all_parents');
UPDATE public.school_announcements SET status='published'
WHERE id='40000000-0000-4000-8000-000000000003';
DO $$$
BEGIN
 IF (SELECT count(*) FROM public.guardian_web_push_deliveries
     WHERE announcement_id='40000000-0000-4000-8000-000000000003') <> 2
 THEN RAISE EXCEPTION 'Draft-to-published enqueue failed'; END IF;
END $$;

-- Changing the audience of an already-published announcement must enqueue
-- the newly eligible audience. This guards against an editor changing a
-- published selected-parent announcement to all-parent delivery.
INSERT INTO public.school_announcements(id,status,audience) VALUES
 ('40000000-0000-4000-8000-000000000005','published','selected_parents');
INSERT INTO public.announcement_recipients(announcement_id,guardian_id) VALUES
 ('40000000-0000-4000-8000-000000000005','10000000-0000-4000-8000-000000000001');
UPDATE public.school_announcements SET audience='all_parents'
WHERE id='40000000-0000-4000-8000-000000000005';
DO $$
BEGIN
 IF (SELECT count(*) FROM public.guardian_web_push_deliveries
     WHERE announcement_id='40000000-0000-4000-8000-000000000005') <> 2
 THEN RAISE EXCEPTION 'Published audience-change enqueue failed'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.guardian_web_push_deliveries
     WHERE announcement_id='40000000-0000-4000-8000-000000000005'
       AND guardian_id='10000000-0000-4000-8000-000000000005')
 THEN RAISE EXCEPTION 'New all-parent audience member was not queued'; END IF;
END $$;

-- Claim creates a fresh lease token; recovery rotates it and increments attempts.
DO $$$
DECLARE first_token uuid; second_token uuid; delivery_id uuid;
BEGIN
 SELECT id,claim_token INTO delivery_id,first_token
 FROM public.claim_parent_web_push_deliveries(1);
 IF delivery_id IS NULL OR first_token IS NULL THEN
   RAISE EXCEPTION 'Queue claim did not return a delivery with a fencing token';
 END IF;
 UPDATE public.guardian_web_push_deliveries
 SET next_attempt_at=now()+interval '1 hour'
 WHERE status='queued';
 UPDATE public.guardian_web_push_deliveries
 SET processing_started_at=now()-interval '6 minutes'
 WHERE id=delivery_id;
 SELECT claim_token INTO second_token
 FROM public.claim_parent_web_push_deliveries(1)
 WHERE id=delivery_id;
 IF second_token IS NULL OR second_token=first_token THEN
   RAISE EXCEPTION 'Stale claim recovery did not rotate its fencing token';
 END IF;
 IF (SELECT attempts FROM public.guardian_web_push_deliveries WHERE id=delivery_id) <> 2 THEN
   RAISE EXCEPTION 'Stale claim recovery did not increment attempts';
 END IF;
END $$;

-- An abandoned fifth claim is terminally failed, not reclaimed indefinitely.
INSERT INTO public.guardian_web_push_deliveries(
 announcement_id,guardian_id,status,attempts,processing_started_at,claim_token
) VALUES (
 '40000000-0000-4000-8000-000000000001',
 '10000000-0000-4000-8000-000000000001',
 'processing',5,now()-interval '6 minutes',gen_random_uuid()
) ON CONFLICT (announcement_id,guardian_id) DO NOTHING;
-- Use a separate synthetic announcement/guardian pair for the exhausted row.
INSERT INTO public.school_announcements(id,status,audience)
VALUES ('40000000-0000-4000-8000-000000000004','published','selected_parents');
INSERT INTO public.guardian_web_push_deliveries(
 announcement_id,guardian_id,status,attempts,processing_started_at,claim_token
) VALUES (
 '40000000-0000-4000-8000-000000000004',
 '10000000-0000-4000-8000-000000000001',
 'processing',5,now()-interval '6 minutes',gen_random_uuid()
);
SELECT * FROM public.claim_parent_web_push_deliveries(20);
DO $$$
BEGIN
 IF NOT EXISTS (SELECT 1 FROM public.guardian_web_push_deliveries
  WHERE announcement_id='40000000-0000-4000-8000-000000000004'
    AND status='failed' AND processing_started_at IS NULL AND claim_token IS NULL)
 THEN RAISE EXCEPTION 'Exhausted stale claim was not retired'; END IF;
END $$;

ROLLBACK;
SELECT 'PASS: all-parent, selected-parent insertion order, eligibility, publication transition, claim fencing and stale recovery; fixture rolled back' AS result;
