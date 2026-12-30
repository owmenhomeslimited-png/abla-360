import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { corsHeaders, isAllowedOrigin } from "../_shared/cors.ts";
import { isAssessmentCodeIssuable, isAssessmentWindowOpen, isValidAssessmentSessionToken, normalizeAssessmentAccessCode, scoreObjectiveAnswer } from "../_shared/assessment-security.ts";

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
async function fingerprint(req: Request, secret: string, scope: string): Promise<string> {
  const ip = (req.headers.get("x-forwarded-for") || "unknown").split(",")[0].trim();
  const agent = (req.headers.get("user-agent") || "unknown").slice(0, 200);
  const key = await crypto.subtle.importKey("raw", encoder.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  // Scope by the individual access code so a shared classroom network does not
  // make one pupil's attempts consume another pupil's rate-limit allowance.
  const signature = await crypto.subtle.sign("HMAC", key, encoder.encode(ip + "|" + agent + "|" + scope));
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
  const db = async (path: string, method = "GET", body?: unknown, prefer?: string, range?: string) => {
    const response = await fetch(url + "/rest/v1/" + path, {
      method, headers: { ...headers, ...(prefer ? { Prefer: prefer } : {}), ...(range ? { Range: range } : {}) },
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
  // PostgREST may enforce a row cap lower than the requested page size.
  // Follow Content-Range totals rather than treating a short capped page as EOF.
  const dbAll = async (path: string, pageSize = 1000) => {
    const rows: any[] = [];
    for (let offset = 0; ; offset += pageSize) {
      const response = await fetch(url + "/rest/v1/" + path, {
        method: "GET",
        headers: { ...headers, Range: `${offset}-${offset + pageSize - 1}` },
      });
      const raw = await response.text();
      let page: any = null;
      try { page = raw ? JSON.parse(raw) : []; } catch { page = raw; }
      if (!response.ok) {
        console.error("Assessment data request failed", "GET", path.split("?")[0], response.status, String(raw).slice(0, 500));
        throw new Error("The assessment service could not complete the request.");
      }
      if (!Array.isArray(page)) throw new Error("The assessment service returned an invalid paged result.");
      rows.push(...page);
      const contentRange = response.headers.get("Content-Range") || "";
      const [rangePart, totalPart] = contentRange.split("/");
      const rangeEnd = rangePart?.split("-")[1];
      if (totalPart && totalPart !== "*" && rangeEnd !== undefined) {
        if (Number(rangeEnd) + 1 >= Number(totalPart)) return rows;
      } else if (page.length === 0 || page.length < pageSize) {
        return rows;
      }
      if (page.length === 0) return rows;
    }
  };
  const now = new Date();
  try {
    const body = await req.json();
    const mode = String(body?.mode || "");

    if (mode === "parent_results") {
      const auth = req.headers.get("Authorization") || "";
      if (!auth.startsWith("Bearer ")) return respond(req, 401, { error: "Please sign in to your verified parent account." });
      const userResponse = await fetch(url + "/auth/v1/user", { headers: { apikey: anon, Authorization: auth } });
      if (!userResponse.ok) return respond(req, 401, { error: "Your parent session is invalid or has expired." });
      const childrenResponse = await fetch(url + "/rest/v1/rpc/parent_portal_my_children", {
        method: "POST",
        headers: { apikey: anon, Authorization: auth, "Content-Type": "application/json" },
        body: "{}",
      });
      if (!childrenResponse.ok) return respond(req, 403, { error: "Your verified parent-child links could not be confirmed." });
      const linkedChildren = await childrenResponse.json();
      const isTestLabel = (value: unknown) => /\b(test|demo|sample)\b/i.test(String(value || ""));
      const children = (Array.isArray(linkedChildren) ? linkedChildren : []).filter((child: any) =>
        child?.student_id && /^[0-9a-f-]{36}$/i.test(String(child.student_id)) &&
        !isTestLabel(child.admission_number) && !isTestLabel(child.full_name)
      );
      const childIds = [...new Set(children.map((child: any) => String(child.student_id)))];
      if (!childIds.length) return respond(req, 200, { results: [] });
      const childFilter = "(" + childIds.map(eq).join(",") + ")";
      const selectedResults = await dbAll("academic_subject_results?select=id,academic_term_id,student_id,class_subject_id,task_1_class_test,task_2_individual_test,task_3_group_work,task_4_project_work,exam_raw_mark,subject_remark_override,teacher_comment,published_at&student_id=in." + childFilter + "&status=eq.published&published_at=not.is.null");
      if (!selectedResults?.length) return respond(req, 200, { results: [] });
      const classSubjectIds: string[] = [...new Set<string>(selectedResults.map((row: any) => String(row.class_subject_id)).filter((id: string) => /^[0-9a-f-]{36}$/i.test(id)))];
      const classSubjectFilter = "(" + classSubjectIds.map(eq).join(",") + ")";
      const allPublished = await dbAll("academic_subject_results?select=id,academic_term_id,student_id,class_subject_id,task_1_class_test,task_2_individual_test,task_3_group_work,task_4_project_work,exam_raw_mark&class_subject_id=in." + classSubjectFilter + "&status=eq.published&published_at=not.is.null");
      const [classSubjects, terms] = await Promise.all([
        db("class_subjects?select=id,class_id,subject_id&id=in." + classSubjectFilter),
        db("academic_terms?select=id,academic_year,term_name,start_date&id=in.(" + [...new Set<string>(selectedResults.map((row: any) => String(row.academic_term_id)))].map(eq).join(",") + ")"),
      ]);
      const classIds: string[] = [...new Set<string>((classSubjects || []).map((row: any) => String(row.class_id)))];
      const subjectIds: string[] = [...new Set<string>((classSubjects || []).map((row: any) => String(row.subject_id)))];
      const [classes, subjects] = await Promise.all([
        db("academic_classes?select=id,class_name&id=in.(" + classIds.map(eq).join(",") + ")"),
        db("curriculum_subjects?select=id,subject_name&id=in.(" + subjectIds.map(eq).join(",") + ")"),
      ]);
      const classSubjectById = new Map<string, any>((classSubjects || []).map((row: any) => [row.id, row] as [string, any]));
      const classNameById = new Map<string, string>((classes || []).map((row: any) => [row.id, row.class_name] as [string, string]));
      const subjectNameById = new Map<string, string>((subjects || []).map((row: any) => [row.id, row.subject_name] as [string, string]));
      const termById = new Map<string, any>((terms || []).map((row: any) => [row.id, row] as [string, any]));
      const childById = new Map<string, any>(children.map((child: any) => [child.student_id, child] as [string, any]));
      const scoreById = new Map<string, number>();
      const rankGroups = new Map<string, Array<{ id: string; score: number }>>();
      for (const row of allPublished || []) {
        const taskMarks = [row.task_1_class_test, row.task_2_individual_test, row.task_3_group_work, row.task_4_project_work].map(Number);
        const examMark = Number(row.exam_raw_mark);
        if (!taskMarks.every((mark: number) => Number.isFinite(mark) && mark >= 0 && mark <= 15) || !Number.isFinite(examMark) || examMark < 0 || examMark > 100) continue;
        const sba = taskMarks.reduce((sum: number, mark: number) => sum + mark, 0) / 60 * 50;
        const exam = examMark / 100 * 50;
        const finalScore = Math.round((sba + exam) * 100) / 100;
        scoreById.set(row.id, finalScore);
        const groupKey = row.academic_term_id + "|" + row.class_subject_id;
        if (!rankGroups.has(groupKey)) rankGroups.set(groupKey, []);
        rankGroups.get(groupKey)!.push({ id: row.id, score: finalScore });
      }
      const rankById = new Map<string, number>();
      for (const group of rankGroups.values()) {
        group.sort((a, b) => b.score - a.score);
        let lastScore: number | null = null;
        let rank = 0;
        group.forEach((item, index) => {
          if (lastScore === null || item.score !== lastScore) rank = index + 1;
          rankById.set(item.id, rank);
          lastScore = item.score;
        });
      }
      const results = (selectedResults || []).flatMap((row: any) => {
        const child = childById.get(row.student_id);
        const classSubject = classSubjectById.get(row.class_subject_id);
        const term = termById.get(row.academic_term_id);
        const finalScore = scoreById.get(row.id);
        if (!child || !classSubject || !term || finalScore === undefined) return [];
        const grade = finalScore >= 80 ? "A" : finalScore >= 70 ? "B" : finalScore >= 60 ? "C" : finalScore >= 50 ? "D" : finalScore >= 40 ? "E" : "F";
        const computedRemark = finalScore >= 80 ? "Excellent" : finalScore >= 70 ? "Exceeds Expectations" : finalScore >= 60 ? "Very Good" : finalScore >= 50 ? "Good" : finalScore >= 40 ? "Satisfactory" : "Needs Improvement";
        const sbaRaw = [row.task_1_class_test, row.task_2_individual_test, row.task_3_group_work, row.task_4_project_work].reduce((sum: number, mark: unknown) => sum + Number(mark), 0);
        return [{
          student_id: row.student_id,
          student_name: child.full_name,
          admission_number: child.admission_number,
          class_name: classNameById.get(classSubject.class_id) || child.class_name || "Class",
          academic_year: term.academic_year,
          term_name: term.term_name,
          subject_name: subjectNameById.get(classSubject.subject_id) || "Subject",
          task_1_class_test: Number(row.task_1_class_test),
          task_2_individual_test: Number(row.task_2_individual_test),
          task_3_group_work: Number(row.task_3_group_work),
          task_4_project_work: Number(row.task_4_project_work),
          sba_raw: Math.round(sbaRaw * 100) / 100,
          sba_score: Math.round((sbaRaw / 60 * 50) * 100) / 100,
          exam_score: Math.round((Number(row.exam_raw_mark) / 2) * 100) / 100,
          final_score: finalScore,
          grade,
          subject_remark: String(row.subject_remark_override || "").trim() || computedRemark,
          teacher_comment: row.teacher_comment || "",
          subject_position: rankById.get(row.id) || null,
          published_at: row.published_at,
        }];
      });
      results.sort((a: any, b: any) => String(b.published_at).localeCompare(String(a.published_at)) || String(a.student_name).localeCompare(String(b.student_name)) || String(a.subject_name).localeCompare(String(b.subject_name)));
      return respond(req, 200, { results });
    }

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
      const packs = await db("assessment_packs?select=id,status,class_subject_id,academic_term_id,title,opens_at,closes_at&id=eq." + eq(assessmentId) + "&limit=1");
      const pack = packs?.[0];
      if (!pack || !isAssessmentCodeIssuable(pack.status, pack.opens_at, pack.closes_at, now)) {
        return respond(req, 409, { error: "Schedule and approve the assessment before issuing pupil access codes." });
      }
      const packQuestions = await db("assessment_questions?select=id,question_type&assessment_id=eq." + eq(assessmentId));
      if (!packQuestions?.length) return respond(req, 409, { error: "Add questions to this assessment before issuing pupil access codes." });
      if (packQuestions.some((question: any) => question.question_type === "image_based")) {
        return respond(req, 409, { error: "This assessment contains image questions. Use the printable paper assessment instead; no pupil access codes were issued." });
      }
      const subjects = await db("class_subjects?select=id,class_id&id=eq." + eq(pack.class_subject_id) + "&limit=1");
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
      // Generate every new code before making one atomic database call. The RPC
      // revokes previous codes and inserts this complete replacement set together.
      const issued: Array<{ student_id: string; pupil: string; access_code: string }> = [];
      const codeRows: Array<{ student_id: string; code_hash: string }> = [];
      for (const student of students) {
        const code = randomHex(8).toUpperCase();
        codeRows.push({ student_id: student.id, code_hash: await sha256(code) });
        issued.push({ student_id: student.id, pupil: student.full_name, access_code: code });
      }
      const issuance = await fetch(url + "/rest/v1/rpc/issue_assessment_access_codes", {
        method: "POST", headers,
        body: JSON.stringify({
          p_assessment_id: assessmentId,
          p_created_by: user.id,
          p_codes: codeRows,
        }),
      });
      if (!issuance.ok) {
        const raw = await issuance.text();
        console.error("Atomic assessment code issuance failed", issuance.status, raw.slice(0, 500));
        return respond(req, 409, { error: "Access codes were not replaced. The existing valid codes remain unchanged; please retry." });
      }
      return respond(req, 200, { assessment: pack.title, count: issued.length, codes: issued, warning: "Show or print these codes securely. They are displayed once and are not stored in readable form." });
    }


    if (mode === "record_paper_marks") {
      const auth = req.headers.get("Authorization") || "";
      if (!auth.startsWith("Bearer ")) return respond(req, 401, { error: "Please sign in as an ABLA staff member." });
      const userResponse = await fetch(url + "/auth/v1/user", { headers: { apikey: anon, Authorization: auth } });
      if (!userResponse.ok) return respond(req, 401, { error: "Your staff session is invalid or has expired." });
      const user = await userResponse.json();
      const profiles = await db("staff_profiles?select=id,role,is_active&user_id=eq." + eq(user.id) + "&limit=1");
      const profile = profiles?.[0];
      if (!profile?.is_active || !["proprietor", "administrator", "teacher"].includes(profile.role)) return respond(req, 403, { error: "An active teacher or school leader account is required." });

      const assessmentId = String(body?.assessment_id || "");
      const studentId = String(body?.student_id || "");
      const marks = body?.marks;
      const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
      if (!uuid.test(assessmentId) || !uuid.test(studentId) || !Array.isArray(marks) || marks.length < 1 || marks.length > 150) {
        return respond(req, 400, { error: "Choose a valid assessment and pupil, then enter every question mark." });
      }
      const packs = await db("assessment_packs?select=id,class_subject_id,academic_term_id,status&id=eq." + eq(assessmentId) + "&limit=1");
      const pack = packs?.[0];
      const terms = pack ? await db("academic_terms?select=academic_year&id=eq." + eq(pack.academic_term_id) + "&limit=1") : [];
      if (!pack || !terms?.[0] || !["approved", "scheduled", "open", "closed", "completed"].includes(pack.status)) {
        return respond(req, 409, { error: "Only an approved assessment can receive paper marks." });
      }
      if (profile.role === "teacher") {
        const assignments = await db("academic_subject_teacher_assignments?select=id&class_subject_id=eq." + eq(pack.class_subject_id) + "&academic_year=eq." + eq(terms[0].academic_year) + "&staff_profile_id=eq." + eq(profile.id) + "&is_active=eq.true&limit=1");
        if (!assignments?.length) return respond(req, 403, { error: "You are not assigned to this assessment class and subject." });
      }
      for (const item of marks) {
        if (!item || !uuid.test(String(item.question_id || "")) ||
            typeof item.marks_awarded !== "number" || !Number.isFinite(item.marks_awarded) ||
            item.marks_awarded < 0 || item.marks_awarded > 100 ||
            item.feedback !== undefined && (typeof item.feedback !== "string" || item.feedback.length > 2000)) {
          return respond(req, 400, { error: "One or more question marks or feedback entries are invalid." });
        }
      }
      const result = await fetch(url + "/rest/v1/rpc/create_paper_assessment_attempt", {
        method: "POST", headers,
        body: JSON.stringify({
          p_assessment_id: assessmentId,
          p_student_id: studentId,
          p_marks: marks,
          p_marked_by: user.id,
        }),
      });
      const raw = await result.text();
      let data: any = null;
      try { data = raw ? JSON.parse(raw) : null; } catch { data = null; }
      if (!result.ok) {
        const conflict = /cannot be mixed|already exists|outside this assessment|exceeds the maximum|active in the assessment class/i.test(raw);
        return respond(req, conflict ? 409 : 400, { error: conflict ? "This pupil already has a conflicting assessment source or one of the marks is not valid." : "Paper marks could not be saved. Check that every question has a valid mark." });
      }
      return respond(req, 200, data || { success: true });
    }

    if (mode === "mark_answer" || mode === "release_result") {
      const auth = req.headers.get("Authorization") || "";
      if (!auth.startsWith("Bearer ")) return respond(req, 401, { error: "Please sign in as an ABLA staff member." });
      const userResponse = await fetch(url + "/auth/v1/user", { headers: { apikey: anon, Authorization: auth } });
      if (!userResponse.ok) return respond(req, 401, { error: "Your staff session is invalid or has expired." });
      const user = await userResponse.json();
      const profiles = await db("staff_profiles?select=id,role,is_active&user_id=eq." + eq(user.id) + "&limit=1");
      const profile = profiles?.[0];
      if (!profile?.is_active || !["proprietor", "administrator", "teacher"].includes(profile.role)) return respond(req, 403, { error: "An active teacher or school leader account is required." });
      const attemptId = String(body?.attempt_id || "");
      if (!/^[0-9a-f-]{36}$/i.test(attemptId)) return respond(req, 400, { error: "Choose a valid pupil assessment attempt." });
      const attemptRows = await db("student_assessment_attempts?select=id,assessment_id,status,marking_status& id=eq.".replace("& ", "&") + eq(attemptId) + "&limit=1");
      const attempt = attemptRows?.[0];
      if (!attempt || !["submitted", "auto_submitted"].includes(attempt.status)) return respond(req, 409, { error: "Only submitted attempts can be marked or released." });
      const packs = await db("assessment_packs?select=id,class_subject_id,academic_term_id&id=eq." + eq(attempt.assessment_id) + "&limit=1");
      const pack = packs?.[0];
      const terms = pack ? await db("academic_terms?select=academic_year&id=eq." + eq(pack.academic_term_id) + "&limit=1") : [];
      if (!pack || !terms?.[0]) return respond(req, 409, { error: "The assessment teaching assignment could not be verified." });
      if (profile.role === "teacher") {
        const assignments = await db("academic_subject_teacher_assignments?select=id&class_subject_id=eq." + eq(pack.class_subject_id) + "&academic_year=eq." + eq(terms[0].academic_year) + "&staff_profile_id=eq." + eq(profile.id) + "&is_active=eq.true&limit=1");
        if (!assignments?.length) return respond(req, 403, { error: "You are not assigned to this assessment class and subject." });
      }
      const rpc = mode === "mark_answer" ? "record_student_assessment_mark" : "release_student_assessment_result";
      if (mode === "release_result" && !["proprietor", "administrator"].includes(profile.role)) return respond(req, 403, { error: "Only school leadership can release official assessment results." });
      const rpcArgs = mode === "mark_answer" ? {
        p_attempt_id: attemptId,
        p_question_id: String(body?.question_id || ""),
        p_marks_awarded: Number(body?.marks_awarded),
        p_feedback: String(body?.feedback || "").slice(0, 2000),
        p_marked_by: user.id,
      } : { p_attempt_id: attemptId, p_released_by: user.id };
      if (mode === "mark_answer" && (!/^[0-9a-f-]{36}$/i.test(String(rpcArgs.p_question_id || "")) || !Number.isFinite(Number(rpcArgs.p_marks_awarded)))) return respond(req, 400, { error: "Enter a valid question and mark." });
      const result = await fetch(url + "/rest/v1/rpc/" + rpc, { method: "POST", headers, body: JSON.stringify(rpcArgs) });
      const raw = await result.text();
      let data: any = null;
      try { data = raw ? JSON.parse(raw) : null; } catch { data = null; }
      if (!result.ok) return respond(req, 409, { error: mode === "mark_answer" ? "The mark could not be saved. Check the question maximum and submission status." : "The result cannot be released until all questions are marked." });
      return respond(req, 200, data || { success: true });
    }

    if (mode === "redeem_code") {
      const code = normalizeAssessmentAccessCode(body?.access_code);
      if (!code) return respond(req, 401, { error: "The access code is invalid or has expired." });
      const rateLimitKeys = [
        { fingerprintHash: await fingerprint(req, service, "shared-network"), maximum: 200 },
        { fingerprintHash: await fingerprint(req, service, "code:" + code), maximum: 12 },
      ];
      for (const rateLimit of rateLimitKeys) {
        const allowed = await db("rpc/consume_assessment_rate_limit", "POST", {
          p_fingerprint_hash: rateLimit.fingerprintHash,
          p_maximum: rateLimit.maximum,
          p_now: now.toISOString(),
        });
        if (allowed !== true) return respond(req, 429, { error: "Too many attempts. Wait 15 minutes before trying again." });
      }
      const codeHash = await sha256(code);
      const codes = await db("assessment_student_access_codes?select=assessment_id&code_hash=eq." + eq(codeHash) + "&revoked_at=is.null&expires_at=gt." + eq(now.toISOString()) + "&limit=1");
      const assessmentId = codes?.[0]?.assessment_id;
      if (!assessmentId) return respond(req, 401, { error: "The access code is invalid or has expired." });
      const packs = await db("assessment_packs?select=id,title,status,duration_minutes,opens_at,closes_at,randomize_questions&id=eq." + eq(assessmentId) + "&limit=1");
      const pack = packs?.[0];
      if (!pack || !isAssessmentWindowOpen(pack.status, pack.opens_at, pack.closes_at, now)) {
        return respond(req, 409, { error: "This assessment is not currently open." });
      }
      const questions = await db("assessment_questions?select=id&assessment_id=eq." + eq(pack.id) + "&order=sort_order.asc,question_number.asc");
      if (!questions?.length) return respond(req, 409, { error: "This assessment has no questions yet. Please contact your teacher." });
      const questionDetails = await db("assessment_questions?select=question_type&assessment_id=eq." + eq(pack.id));
      if ((questionDetails || []).some((q: any) => q.question_type === "image_based")) return respond(req, 409, { error: "This assessment contains image questions that are not yet enabled for online testing. Please ask your teacher for the paper version." });
      const questionOrder = pack.randomize_questions ? shuffled(questions.map((q: any) => q.id)) : questions.map((q: any) => q.id);
      const sessionToken = randomHex(32);
      const claimed = await fetch(url + "/rest/v1/rpc/claim_student_assessment_attempt", {
        method: "POST",
        headers,
        body: JSON.stringify({
          p_code_hash: codeHash,
          p_session_token_hash: await sha256(sessionToken),
          p_question_order: questionOrder,
        }),
      });
      const claimText = await claimed.text();
      let claim: any = null;
      try { claim = claimText ? JSON.parse(claimText) : null; } catch { claim = null; }
      if (!claimed.ok || !claim?.attempt_id) {
        return respond(req, 409, { error: "The access code could not be used. It may have expired or already been used." });
      }
      return respond(req, 200, {
        session_token: sessionToken,
        attempt_id: claim.attempt_id,
        pupil: "Pupil",
        assessment: claim.assessment_title || pack.title,
        expires_at: claim.expires_at,
      });
    }

    const sessionToken = String(body?.session_token || "");
    if (!isValidAssessmentSessionToken(sessionToken)) return respond(req, 401, { error: "Your assessment session is invalid. Enter your access code again." });
    const tokenHash = await sha256(sessionToken);
    const attempts = await db("student_assessment_attempts?select=id,assessment_id,student_id,status,expires_at,question_order,awarded_marks,total_marks,marking_status,released_at,submitted_at&session_token_hash=eq." + eq(tokenHash) + "&limit=1");
    const attempt = attempts?.[0];
    if (!attempt) return respond(req, 401, { error: "This assessment session is invalid." });
    if (mode === "get_result") {
      if (!["submitted", "auto_submitted"].includes(attempt.status)) {
        return respond(req, 409, { error: "Submit the assessment before checking its result." });
      }
      if (attempt.marking_status !== "released" || !attempt.released_at) {
        return respond(req, 200, { released: false, message: "Your result has not been released yet. Please check again later." });
      }
      const [packs, questions, answers] = await Promise.all([
        db("assessment_packs?select=title&id=eq." + eq(attempt.assessment_id) + "&limit=1"),
        db("assessment_questions?select=id,question_number,question_text,question_type,marks&assessment_id=eq." + eq(attempt.assessment_id) + "&order=question_number.asc"),
        db("student_assessment_answers?select=question_id,answer,marks_awarded,teacher_feedback&attempt_id=eq." + eq(attempt.id)),
      ]);
      const answerByQuestion = new Map<string, any>((answers || []).map((a: any) => [a.question_id, a] as [string, any]));
      const questionResults = (questions || []).map((question: any) => {
        const answer = answerByQuestion.get(question.id);
        return {
          question_number: question.question_number,
          question_text: question.question_text,
          question_type: question.question_type,
          maximum_marks: Number(question.marks) || 0,
          marks_awarded: answer?.marks_awarded === null || answer?.marks_awarded === undefined ? null : Number(answer.marks_awarded),
          pupil_answer: answer?.answer ?? null,
          teacher_feedback: answer?.teacher_feedback || null,
        };
      });
      const total = Number(attempt.total_marks) || 0;
      const awarded = Number(attempt.awarded_marks) || 0;
      return respond(req, 200, {
        released: true,
        assessment: packs?.[0]?.title || "Assessment",
        awarded_marks: awarded,
        total_marks: total,
        percentage: total > 0 ? Math.round(awarded / total * 10000) / 100 : 0,
        released_at: attempt.released_at,
        questions: questionResults,
      });
    }

    if (attempt.status !== "in_progress") {
      if (["submitted", "auto_submitted"].includes(attempt.status) && ["load_test", "submit_test"].includes(mode)) {
        return respond(req, 200, { submitted: true, auto_submitted: attempt.status === "auto_submitted", message: "Your saved answers have already been submitted." });
      }
      return respond(req, 409, { error: "This assessment attempt is no longer active." });
    }
    if (new Date(attempt.expires_at) <= now) {
      const timedQuestions = await db("assessment_questions?select=id,question_type,correct_answer,marks&assessment_id=eq." + eq(attempt.assessment_id));
      const timedAnswers = await db("student_assessment_answers?select=id,question_id,answer&attempt_id=eq." + eq(attempt.id));
      const timedByQuestion = new Map<string, any>((timedAnswers || []).map((a: any) => [a.question_id, a] as [string, any]));
      let timedScore = 0, timedTotal = 0, timedNeedsTeacher = false;
      for (const question of timedQuestions || []) {
        timedTotal += Number(question.marks) || 0;
        const answerRow = timedByQuestion.get(question.id);
        if (["multiple_choice", "true_false"].includes(question.question_type) && question.correct_answer !== null && question.correct_answer !== undefined) {
          const awarded = scoreObjectiveAnswer(question.correct_answer, answerRow?.answer ?? null, Number(question.marks));
          timedScore += awarded;
          if (answerRow) await db("student_assessment_answers?id=eq." + eq(answerRow.id), "PATCH", { marks_awarded: awarded }, "return=minimal");
          else await db("student_assessment_answers?on_conflict=attempt_id,question_id", "POST", { attempt_id: attempt.id, question_id: question.id, answer: null, marks_awarded: 0 }, "resolution=merge-duplicates,return=minimal");
        } else {
          timedNeedsTeacher = true;
          if (!answerRow) await db("student_assessment_answers?on_conflict=attempt_id,question_id", "POST", { attempt_id: attempt.id, question_id: question.id, answer: null }, "resolution=merge-duplicates,return=minimal");
        }
      }
      await db("student_assessment_attempts?id=eq." + eq(attempt.id), "PATCH", {
        status: "auto_submitted", submitted_at: now.toISOString(), auto_score: timedScore,
        awarded_marks: timedScore, total_marks: timedTotal,
        marking_status: timedNeedsTeacher ? "awaiting_teacher" : "marked",
      }, "return=minimal");
      if (mode === "submit_test" || mode === "load_test") return respond(req, 200, { submitted: true, auto_submitted: true, message: "Time ended. Your saved answers have been submitted." });
      return respond(req, 409, { error: "Time is up. Your saved answers have been submitted." });
    }

    if (mode === "load_test") {
      const ids = Array.isArray(attempt.question_order) ? attempt.question_order : [];
      if (!ids.length) return respond(req, 409, { error: "No questions are available for this attempt." });
      const questions = await db("assessment_questions?select=id,question_number,question_type,question_text,options,marks,sort_order&assessment_id=eq." + eq(attempt.assessment_id) + "&order=sort_order.asc,question_number.asc");
      const packs = await db("assessment_packs?select=title&id=eq." + eq(attempt.assessment_id) + "&limit=1");
      const byId = new Map((questions || []).map((q: any) => [q.id, q]));
      const ordered = ids.map((id: string) => byId.get(id)).filter(Boolean);
      const answers = await db("student_assessment_answers?select=question_id,answer,saved_at&attempt_id=eq." + eq(attempt.id));
      return respond(req, 200, { questions: ordered, answers: answers || [], expires_at: attempt.expires_at, assessment: packs?.[0]?.title || "Assessment" });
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
      const answerByQuestion = new Map<string, any>((answers || []).map((a: any) => [a.question_id, a] as [string, any]));
      let autoScore = 0;
      let totalMarks = 0;
      let needsTeacher = false;
      for (const question of questions || []) {
        totalMarks += Number(question.marks) || 0;
        const answerRow = answerByQuestion.get(question.id);
        if (["multiple_choice", "true_false"].includes(question.question_type) && question.correct_answer !== null && question.correct_answer !== undefined) {
          const awarded = scoreObjectiveAnswer(question.correct_answer, answerRow?.answer ?? null, Number(question.marks));
          autoScore += awarded;
          if (answerRow) await db("student_assessment_answers?id=eq." + eq(answerRow.id), "PATCH", { marks_awarded: awarded }, "return=minimal");
          else await db("student_assessment_answers?on_conflict=attempt_id,question_id", "POST", { attempt_id: attempt.id, question_id: question.id, answer: null, marks_awarded: 0 }, "resolution=merge-duplicates,return=minimal");
        } else {
          needsTeacher = true;
          if (!answerRow) await db("student_assessment_answers?on_conflict=attempt_id,question_id", "POST", { attempt_id: attempt.id, question_id: question.id, answer: null }, "resolution=merge-duplicates,return=minimal");
        }
      }
      await db("student_assessment_attempts?id=eq." + eq(attempt.id), "PATCH", {
        status: "submitted", submitted_at: now.toISOString(), auto_score: autoScore, awarded_marks: autoScore,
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
