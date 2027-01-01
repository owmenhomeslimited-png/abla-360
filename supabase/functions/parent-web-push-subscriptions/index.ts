import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { isApprovedParentPushEndpoint, isValidParentPushSubscription } from "../_shared/parent-push-delivery.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: corsHeaders });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json(405, { error: "Method not allowed." });

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const vapidPublicKey = Deno.env.get("VAPID_PUBLIC_KEY");
  if (!supabaseUrl || !anonKey || !serviceKey || !vapidPublicKey) {
    return json(503, { error: "Parent notifications are not configured yet." });
  }

  const authorization = req.headers.get("Authorization") || "";
  if (!authorization.startsWith("Bearer ")) return json(401, { error: "Sign in is required." });

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: authData, error: authError } = await userClient.auth.getUser();
  const user = authData?.user;
  if (authError || !user) return json(401, { error: "Your parent session is no longer valid." });

  // Reuse the secured Parent Portal RPC: a parent must still have at least one
  // linked, active pupil. A withdrawn child does not disable a sibling's access.
  const { data: children, error: childrenError } = await userClient.rpc("parent_portal_my_children");
  if (childrenError || !Array.isArray(children)) return json(403, { error: "Your active parent access could not be verified." });
  const activeChildren = children.filter((child: Record<string, unknown>) => {
    const label = String(child.admission_number || "") + " " + String(child.full_name || "");
    const enrolmentStatus = String(child.enrolment_status || "").trim().toLowerCase();
    return enrolmentStatus === "active" && !/\b(test|demo|sample)\b/i.test(label);
  });
  if (activeChildren.length === 0) return json(403, { error: "Notifications are available only while at least one linked child is actively enrolled." });

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: accounts, error: accountError } = await admin
    .from("guardian_accounts")
    .select("guardian_id")
    .eq("user_id", user.id)
    .eq("is_active", true)
    .limit(2);
  if (accountError || !accounts || accounts.length !== 1) {
    return json(403, { error: "Your parent account link could not be verified by the school." });
  }
  const guardianId = accounts[0].guardian_id as string;

  let input: Record<string, unknown>;
  try {
    const parsed: unknown = await req.json();
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
      return json(400, { error: "Invalid request body." });
    }
    input = parsed as Record<string, unknown>;
  } catch {
    return json(400, { error: "Invalid request body." });
  }
  const action = String(input.action || "");

  if (action === "config") return json(200, { publicKey: vapidPublicKey });

  const userAgent = (req.headers.get("User-Agent") || "").slice(0, 500);
  if (action === "subscribe") {
    const subscription = input.subscription as Record<string, unknown> | undefined;
    const keys = subscription?.keys as Record<string, unknown> | undefined;
    const endpoint = String(subscription?.endpoint || "");
    const p256dh = String(keys?.p256dh || "");
    const auth = String(keys?.auth || "");
    if (!isValidParentPushSubscription(endpoint, p256dh, auth)) {
      return json(400, { error: "The browser returned an invalid push subscription." });
    }
    const subscriptionRecord = {
      guardian_id: guardianId,
      user_id: user.id,
      endpoint,
      p256dh,
      auth,
      user_agent: userAgent,
      consented_at: new Date().toISOString(),
      last_seen_at: new Date().toISOString(),
      revoked_at: null,
      updated_at: new Date().toISOString(),
    };

    // Insert without updating on conflict. A separate read followed by a
    // normal upsert is vulnerable to two parent accounts racing to claim the
    // same endpoint: both can pass the ownership check and the later upsert
    // can transfer the endpoint. ignoreDuplicates makes the unique constraint
    // the atomic ownership gate; only the existing owner may refresh its row.
    const { data: insertedEndpoint, error: insertError } = await admin
      .from("guardian_web_push_subscriptions")
      .upsert(subscriptionRecord, { onConflict: "endpoint", ignoreDuplicates: true })
      .select("user_id, guardian_id")
      .maybeSingle();
    if (insertError) return json(500, { error: "The notification subscription could not be saved." });

    if (!insertedEndpoint) {
      const { data: existingEndpoint, error: endpointLookupError } = await admin
        .from("guardian_web_push_subscriptions")
        .select("user_id, guardian_id")
        .eq("endpoint", endpoint)
        .maybeSingle();
      if (endpointLookupError) return json(500, { error: "The device subscription could not be checked." });
      if (!existingEndpoint || existingEndpoint.user_id !== user.id || existingEndpoint.guardian_id !== guardianId) {
        return json(409, { error: "This device subscription is already linked to another parent account." });
      }

      const { data: refreshedEndpoint, error: refreshError } = await admin
        .from("guardian_web_push_subscriptions")
        .update({
          p256dh,
          auth,
          user_agent: userAgent,
          consented_at: subscriptionRecord.consented_at,
          last_seen_at: subscriptionRecord.last_seen_at,
          revoked_at: null,
          updated_at: subscriptionRecord.updated_at,
        })
        .eq("endpoint", endpoint)
        .eq("user_id", user.id)
        .eq("guardian_id", guardianId)
        .select("id")
        .maybeSingle();
      if (refreshError || !refreshedEndpoint) {
        return json(409, { error: "The device subscription ownership changed; please retry." });
      }
    }
    const { error: consentError } = await admin.from("guardian_web_push_consent_events").insert({
      guardian_id: guardianId, user_id: user.id, action: "enabled",
      method: "parent_portal_button", user_agent: userAgent,
    });
    if (consentError) {
      const { error: revokeError } = await admin.from("guardian_web_push_subscriptions")
        .update({ revoked_at: new Date().toISOString(), updated_at: new Date().toISOString() })
        .eq("endpoint", endpoint).eq("user_id", user.id).eq("guardian_id", guardianId);
      if (revokeError) {
        return json(500, { error: "Consent could not be recorded and device revocation could not be confirmed. Please contact the school before relying on notification settings." });
      }
      return json(500, { error: "Consent could not be recorded; the device subscription was disabled." });
    }
    return json(200, { ok: true, enabled: true });
  }

  if (action === "unsubscribe") {
    const endpoint = String(input.endpoint || "");
    if (endpoint.length > 2048 || !isApprovedParentPushEndpoint(endpoint)) return json(400, { error: "Invalid subscription endpoint." });
    const { error } = await admin.from("guardian_web_push_subscriptions")
      .update({ revoked_at: new Date().toISOString(), updated_at: new Date().toISOString() })
      .eq("endpoint", endpoint).eq("user_id", user.id).is("revoked_at", null);
    if (error) return json(500, { error: "The notification subscription could not be disabled." });
    const { error: consentError } = await admin.from("guardian_web_push_consent_events").insert({
      guardian_id: guardianId, user_id: user.id, action: "disabled",
      method: "parent_portal_button", user_agent: userAgent,
    });
    if (consentError) {
      // The endpoint is already revoked. Report the audit failure rather than
      // claiming the opt-out workflow completed cleanly; a retry can record it.
      return json(500, { error: "Notifications are disabled on the server, but the opt-out record could not be saved. Please retry to complete the audit record." });
    }
    return json(200, { ok: true, enabled: false });
  }

  return json(400, { error: "Unsupported notification action." });
});
