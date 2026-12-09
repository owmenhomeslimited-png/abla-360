// ABLA 360 Attendance QR Edge Function
// Security-first scaffold. QR actions remain disabled until the matching
// database RPCs and QR_TOKEN_ENCRYPTION_KEY have been installed and audited.
//
// Deploy with JWT verification enabled. Never place service-role keys or
// encryption keys in browser code.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function reply(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return reply(405, { error: "Method not allowed." });
  }

  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) {
    return reply(401, { error: "A signed-in staff session is required." });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (!supabaseUrl || !anonKey) {
    return reply(503, { error: "Server configuration is incomplete." });
  }

  // User-scoped client: the caller's JWT is forwarded. No service-role key.
  const supabase = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: userData, error: userError } = await supabase.auth.getUser();
  if (userError || !userData.user) {
    return reply(401, { error: "The staff session is invalid or expired." });
  }

  const { data: profile, error: profileError } = await supabase
    .from("staff_profiles")
    .select("id, role, is_active")
    .eq("user_id", userData.user.id)
    .eq("is_active", true)
    .maybeSingle();

  if (profileError || !profile || !["proprietor", "administrator"].includes(profile.role)) {
    return reply(403, { error: "Only active school leadership can manage QR credentials." });
  }

  let payload: { action?: string };
  try {
    payload = await req.json();
  } catch {
    return reply(400, { error: "A valid JSON request is required." });
  }

  if (payload.action === "health") {
    return reply(200, {
      status: "ready-for-database-integration",
      authenticated: true,
      role: profile.role,
      qr_actions_enabled: false,
    });
  }

  // Deliberately fail closed. Do not issue, replace, or reveal QR tokens
  // until encrypted-token storage and audited RPCs are in place.
  return reply(501, {
    error: "QR actions are not enabled yet.",
    next_step: "Install and audit the encrypted QR database RPCs before enabling issue or reprint.",
  });
});
