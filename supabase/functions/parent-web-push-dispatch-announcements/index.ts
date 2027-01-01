import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import webpush from "npm:web-push@3.6.7";
import { parentPushRetryState } from "../_shared/parent-push-retry.ts";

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
  const requested = Number(input.batch_size || 20);
  const batchSize = Number.isFinite(requested) ? Math.max(1, Math.min(50, Math.floor(requested))) : 20;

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
      await admin.from("guardian_web_push_deliveries")
        .update({ ...parentPushRetryState(Number(item.attempts || 0)), last_error: "Could not verify announcement publication status." })
        .eq("id", item.id);
      result.failed++;
      continue;
    }
    if (!announcement || announcement.status !== "published") {
      await admin.from("guardian_web_push_deliveries")
        .update({ status: "cancelled", processed_at: new Date().toISOString(), processing_started_at: null, last_error: "Announcement is no longer published." })
        .eq("id", item.id);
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
        await admin.from("guardian_web_push_deliveries")
          .update({ ...parentPushRetryState(Number(item.attempts || 0)), last_error: "Could not verify the current announcement recipient list." })
          .eq("id", item.id);
        result.failed++;
        continue;
      }
      if (!recipient) {
        await admin.from("guardian_web_push_deliveries")
          .update({ status: "cancelled", processed_at: new Date().toISOString(), processing_started_at: null, last_error: "Parent is no longer an announcement recipient." })
          .eq("id", item.id);
        result.cancelled++;
        continue;
      }
    } else if (announcement.audience !== "all_parents") {
      await admin.from("guardian_web_push_deliveries")
        .update({ status: "cancelled", processed_at: new Date().toISOString(), processing_started_at: null, last_error: "Announcement audience is not eligible for parent push." })
        .eq("id", item.id);
      result.cancelled++;
      continue;
    }

    const { data: account, error: accountError } = await admin
      .from("guardian_accounts")
      .select("guardian_id")
      .eq("guardian_id", item.guardian_id)
      .eq("is_active", true)
      .limit(1)
      .maybeSingle();
    if (accountError) {
      await admin.from("guardian_web_push_deliveries")
        .update({ ...parentPushRetryState(Number(item.attempts || 0)), last_error: "Could not verify the parent account." })
        .eq("id", item.id);
      result.failed++;
      continue;
    }
    if (!account) {
      await admin.from("guardian_web_push_deliveries")
        .update({ status: "cancelled", processed_at: new Date().toISOString(), processing_started_at: null, last_error: "Parent account is inactive." })
        .eq("id", item.id);
      result.cancelled++;
      continue;
    }

    const { data: links, error: linksError } = await admin
      .from("student_guardians")
      .select("student_id, students!inner(admission_number, full_name, enrolment_status)")
      .eq("guardian_id", item.guardian_id);
    if (linksError) {
      await admin.from("guardian_web_push_deliveries")
        .update({
          ...parentPushRetryState(Number(item.attempts || 0)),
          last_error: "Could not verify current pupil enrolment.",
        })
        .eq("id", item.id);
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
      await admin.from("guardian_web_push_subscriptions")
        .update({ revoked_at: new Date().toISOString(), updated_at: new Date().toISOString() })
        .eq("guardian_id", item.guardian_id)
        .is("revoked_at", null);
      await admin.from("guardian_web_push_deliveries")
        .update({ status: "cancelled", processed_at: new Date().toISOString(), processing_started_at: null, last_error: "No active linked pupils." })
        .eq("id", item.id);
      result.cancelled++;
      continue;
    }

    const { data: subscriptions, error: subscriptionsError } = await admin
      .from("guardian_web_push_subscriptions")
      .select("id, endpoint, p256dh, auth")
      .eq("guardian_id", item.guardian_id)
      .is("revoked_at", null);
    if (subscriptionsError) {
      await admin.from("guardian_web_push_deliveries")
        .update({
          status: Number(item.attempts || 0) < 5 ? "queued" : "failed",
          processing_started_at: null,
          next_attempt_at: new Date(Date.now() + Math.min(60, 2 ** Number(item.attempts || 1)) * 60_000).toISOString(),
          last_error: "Could not load parent devices.",
        })
        .eq("id", item.id);
      result.failed++;
      continue;
    }
    if (!subscriptions?.length) {
      await admin.from("guardian_web_push_deliveries")
        .update({ status: "no_device", processing_started_at: null, processed_at: new Date().toISOString(), last_error: null })
        .eq("id", item.id);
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
      try {
        await webpush.sendNotification({
          endpoint: device.endpoint,
          keys: { p256dh: device.p256dh, auth: device.auth },
        }, payload, { TTL: 60 * 60 * 12, urgency: "normal" });
        sent++;
      } catch (error) {
        const statusCode = Number((error as { statusCode?: number })?.statusCode || 0);
        if (statusCode === 404 || statusCode === 410) {
          await admin.from("guardian_web_push_subscriptions")
            .update({ revoked_at: new Date().toISOString(), updated_at: new Date().toISOString() })
            .eq("id", device.id);
          expired++;
        } else {
          failed++;
        }
      }
    }

    result.expired_devices += expired;
    if (sent > 0) {
      if (failed > 0) {
        // At-least-once retry: successful devices may receive the same tagged
        // notification again. The service worker uses a stable tag and renotify=false.
        await admin.from("guardian_web_push_deliveries")
          .update({
            ...parentPushRetryState(Number(item.attempts || 0)),
            last_error: sent + " device(s) accepted; " + failed + " device(s) failed. Retrying the guardian delivery.",
          })
          .eq("id", item.id);
        result.failed++;
      } else {
        await admin.from("guardian_web_push_deliveries")
          .update({ status: "sent", processing_started_at: null, processed_at: new Date().toISOString(), last_error: null })
          .eq("id", item.id);
        result.sent++;
      }
    } else if (failed > 0) {
      await admin.from("guardian_web_push_deliveries")
        .update({
          ...parentPushRetryState(Number(item.attempts || 0)),
          last_error: "All active device deliveries failed.",
        })
        .eq("id", item.id);
      result.failed++;
    } else {
      await admin.from("guardian_web_push_deliveries")
        .update({ status: "no_device", processing_started_at: null, processed_at: new Date().toISOString(), last_error: null })
        .eq("id", item.id);
      result.no_device++;
    }
  }

  return json(200, { ok: true, ...result });
});
