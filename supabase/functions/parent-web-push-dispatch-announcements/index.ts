import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import webpush from "npm:web-push@3.6.7";
import { parentPushRetryState } from "../_shared/parent-push-retry.ts";
import { classifyParentPushError, isApprovedParentPushEndpoint, parentPushDeliveryOutcome } from "../_shared/parent-push-delivery.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "https://owmenhomeslimited-png.github.io",
  "Access-Control-Allow-Headers": "content-type, x-abla-push-token",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: corsHeaders });

function constantTimeEqual(a: string, b: string): boolean {
  const aa = new TextEncoder().encode(a);
  const bb = new TextEncoder().encode(b);
  let diff = aa.length ^ bb.length;
  for (let i = 0; i < Math.max(aa.length, bb.length); i++) {
    diff |= (aa[i] || 0) ^ (bb[i] || 0);
  }
  return diff === 0;
}

type AdminClient = ReturnType<typeof createClient<any>>;

async function updateClaimedDelivery(
  admin: AdminClient,
  item: Record<string, unknown>,
  patch: Record<string, unknown>,
): Promise<boolean> {
  const { data, error } = await admin
    .from("guardian_web_push_deliveries")
    .update({ ...patch, claim_token: null })
    .eq("id", String(item.id))
    .eq("claim_token", String(item.claim_token || ""))
    .select("id")
    .maybeSingle();
  // A missing row means another worker reclaimed this lease. A stale worker
  // must never overwrite the newer worker's delivery state.
  return !error && !!data;
}

async function revokeDeviceSubscription(
  admin: AdminClient,
  subscriptionId: string,
): Promise<boolean> {
  const { error } = await admin
    .from("guardian_web_push_subscriptions")
    .update({ revoked_at: new Date().toISOString(), updated_at: new Date().toISOString() })
    .eq("id", subscriptionId)
    .is("revoked_at", null);
  return !error;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json(405, { error: "Method not allowed." });

  const internalToken = Deno.env.get("PARENT_PUSH_INTERNAL_TOKEN") || "";
  const suppliedToken = req.headers.get("x-abla-push-token") || "";
  if (internalToken.length < 32 || !constantTimeEqual(internalToken, suppliedToken)) {
    return json(401, { error: "Not authorised." });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const vapidPublic = Deno.env.get("VAPID_PUBLIC_KEY");
  const vapidPrivate = Deno.env.get("VAPID_PRIVATE_KEY");
  const vapidSubject = Deno.env.get("VAPID_SUBJECT") || "mailto:admin@abla360.school";
  if (!supabaseUrl || !serviceKey || !vapidPublic || !vapidPrivate) {
    return json(503, { error: "Push delivery is not configured." });
  }

  let input: Record<string, unknown> = {};
  try { input = await req.json(); } catch { return json(400, { error: "Invalid request." }); }
  // Claim one guardian at a time. A batch claim starts every lease before
  // sequential processing; later rows could otherwise expire while waiting
  // behind slow provider requests and be reclaimed by another worker.
  // Concurrent invocations still scale safely through SKIP LOCKED.
  const batchSize = 1;

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: queued, error: queueError } = await admin
    .rpc("claim_parent_web_push_deliveries", { p_batch_size: batchSize });
  if (queueError) return json(500, { error: "Could not claim the parent notification queue." });

  webpush.setVapidDetails(vapidSubject, vapidPublic, vapidPrivate);
  const result = { claimed: 0, sent: 0, no_device: 0, cancelled: 0, failed: 0, expired_devices: 0 };

  for (const item of queued || []) {
    // Rows are claimed atomically in one database transaction using SKIP LOCKED.
    result.claimed++;

    const { data: announcement, error: announcementError } = await admin
      .from("school_announcements")
      .select("id, status, audience")
      .eq("id", item.announcement_id)
      .maybeSingle();
    if (announcementError) {
      await updateClaimedDelivery(admin, item, { ...parentPushRetryState(Number(item.attempts || 0)), last_error: "Could not verify announcement publication status." });
      result.failed++;
      continue;
    }
    if (!announcement || announcement.status !== "published") {
      await updateClaimedDelivery(admin, item, { status: "cancelled", processed_at: new Date().toISOString(), processing_started_at: null, last_error: "Announcement is no longer published." });
      result.cancelled++;
      continue;
    }

    // Revalidate the current audience at send time. A recipient removed from a
    // selected-parent announcement after publication must not receive a stale
    // queued notification.
    if (announcement.audience === "selected_parents") {
      const { data: recipient, error: recipientError } = await admin
        .from("announcement_recipients")
        .select("guardian_id")
        .eq("announcement_id", item.announcement_id)
        .eq("guardian_id", item.guardian_id)
        .maybeSingle();
      if (recipientError) {
        await updateClaimedDelivery(admin, item, { ...parentPushRetryState(Number(item.attempts || 0)), last_error: "Could not verify the current announcement recipient list." });
        result.failed++;
        continue;
      }
      if (!recipient) {
        await updateClaimedDelivery(admin, item, { status: "cancelled", processed_at: new Date().toISOString(), processing_started_at: null, last_error: "Parent is no longer an announcement recipient." });
        result.cancelled++;
        continue;
      }
    } else if (announcement.audience !== "all_parents") {
      await updateClaimedDelivery(admin, item, { status: "cancelled", processed_at: new Date().toISOString(), processing_started_at: null, last_error: "Announcement audience is not eligible for parent push." });
      result.cancelled++;
      continue;
    }

    const { data: account, error: accountError } = await admin
      .from("guardian_accounts")
      .select("guardian_id,user_id")
      .eq("guardian_id", item.guardian_id)
      .eq("is_active", true)
      .maybeSingle();
    if (accountError) {
      await updateClaimedDelivery(admin, item, { ...parentPushRetryState(Number(item.attempts || 0)), last_error: "Could not verify the parent account." });
      result.failed++;
      continue;
    }
    if (!account) {
      await updateClaimedDelivery(admin, item, { status: "cancelled", processed_at: new Date().toISOString(), processing_started_at: null, last_error: "Parent account is inactive." });
      result.cancelled++;
      continue;
    }

    const { data: links, error: linksError } = await admin
      .from("student_guardians")
      .select("student_id, students!inner(admission_number, full_name, enrolment_status)")
      .eq("guardian_id", item.guardian_id);
    if (linksError) {
      await updateClaimedDelivery(admin, item, { ...parentPushRetryState(Number(item.attempts || 0)), last_error: "Could not verify current pupil enrolment." });
      result.failed++;
      continue;
    }

    const hasActiveChild = (links || []).some((link: Record<string, unknown>) => {
      const pupil = link.students as Record<string, unknown> | null;
      const label = String(pupil?.admission_number || "") + " " + String(pupil?.full_name || "");
      return !!pupil &&
        String(pupil.enrolment_status || "").trim().toLowerCase() === "active" &&
        !/\b(test|demo|sample)\b/i.test(label);
    });
    if (!hasActiveChild) {
      const { error: revokeError } = await admin.from("guardian_web_push_subscriptions")
        .update({ revoked_at: new Date().toISOString(), updated_at: new Date().toISOString() })
        .eq("guardian_id", item.guardian_id)
        .is("revoked_at", null);
      if (revokeError) {
        await updateClaimedDelivery(admin, item, {
          ...parentPushRetryState(Number(item.attempts || 0)),
          last_error: "No active linked pupils; device revocation could not be confirmed.",
        });
        result.failed++;
        continue;
      }
      await updateClaimedDelivery(admin, item, { status: "cancelled", processed_at: new Date().toISOString(), processing_started_at: null, last_error: "No active linked pupils." });
      result.cancelled++;
      continue;
    }

    const { data: subscriptions, error: subscriptionsError } = await admin
      .from("guardian_web_push_subscriptions")
      .select("id, user_id, endpoint, p256dh, auth")
      .eq("guardian_id", item.guardian_id)
      .eq("user_id", account.user_id)
      .is("revoked_at", null);
    if (subscriptionsError) {
      await updateClaimedDelivery(admin, item, { ...parentPushRetryState(Number(item.attempts || 0)), last_error: "Could not load parent devices." });
      result.failed++;
      continue;
    }
    if (!subscriptions?.length) {
      await updateClaimedDelivery(admin, item, { status: "no_device", processing_started_at: null, processed_at: new Date().toISOString(), last_error: null });
      result.no_device++;
      continue;
    }

    // Never include pupil names, attendance, financial details or announcement text
    // in the lock-screen payload. The service worker also renders fixed generic copy.
    const payload = JSON.stringify({
      title: "Ampontuah Best Link Academy",
      body: "You have a new school announcement. Sign in to ABLA 360 Parent Portal to view it.",
      tag: "abla-announcement-" + item.announcement_id,
      category: "announcement",
    });

    let sent = 0;
    let expired = 0;
    let failed = 0;
    for (const device of subscriptions) {
      if (!isApprovedParentPushEndpoint(String(device.endpoint || ""))) {
        if (await revokeDeviceSubscription(admin, String(device.id))) expired++;
        else failed++;
        continue;
      }
      try {
        await webpush.sendNotification({
          endpoint: device.endpoint,
          keys: { p256dh: device.p256dh, auth: device.auth },
        }, payload, { TTL: 60 * 60 * 12, urgency: "normal" });
        sent++;
      } catch (error) {
        const statusCode = Number((error as { statusCode?: number })?.statusCode || 0);
        if (classifyParentPushError(statusCode) === "expired") {
          if (await revokeDeviceSubscription(admin, String(device.id))) expired++;
          else failed++;
        } else {
          failed++;
        }
      }
    }

    result.expired_devices += expired;
    const deliveryOutcome = parentPushDeliveryOutcome(sent, expired, failed);
    if (deliveryOutcome === "retry") {
      // At-least-once retry: successful devices may receive the same tagged
      // notification again. The service worker uses a stable tag and renotify=false.
      await updateClaimedDelivery(admin, item, {
        ...parentPushRetryState(Number(item.attempts || 0)),
        last_error: sent > 0
          ? sent + " device(s) accepted; " + failed + " device(s) failed. Retrying the guardian delivery."
          : "All active device deliveries failed.",
      });
      result.failed++;
    } else if (deliveryOutcome === "sent") {
      await updateClaimedDelivery(admin, item, { status: "sent", processing_started_at: null, processed_at: new Date().toISOString(), last_error: null });
      result.sent++;
    } else {
      await updateClaimedDelivery(admin, item, { status: "no_device", processing_started_at: null, processed_at: new Date().toISOString(), last_error: null });
      result.no_device++;
    }
  }

  return json(200, { ok: true, ...result });
});
