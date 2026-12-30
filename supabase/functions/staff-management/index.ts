// ABLA 360 Staff Management — server-side invitation and access control
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { corsHeaders, isAllowedOrigin } from "../_shared/cors.ts";
import { canManageStaff } from "../_shared/staff-access.ts";

const reply = (req: Request, status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders(req), "Content-Type": "application/json" } });
const validRoles = ["administrator", "teacher", "finance"];
const validUuid = (v: unknown): v is string => typeof v === "string" && /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(v);

Deno.serve(async (req: Request) => {
  if (!isAllowedOrigin(req)) return new Response(JSON.stringify({ error: "Origin not allowed." }), {
    status: 403, headers: { "Content-Type": "application/json", "Vary": "Origin" },
  });
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders(req) });
  if (req.method !== "POST") return reply(req,405, { error: "Method not allowed." });

  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) return reply(req,401, { error: "Please sign in first." });

  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  if (!url || !anon) return reply(req,503, { error: "Server configuration is incomplete." });

  const caller = createClient(url, anon, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: authData, error: authError } = await caller.auth.getUser();
  if (authError || !authData.user) return reply(req,401, { error: "Your session has expired. Please sign in again." });

  const { data: profile, error: profileError } = await caller.from("staff_profiles")
    .select("role,is_active").eq("user_id", authData.user.id).eq("is_active", true).maybeSingle();
  if (profileError || !canManageStaff(profile?.role, profile?.is_active)) return reply(req,403, { error: "Only the active proprietor can manage staff accounts." });

  let payload: { action?: string; full_name?: string; email?: string; role?: string; staff_id?: string; is_active?: boolean };
  try { payload = await req.json(); } catch { return reply(req,400, { error: "A valid request is required." }); }

  let secretKey: string | undefined;
  try {
    const secretMap = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") || "{}");
    secretKey = secretMap.default;
  } catch { /* handled below */ }
  if (!secretKey) secretKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!secretKey) return reply(req,503, { error: "Secure staff administration is not configured on the server." });

  const admin = createClient(url, secretKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const recordStaffAudit = async (action: string, recordId: string, details: Record<string, unknown>): Promise<boolean> => {
    const { error } = await admin.from("audit_logs").insert({
      actor_id: authData.user.id, action, table_name: "staff_profiles", record_id: recordId, details,
    });
    if (error) console.error("Staff audit event could not be written:", action, error.message);
    return !error;
  };

  if (payload.action === "history") {
    if (!validUuid(payload.staff_id)) return reply(req,400, { error: "Select a valid staff account." });
    const { data: target, error: targetError } = await admin.from("staff_profiles")
      .select("id,user_id,full_name,role,is_active,created_at").eq("id", payload.staff_id).maybeSingle();
    if (targetError || !target) return reply(req,404, { error: "Staff account not found." });
    const { data: authResult, error: authLookupError } = await admin.auth.admin.getUserById(target.user_id);
    if (authLookupError || !authResult?.user) return reply(req,404, { error: "The linked authentication account could not be found." });
    const { data: events, error: historyError } = await admin.from("audit_logs")
      .select("action,created_at,details").eq("table_name", "staff_profiles")
      .eq("record_id", target.id).order("created_at", { ascending: false }).limit(25);
    if (historyError) return reply(req,500, { error: "Staff activity history could not be loaded." });
    return reply(req,200, {
      staff: {
        full_name: target.full_name, role: target.role, is_active: target.is_active,
        created_at: target.created_at, email: authResult.user.email || "",
        email_confirmed: !!authResult.user.email_confirmed_at,
      },
      events: (events || []).map((event) => {
        const d = event.details && typeof event.details === "object" ? event.details as Record<string, unknown> : {};
        const allowedRoles = ["proprietor", "administrator", "teacher", "finance"];
        return {
          action: event.action,
          created_at: event.created_at,
          role_before: allowedRoles.includes(String(d.role_before)) ? d.role_before : null,
          role_after: allowedRoles.includes(String(d.role_after)) ? d.role_after : null,
          active_before: typeof d.is_active_before === "boolean" ? d.is_active_before : null,
          active_after: typeof d.is_active_after === "boolean" ? d.is_active_after : null,
          email_changed: d.email_changed === true,
          changed_fields: Array.isArray(d.changed_fields) ? d.changed_fields.filter((v) => ["role", "is_active", "email"].includes(String(v))) : [],
        };
      }),
    });
  }

  if (payload.action === "list") {
    const { data, error } = await admin.from("staff_profiles")
      .select("id,user_id,full_name,role,is_active,created_at")
      .order("created_at", { ascending: true });
    if (error) return reply(req,500, { error: "Staff list could not be loaded." });
    const staff = await Promise.all((data || []).map(async (member) => {
      const { data: authResult } = await admin.auth.admin.getUserById(member.user_id);
      return { ...member, email: authResult?.user?.email || "", email_confirmed: !!authResult?.user?.email_confirmed_at };
    }));
    return reply(req,200, { staff });
  }

  if (payload.action === "invite") {
    const fullName = typeof payload.full_name === "string" ? payload.full_name.trim() : "";
    const email = typeof payload.email === "string" ? payload.email.trim().toLowerCase() : "";
    const role = payload.role;
    if (fullName.length < 2 || fullName.length > 120) return reply(req,400, { error: "Enter the staff member's full name." });
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254) return reply(req,400, { error: "Enter a valid email address." });
    if (!validRoles.includes(role || "")) return reply(req,400, { error: "Choose administrator, teacher or finance." });
    const { data: invited, error: inviteError } = await admin.auth.admin.inviteUserByEmail(email, {
      data: { full_name: fullName, school: "Ampontuah Best Link Academy" },
    });
    if (inviteError || !invited.user) return reply(req,400, { error: inviteError?.message || "The invitation could not be sent." });
    const { data: createdProfile, error: upsertError } = await admin.from("staff_profiles").upsert({
      user_id: invited.user.id, full_name: fullName, role, is_active: true,
    }, { onConflict: "user_id" }).select("id").single();
    if (upsertError || !createdProfile) {
      await admin.auth.admin.deleteUser(invited.user.id);
      return reply(req,500, { error: "The staff profile could not be created. The invited account was cancelled." });
    }
    if (!await recordStaffAudit("staff_invited", createdProfile.id, { role, invitation_sent: true })) {
      return reply(req,500, { error: "The invitation was sent, but its audit record could not be saved. Contact the proprietor before making further changes." });
    }
    return reply(req,200, { message: "Invitation sent. The staff member must use the email invitation to set up access.", invited: true });
  }

  if (payload.action === "resend_invitation" || payload.action === "send_password_reset") {
    if (!validUuid(payload.staff_id)) return reply(req,400, { error: "Select a valid staff account." });
    const { data: target, error: targetError } = await admin.from("staff_profiles").select("id,user_id,role,is_active").eq("id", payload.staff_id).maybeSingle();
    if (targetError || !target) return reply(req,404, { error: "Staff account not found." });
    if (target.role === "proprietor") return reply(req,403, { error: "The proprietor account is protected." });
    if (!target.is_active) return reply(req,400, { error: "Reactivate this staff account before sending access emails." });
    const { data: authResult, error: authLookupError } = await admin.auth.admin.getUserById(target.user_id);
    const email = authResult?.user?.email;
    if (authLookupError || !authResult?.user || !email) return reply(req,404, { error: "The linked authentication account or email could not be found." });
    const redirectTo = "https://owmenhomeslimited-png.github.io/abla-360/ABLA_360_Staff_Management.html";
    if (payload.action === "resend_invitation") {
      if (authResult.user.email_confirmed_at) return reply(req,400, { error: "This email is already confirmed. Use Send password reset instead." });
      const { error } = await admin.auth.resend({ type: "signup", email, options: { emailRedirectTo: redirectTo } });
      if (error) return reply(req,400, { error: error.message || "The invitation could not be resent." });
      if (!await recordStaffAudit("staff_invitation_resent", target.id, { invitation_resent: true })) {
        return reply(req,500, { error: "The invitation email was sent, but its audit record could not be saved. Contact the proprietor." });
      }
      return reply(req,200, { message: "A fresh account invitation has been sent to the staff member's registered email address." });
    }
    const { error } = await admin.auth.resetPasswordForEmail(email, { redirectTo });
    if (error) return reply(req,400, { error: error.message || "The password reset email could not be sent." });
    if (!await recordStaffAudit("staff_password_reset_requested", target.id, { password_reset_email_sent: true })) {
      return reply(req,500, { error: "The password reset email was sent, but its audit record could not be saved. Contact the proprietor." });
    }
    return reply(req,200, { message: "A secure password reset link has been sent to the staff member's registered email address." });
  }

  if (payload.action === "update") {
    if (!validUuid(payload.staff_id)) return reply(req,400, { error: "Select a valid staff account." });
    const changes: Record<string, unknown> = {};
    const email = typeof payload.email === "string" ? payload.email.trim().toLowerCase() : "";
    if (payload.email !== undefined && (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254)) return reply(req,400, { error: "Enter a valid email address." });
    if (payload.role !== undefined) {
      if (!validRoles.includes(payload.role)) return reply(req,400, { error: "Invalid staff role." });
      changes.role = payload.role;
    }
    if (payload.is_active !== undefined) {
      if (typeof payload.is_active !== "boolean") return reply(req,400, { error: "Invalid account status." });
      changes.is_active = payload.is_active;
    }
    const { data: target, error: targetError } = await admin.from("staff_profiles").select("id,user_id,role,is_active").eq("id", payload.staff_id).maybeSingle();
    if (targetError || !target) return reply(req,404, { error: "Staff account not found." });
    if (target.role === "proprietor") return reply(req,403, { error: "The proprietor account is protected." });
    let emailChanged = false;
    if (payload.email !== undefined) {
      const { data: currentAuth, error: currentAuthError } = await admin.auth.admin.getUserById(target.user_id);
      if (currentAuthError || !currentAuth?.user) return reply(req,404, { error: "The linked authentication account could not be found." });
      if ((currentAuth.user.email || "").toLowerCase() !== email) {
        const { error: emailError } = await admin.auth.admin.updateUserById(target.user_id, { email });
        if (emailError) return reply(req,400, { error: emailError.message || "The authentication email could not be updated." });
        emailChanged = true;
      }
    }
    if (Object.keys(changes).length) {
      const { error } = await admin.from("staff_profiles").update(changes).eq("id", payload.staff_id);
      if (error) return reply(req,500, { error: "Staff access could not be updated." });
    }
    const changedFields = [...Object.keys(changes), ...(emailChanged ? ["email"] : [])];
    if (changedFields.length) {
      const auditSaved = await recordStaffAudit("staff_access_updated", target.id, {
        changed_fields: changedFields,
        role_before: target.role,
        role_after: changes.role ?? target.role,
        is_active_before: target.is_active,
        is_active_after: changes.is_active ?? target.is_active,
        email_changed: emailChanged,
      });
      if (!auditSaved) return reply(req,500, { error: "Staff access was updated, but its audit record could not be saved. Contact the proprietor." });
    }
    return reply(req,200, { message: payload.email !== undefined ? "Authentication email updated. The existing staff profile and role were preserved." : "Staff access updated." });
  }
  return reply(req,400, { error: "Unsupported staff management action." });
});