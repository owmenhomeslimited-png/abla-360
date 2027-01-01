import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import webpush from "npm:web-push@3.6.7";
import { classifyParentPushError, isApprovedParentPushEndpoint } from "../_shared/parent-push-delivery.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "https://owmenhomeslimited-png.github.io",
  "Access-Control-Allow-Headers": "content-type, x-abla-push-token",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: corsHeaders });

function constantTimeEqual(a: string, b: string): boolean {
  const enc = new TextEncoder();
  const aa = enc.encode(a);
  const bb = enc.encode(b);
  let diff = aa.length ^ bb.length;
  const length = Math.max(aa.length, bb.length);
  for (let i = 0; i < length; i++) diff |= (aa[i] || 0) ^ (bb[i] || 0);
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

  let input: Record<string, unknown>;
  try { input = await req.json(); } catch { return json(400, { error: "Invalid request." }); }
  const guardianId = String(input.guardian_id || "");
  const category = String(input.category || "");
  // This legacy internal sender is restricted to announcements only.
  // Private messages, attendance, finance and academic notifications are not
  // part of the approved Parent Portal push scope.
  if (!/^[0-9a-f-]{36}$/i.test(guardianId) || category !== "announcement") {
    return json(400, { error: "Only school announcement notifications are supported." });
  }

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  // Re-check current enrolment at send time. One withdrawn child must not
  // disable a parent who still has another active child.
  const { data: links, error: linksError } = await admin
    .from("guardian_accounts")
    .select("guardian_id")
    .eq("guardian_id", guardianId)
    .eq("is_active", true)
    .limit(1);
  if (linksError || !links?.length) return json(403, { error: "No active parent account." });

  const { data: studentLinks, error: studentLinksError } = await admin
    .from("student_guardians")
    .select("student_id, students!inner(admission_number, full_name, enrolment_status)")
    .eq("guardian_id", guardianId);
  if (studentLinksError) return json(500, { error: "Could not verify current pupil enrolment." });

  const eligible = (studentLinks || []).some((link: Record<string, unknown>) => {
    const pupil = link.students as Record<string, unknown> | null;
    const label = String(pupil?.admission_number || "") + " " + String(pupil?.full_name || "");
    const status = String(pupil?.enrolment_status || "").trim().toLowerCase();
    return !!pupil && status === "active" && !/\b(test|demo|sample)\b/i.test(label);
  });
  if (!eligible) {
    await admin.from("guardian_web_push_subscriptions")
      .update({ revoked_at: new Date().toISOString(), updated_at: new Date().toISOString() })
      .eq("guardian_id", guardianId).is("revoked_at", null);
    return json(200, { ok: true, sent: 0, revoked: true, reason: "No active linked pupils." });
  }

  const { data: subscriptions, error: subscriptionError } = await admin
    .from("guardian_web_push_subscriptions")
    .select("id, endpoint, p256dh, auth")
    .eq("guardian_id", guardianId)
    .is("revoked_at", null);
  if (subscriptionError) return json(500, { error: "Could not load parent devices." });

  webpush.setVapidDetails(vapidSubject, vapidPublic, vapidPrivate);
  const payload = JSON.stringify({
    title: "Ampontuah Best Link Academy",
    body: "You have a new school update. Sign in to ABLA 360 Parent Portal to view it.",
    url: "/abla-360/ABLA_360_Parent_Portal.html",
    tag: "abla-school-update",
    category: "announcement",
  });

  let sent = 0;
  let expired = 0;
  let failed = 0;
  for (const row of subscriptions || []) {
    if (!isApprovedParentPushEndpoint(String(row.endpoint || ""))) {
      await admin.from("guardian_web_push_subscriptions")
        .update({ revoked_at: new Date().toISOString(), updated_at: new Date().toISOString() })
        .eq("id", row.id);
      expired++;
      continue;
    }
    try {
      await webpush.sendNotification({
        endpoint: row.endpoint,
        keys: { p256dh: row.p256dh, auth: row.auth },
      }, payload, { TTL: 60 * 60 * 12, urgency: "normal" });
      sent++;
    } catch (error) {
      const statusCode = Number((error as { statusCode?: number })?.statusCode || 0);
      if (classifyParentPushError(statusCode) === "expired") {
        await admin.from("guardian_web_push_subscriptions")
          .update({ revoked_at: new Date().toISOString(), updated_at: new Date().toISOString() })
          .eq("id", row.id);
        expired++;
      } else {
        failed++;
      }
    }
  }

  return json(200, { ok: true, sent, expired, failed });
});
