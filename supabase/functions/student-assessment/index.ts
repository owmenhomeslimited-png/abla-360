import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { corsHeaders, isAllowedOrigin } from "../_shared/cors.ts";

const encoder = new TextEncoder();
const respond = (req: Request, status: number, body: unknown) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders(req), "Content-Type": "application/json", "Cache-Control": "no-store" },
  });

function randomHex(bytes: number): string {
  const data = crypto.getRandomValues(new Uint8Array(bytes));
  return [...data].map((v) => v.toString(16).padStart(2, "0")).join("");
}
async function sha256(value: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", encoder.encode(value));
  return [...new Uint8Array(digest)].map((v) => v.toString(16).padStart(2, "0")).join("");
}
async function fingerprint(req: Request, secret: string): Promise<string> {
  const ip = (req.headers.get("x-forwarded-for") || "unknown").split(",")[0].trim();
  const agent = (req.headers.get("user-agent") || "unknown").slice(0, 200);
  const key = await crypto.subtle.importKey("raw", encoder.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const signature = await crypto.subtle.sign("HMAC", key, encoder.encode(ip + "|" + agent));
  return [...new Uint8Array(signature)].map((v) => v.toString(16).padStart(2, "0")).join("");
}
const eq = (value: string) => encodeURIComponent(value);
function shuffled<T>(values: T[]): T[] {
  const result = [...values];
  for (let i = result.length - 1; i > 0; i--) {
    const j = crypto.getRandomValues(new Uint32Array(1))[0] % (i + 1);
    [result[i], result[j]] = [result[j], result[i]];
  }
  return result;
}

Deno.serve(async (req: Request) => {
  if (!isAllowedOrigin(req)) return new Response(JSON.stringify({ error: "Origin not allowed." }), { status: 403, headers: { "Content-Type": "application/json", "Vary": "Origin" } });
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders(req) });
  if (req.method !== "POST") return respond(req, 405, { error: "Method not allowed." });

  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anon || !service) return respond(req, 503, { error: "Assessment service is not configured." });
  const headers = { apikey: service, Authorization: "Bearer " + service, "Content-Type": "application/json" };
  const db = async (path: string, method = "GET", body?: unknown, prefer?: string) => {
    const response = await fetch(url + "/rest/v1/" + path, {
      method, headers: { ...headers, ...(prefer ? { Prefer: prefer } : {}) },
      ...(body === undefined ? {} : { body: JSON.stringify(body) }),
    });
    const raw = await response.text();
    let data: any = null;
    try { data = raw ? JSON.parse(raw) : null; } catch { data = raw; }
    if (!response.ok) {
      console.error("Assessment data request failed", method, path.split("?")[0], response.status, raw.slice(0, 500));
      throw new Error("The assessment service could not complete the request.");
    }
    return data;
  };
  const now = new Date();
  try {
    const body = await req.json();
    const mode = String(body?.mode || "");

    if (mode === "issue_codes") {
      const auth = req.headers.get("Authorization") || "";
      if (!auth.startsWith("Bearer ")) return respond(req, 401, { error: "Please sign in as an ABLA staff member." });
      const userResponse = await fetch(url + "/auth/v1/user", { headers: { apikey: anon, Authorization: auth } });
      if (!userResponse.ok) return respond(req, 401, { error: "Your staff session is invalid or has expired." });
      const user = await userResponse.json();
      const profiles = await db("staff_profiles?select=id,role,is_active&user_id=eq." + eq(user.id) + "&limit=1");
      const profile = profiles?.[0];
      if (!profile?.is_active || !["proprietor", "administrator", "teacher"].includes(profile.role)) {
        return respond(req, 403, { error: "An active teacher or school leader account is required." });
      }
      const assessmentId = String(body?.assessment_id || "");
      if (!/^[0-9a-f-]{36}$/i.test(assessmentId)) return respond(req, 400, { error: "Choose a valid assessment." });
      const packs = await db("assessment_packs?select=id,status,class_subject_id,academic_term_id,title,opens_at,closes_at& id=eq." .replace("& ", "&") + eq(assessmentId) + "&limit=1");
      const pack = packs?.[0];
      if (!pack || !["scheduled", "open"].includes(pack.status) || !pack.opens_at || !pack.closes_at || new Date(pack.closes_at) <= now) {
        return respond(req, 409, { error: "Schedule and approve the assessment before issuing pupil access codes." });
      }
      const subjects = await db("class_subjects?select=id,class_id& id=eq.".replace("& ", "&") + eq(pack.class_subject_id) + "&limit=1");
      const classId = subjects?.[0]?.class_id;
      const terms = await db("academic_terms?select=academic_year&id=eq." + eq(pack.academic_term_id) + "&limit=1");
      const academicYear = terms?.[0]?.academic_year;
      if (!classId || !academicYear) return respond(req, 409, { error: "The assessment class or academic year could not be verified." });
      if (profile.role === "teacher") {
        const assignments = await db("academic_subject_teacher_assignments?select=id&class_subject_id=eq." + eq(pack.class_subject_id) + "&academic_year=eq." + eq(academicYear) + "&staff_profile_id=eq." + eq(profile.id) + "&is_active=eq.true&limit=1");
        if (!assignments?.length) return respond(req, 403, { error: "You are not assigned to teach this class and subject." });
      }
      const students = await db("students?select=id,full_name&academic_class_id=eq." + eq(classId) + "&enrolment_status=eq.Active&order=full_name.asc");
      if (!students?.length) return respond(req, 409, { error: "No active pupils were found in this class." });
      const issued: Array<{ student_id: string; pupil: string; access_code: string }> = [];
      for (const student of students) {
        const code = randomHex(6).toUpperCase();
        const codeHash = await sha256(code);
        await db("assessment_student_access_codes?on_conflict=code_hash", "POST", {
          assessment_id: assessmentId, student_id: student.id, code_hash: codeHash,
          expires_at: pack.closes_at, created_by: user.id,
        }, "resolution=merge-duplicates,return=minimal");
        issued.push({ student_id: student.id, pupil: student.full_name, access_code: code });
      }
      return respond(req, 200, { assessment: pack.title, count: issued.length, codes: issued, warning: "Show or print these codes securely. They are displayed once and are not stored in readable form." });
    }

    const fingerprintHash = await fingerprint(req, service);
    const limits = await db("assessment_portal_rate_limits?select=fingerprint_hash,window_started_at,request_count&fingerprint_hash=eq." + eq(fingerprintHash) + "&limit=1");
    const limit = limits?.[0];
    if (!limit || now.getTime() - new Date(limit.window_started_at).getTime() > 15 * 60 * 1000) {
      await db("assessment_portal_rate_limits?on_conflict=fingerprint_hash", "POST", {
        fingerprint_hash: fingerprintHash, window_started_at: now.toISOString(), request_count: 1, updated_at: now.toISOString(),
      }, "resolution=merge-duplicates,return=minimal");
    } else {
      if (Number(limit.request_count) >= 12) return respond(req, 429, { error: "Too many attempts. Wait 15 minutes before trying again." });
      await db("assessment_portal_rate_limits?fingerprint_hash=eq." + eq(fingerprintHash), "PATCH", {
        request_count: Number(limit.request_count) + 1, updated_at: now.toISOString(),
      }, "return=minimal");
    }

    if (mode === "redeem_code") {
      const code = String(body?.access_code || "").replace(/\s+/g, "").toUpperCase();
      if (!/^[0-9A-F]{12}$/.test(code)) return respond(req, 401, { error: "The access code is invalid or has expired." });
      const codeHash = await sha256(code);
      const codes = await db("assessment_student_access_codes?select=id,assessment_id,student_id,expires_at,revoked_at,used_at&code_hash=eq." + eq(codeHash) + "&limit=1");
      const access = codes?.[0];
      if (!access || access.revoked_at || access.used_at || new Date(access.expires_at) <= now) return respond(req, 401, { error: "The access code is invalid or has expired." });
      const packs = await db("assessment_packs?select=id,title,status,duration_minutes,opens_at,closes_at,max_attempts,randomize_questions,class_subject_id& id=eq.".replace("& ", "&") + eq(access.assessment_id) + "&limit=1");
      const pack = packs?.[0];
      if (!pack || !["scheduled", "open"].includes(pack.status) || !pack.opens_at || !pack.closes_at || now < new Date(pack.opens_at) || now >= new Date(pack.closes_at)) {
        return respond(req, 409, { error: "This assessment is not currently open." });
      }
      const studentRows = await db("students?select=id,full_name,academic_class_id,enrolment_status&id=eq." + eq(access.student_id) + "&limit=1");
      const student = studentRows?.[0];
      const subjects = await db("class_subjects?select=class_id&id=eq." + eq(pack.class_subject_id) + "&limit=1");
      if (!student || student.enrolment_status !== "Active" || student.academic_class_id !== subjects?.[0]?.class_id) {
        return respond(req, 401, { error: "The access code is invalid or has expired." });
      }
      const prior = await db("student_assessment_attempts?select=id,attempt_number&assessment_id=eq." + eq(pack.id) + "&student_id=eq." + eq(student.id));
      const attemptNumber = (prior?.length || 0) + 1;
      if (attemptNumber > Number(pack.max_attempts || 1)) return respond(req, 409, { error: "The permitted number of attempts has been used." });
      const questions = await db("assessment_questions?select=id&assessment_id=eq." + eq(pack.id) + "&order=sort_order.asc,question_number.asc");
      if (!questions?.length) return respond(req, 409, { error: "This assessment has no questions yet. Please contact your teacher." });
      const questionOrder = pack.randomize_questions ? shuffled(questions.map((q: any) => q.id)) : questions.map((q: any) => q.id);
      const duration = Math.max(1, Math.min(300, Number(pack.duration_minutes) || 60));
      const expiresAt = new Date(Math.min(now.getTime() + duration * 60000, new Date(pack.closes_at).getTime())).toISOString();
      const sessionToken = randomHex(32);
      const attempts = await db("student_assessment_attempts", "POST", {
        assessment_id: pack.id, student_id: student.id, access_code_id: access.id,
        session_token_hash: await sha256(sessionToken), attempt_number: attemptNumber,
        expires_at: expiresAt, question_order: questionOrder, total_marks: 0,
      }, "return=representation");
      const attempt = attempts?.[0];
      if (!attempt) throw new Error("The assessment attempt could not be started.");
      await db("assessment_student_access_codes?id=eq." + eq(access.id), "PATCH", { used_at: now.toISOString() }, "return=minimal");
      return respond(req, 200, { session_token: sessionToken, attempt_id: attempt.id, pupil: student.full_name, assessment: pack.title, expires_at: expiresAt });
    }

    const sessionToken = String(body?.session_token || "");
    if (!/^[0-9a-f]{64}$/i.test(sessionToken)) return respond(req, 401, { error: "Your assessment session is invalid. Enter your access code again." });
    const tokenHash = await sha256(sessionToken);
    const attempts = await db("student_assessment_attempts?select=id,assessment_id,student_id,status,expires_at,question_order&session_token_hash=eq." + eq(tokenHash) + "&limit=1");
    const attempt = attempts?.[0];
    if (!attempt || attempt.status !== "in_progress") return respond(req, 409, { error: "This assessment attempt is no longer active." });
    if (new Date(attempt.expires_at) <= now) {
      await db("student_assessment_attempts?id=eq." + eq(attempt.id), "PATCH", { status: "auto_submitted", submitted_at: now.toISOString() }, "return=minimal");
      return respond(req, 409, { error: "Time is up. Your saved answers have been submitted." });
    }

    if (mode === "load_test") {
      const ids = Array.isArray(attempt.question_order) ? attempt.question_order : [];
      if (!ids.length) return respond(req, 409, { error: "No questions are available for this attempt." });
      const questions = await db("assessment_questions?select=id,question_number,question_type,question_text,options,marks,sort_order&assessment_id=eq." + eq(attempt.assessment_id) + "&order=sort_order.asc,question_number.asc");
      const byId = new Map((questions || []).map((q: any) => [q.id, q]));
      const ordered = ids.map((id: string) => byId.get(id)).filter(Boolean);
      const answers = await db("student_assessment_answers?select=question_id,answer,saved_at&attempt_id=eq." + eq(attempt.id));
      return respond(req, 200, { questions: ordered, answers: answers || [], expires_at: attempt.expires_at });
    }

    if (mode === "save_answer") {
      const questionId = String(body?.question_id || "");
      const answer = body?.answer;
      if (!/^[0-9a-f-]{36}$/i.test(questionId) || JSON.stringify(answer ?? null).length > 8000) {
        return respond(req, 400, { error: "The answer is invalid or too long." });
      }
      const questionRows = await db("assessment_questions?select=id&assessment_id=eq." + eq(attempt.assessment_id) + "&id=eq." + eq(questionId) + "&limit=1");
      if (!questionRows?.length) return respond(req, 400, { error: "That question does not belong to this assessment." });
      await db("student_assessment_answers?on_conflict=attempt_id,question_id", "POST", {
        attempt_id: attempt.id, question_id: questionId, answer: answer ?? null, saved_at: now.toISOString(),
      }, "resolution=merge-duplicates,return=minimal");
      return respond(req, 200, { saved: true, saved_at: now.toISOString() });
    }

    if (mode === "submit_test") {
      const questions = await db("assessment_questions?select=id,question_type,correct_answer,marks&assessment_id=eq." + eq(attempt.assessment_id));
      const answers = await db("student_assessment_answers?select=id,question_id,answer&attempt_id=eq." + eq(attempt.id));
      const answerByQuestion = new Map((answers || []).map((a: any) => [a.question_id, a]));
      let autoScore = 0;
      let totalMarks = 0;
      let needsTeacher = false;
      for (const question of questions || []) {
        totalMarks += Number(question.marks) || 0;
        const answerRow = answerByQuestion.get(question.id);
        if (["multiple_choice", "true_false"].includes(question.question_type) && question.correct_answer !== null && question.correct_answer !== undefined) {
          const correct = JSON.stringify(question.correct_answer);
          const submitted = JSON.stringify(answerRow?.answer ?? null);
          const awarded = correct === submitted ? Number(question.marks) : 0;
          autoScore += awarded;
          if (answerRow) await db("student_assessment_answers?id=eq." + eq(answerRow.id), "PATCH", { marks_awarded: awarded }, "return=minimal");
        } else needsTeacher = true;
      }
      await db("student_assessment_attempts?id=eq." + eq(attempt.id), "PATCH", {
        status: "submitted", submitted_at: now.toISOString(), auto_score: autoScore,
        total_marks: totalMarks, marking_status: needsTeacher ? "awaiting_teacher" : "marked",
      }, "return=minimal");
      return respond(req, 200, { submitted: true, message: "Your answers have been submitted. Your teacher will review and release your result." });
    }
    return respond(req, 400, { error: "Unknown assessment action." });
  } catch (error) {
    console.error("student-assessment request failed", error);
    return respond(req, 500, { error: "The assessment could not be processed. Please ask your teacher for help." });
  }
});
