import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const html = readFileSync(new URL('../ABLA_360_Teaching_Assessment_SBA_Centre.html', import.meta.url), 'utf8');
const pupilHtml = readFileSync(new URL('../ABLA_360_Pupil_Assessment_Portal.html', import.meta.url), 'utf8');
const parentHtml = readFileSync(new URL('../ABLA_360_Parent_Portal.html', import.meta.url), 'utf8');
const migration = readFileSync(new URL('../supabase/migrations/20261229100000_create_teaching_assessment_sba_foundation.sql', import.meta.url), 'utf8');
const pupilMigration = readFileSync(new URL('../supabase/migrations/20261229110000_student_online_assessment_attempts.sql', import.meta.url), 'utf8');
const markingMigration = readFileSync(new URL('../supabase/migrations/20261229120000_assessment_marking_and_result_release.sql', import.meta.url), 'utf8');
const rateLimitMigration = readFileSync(new URL('../supabase/migrations/20261229130000_atomic_assessment_rate_limits.sql', import.meta.url), 'utf8');
const paperMigration = readFileSync(new URL('../supabase/migrations/20261229140000_paper_assessment_attempts.sql', import.meta.url), 'utf8');
const atomicCodeMigration = readFileSync(new URL('../supabase/migrations/20261229150000_atomic_assessment_access_code_issuance.sql', import.meta.url), 'utf8');
const lifecycleSql = readFileSync(new URL('./student-online-assessment-security.sql', import.meta.url), 'utf8');
const pupilEdge = readFileSync(new URL('../supabase/functions/student-assessment/index.ts', import.meta.url), 'utf8');
const assessmentSecurity = readFileSync(new URL('../supabase/functions/_shared/assessment-security.ts', import.meta.url), 'utf8');

test('assessment centre inline JavaScript parses', () => {
  const scripts = [...html.matchAll(/<script(?:\s[^>]*)?>([\s\S]*?)<\/script>/gi)]
    .map(match => match[1]).filter(source => source.trim());
  assert.ok(scripts.length > 0, 'expected inline application script');
  scripts.forEach((source, index) => assert.doesNotThrow(
    () => new vm.Script(source, { filename: 'assessment-centre-' + index + '.js' })
  ));
});

test('assessment centre records lesson delivery explicitly', () => {
  for (const value of ['taught', 'partially_taught', 'postponed', 'not_taught']) {
    assert.ok(html.includes(value), 'missing delivery state: ' + value);
  }
  assert.ok(html.includes('Confirm lesson delivery'));
  assert.ok(html.includes('A saved or approved plan alone is not proof of delivery'));
});

test('ChatGPT import validates and links each question to taught lessons', () => {
  assert.ok(html.includes('academicYear'));
  assert.ok(html.includes('lessonTopics'));
  assert.ok(html.includes('data-link-question'));
  assert.ok(html.includes('create_assessment_pack_from_chatgpt'));
  assert.ok(html.includes('cannot exceed'));
  assert.equal((html.match(/\$\('previewPack'\)\.addEventListener/g) || []).length, 1);
});

test('staff assessment UI uses protected records without exposing service secrets', () => {
  assert.ok(html.includes('student_assessment_attempts'));
  assert.ok(!html.includes('service_role'));
  assert.ok(!html.includes('OPENAI_API_KEY'));
});

test('database migration rejects missing taught-lesson links and protects linked coverage', () => {
  assert.ok(migration.includes("coalesce(jsonb_typeof(v_question->'lesson_delivery_ids'),'') <> 'array'"));
  assert.ok(migration.includes('before update of delivery_status, lesson_plan_id on public.lesson_delivery_records'));
  assert.ok(migration.includes('new.lesson_plan_id is distinct from old.lesson_plan_id'));
  assert.ok(migration.includes('security invoker'));
  assert.ok(migration.includes('and t.is_current and t.is_active'), 'assessment import must be restricted to the current active term');
  assert.ok(migration.includes('revoke all on function public.create_assessment_pack_from_chatgpt(jsonb) from public, anon'));
  assert.ok(migration.includes('revoke all on function abla_private.guard_assessment_lesson_delivery() from public, anon, authenticated'));
});


test('assessment migration has balanced PL/pgSQL dollar-quote delimiters', () => {
  const delimiters = migration.match(/\$\$/g) || [];
  assert.equal(delimiters.length % 2, 0, 'expected paired $$ function-body delimiters');
  assert.ok(delimiters.length >= 2, 'expected at least one function body');
  assert.ok(migration.includes('abla_private.guard_assessment_lesson_delivery()'));
  assert.ok(migration.includes('create trigger lesson_delivery_assessment_coverage_guard'));
});


test('pupil assessment data is protected behind the Edge Function', () => {
  for (const table of ['assessment_student_access_codes', 'student_assessment_attempts', 'student_assessment_answers', 'assessment_portal_rate_limits']) {
    assert.ok(pupilMigration.includes('alter table public.' + table + ' enable row level security'), 'RLS missing: ' + table);
  }
  assert.ok(pupilMigration.includes('revoke all on public.assessment_student_access_codes from anon, authenticated'));
  assert.ok(pupilMigration.includes('revoke all on public.assessment_portal_rate_limits from anon, authenticated'));
  assert.ok(pupilMigration.includes('claim_student_assessment_attempt'));
  assert.ok(pupilMigration.includes("auth.jwt()->>'role'") && pupilMigration.includes("'service_role'"));
  assert.ok(pupilMigration.includes('for update;'), 'student row must be locked while enforcing attempt limits');
});

test('pupil assessment Edge Function never sends answer keys to the pupil', () => {
  assert.ok(pupilEdge.includes('mode === "redeem_code"'));
  assert.ok(pupilEdge.includes('mode === "load_test"'));
  assert.ok(pupilEdge.includes('mode === "save_answer"'));
  assert.ok(pupilEdge.includes('mode === "submit_test"'));
  assert.ok(pupilEdge.includes('claim_student_assessment_attempt'));
  assert.ok(pupilEdge.includes('Cache-Control'));
  assert.ok(pupilEdge.includes('rpc/consume_assessment_rate_limit'));
  assert.ok(pupilEdge.includes('question_text,options,marks,sort_order'));
  assert.ok(!pupilEdge.includes('question_text,options,correct_answer'));
  assert.ok(pupilEdge.includes('session_token_hash'));
});


test('pupil assessment portal JavaScript parses and supports session recovery', () => {
  const scripts = [...pupilHtml.matchAll(/<script(?:\s[^>]*)?>([\s\S]*?)<\/script>/gi)]
    .map(match => match[1]).filter(source => source.trim());
  assert.ok(scripts.length > 0);
  scripts.forEach((source, index) => assert.doesNotThrow(
    () => new vm.Script(source, { filename: 'pupil-assessment-' + index + '.js' })
  ));
  assert.ok(pupilHtml.includes('sessionStorage'));
  assert.ok(pupilHtml.toLowerCase().includes('answers save automatically'));
  assert.ok(pupilHtml.includes('Your teacher will review and release your result'));
});

test('staff can schedule approved packs and issue pupil access codes', () => {
  assert.ok(html.includes('function schedulePack'));
  assert.ok(html.includes('function issuePupilCodes'));
  assert.ok(html.includes('data-issue-codes'));
  assert.ok(html.includes('student-assessment'));
  assert.ok(html.includes('max_attempts'));
  assert.ok(html.includes('opens_at'));
});

test('configured online attempts reuse a valid code and code reissue is atomic', () => {
  const claimStart=pupilMigration.indexOf('create or replace function public.claim_student_assessment_attempt');
  const claimEnd=pupilMigration.indexOf('$;',claimStart);
  assert.ok(claimStart>=0&&claimEnd>claimStart);
  const claim=pupilMigration.slice(claimStart,claimEnd);
  assert.ok(claim.includes('and revoked_at is null'));
  assert.ok(!claim.includes('and used_at is null'));
  assert.ok(claim.includes('v_attempt_number > v_pack.max_attempts'));
  assert.ok(claim.includes('for update'));
  const issueStart=pupilEdge.indexOf('if (mode === "issue_codes")');
  const issueEnd=pupilEdge.indexOf('if (mode === "record_paper_marks")',issueStart);
  assert.ok(issueStart>=0&&issueEnd>issueStart);
  const issue=pupilEdge.slice(issueStart,issueEnd);
  assert.ok(issue.includes('/rpc/issue_assessment_access_codes'));
  assert.ok(!issue.includes('"PATCH"'));
  assert.ok(!issue.includes('assessment_student_access_codes?assessment_id='));
  assert.ok(pupilEdge.includes('&revoked_at=is.null&expires_at=gt.'));
  assert.ok(atomicCodeMigration.includes('for update'));
  assert.ok(atomicCodeMigration.includes('set revoked_at=now()'));
  assert.ok(atomicCodeMigration.includes('revoke all on function public.issue_assessment_access_codes'));
  assert.ok(atomicCodeMigration.includes('grant execute on function public.issue_assessment_access_codes'));
});


test('SBA task and examination maximums match ABLA grading structure', () => {
  assert.ok(html.includes('examination:50'));
  assert.ok(migration.includes("when 'examination' then 50"));
  for (const task of ['class_test:15','individual_test:15','group_work:15','project_work:15']) {
    assert.ok(html.includes(task), 'missing SBA task cap ' + task);
  }
});


test('teacher marking and result release are audited and permission-gated', () => {
  assert.ok(markingMigration.includes('assessment_marking_events'));
  assert.ok(markingMigration.includes('assessment_result_release_events'));
  assert.ok(markingMigration.includes('record_student_assessment_mark'));
  assert.ok(markingMigration.includes('release_student_assessment_result'));
  assert.ok(markingMigration.includes("v_attempt.marking_status='released'"));
  assert.ok(markingMigration.includes("grant execute on function public.record_student_assessment_mark"));
  assert.ok(markingMigration.includes("grant execute on function public.release_student_assessment_result"));
  assert.ok(pupilEdge.includes('mode === "mark_answer"'));
  assert.ok(pupilEdge.includes('mode === "release_result"'));
  assert.ok(html.includes('function markAssessment'));
  assert.ok(html.includes('data-save-mark'));
  assert.ok(html.includes('data-release-result'));
  assert.ok(html.includes("if(markValue===''){say('globalStatus','Enter a mark before saving."));
});



test('staff paper-mark entry uses the protected endpoint and supports audited corrections', () => {
  assert.ok(html.includes('data-paper-assessment'));
  assert.ok(html.includes('async function recordPaperMarks'));
  assert.ok(html.includes('mode:\'record_paper_marks\''));
  assert.ok(html.includes('delivery_mode,attempt_number'));
  assert.ok(html.includes("at.delivery_mode!=='paper'"));
  assert.ok(html.includes('Paper script'));
  assert.ok(html.includes('Save paper result'));
  assert.ok(pupilEdge.includes('mode === "record_paper_marks"'));
  assert.ok(pupilEdge.includes('academic_subject_teacher_assignments'));
});

test('paper assessment attempts use one source, validate every question mark and create audit events', () => {
  assert.ok(paperMigration.includes("delivery_mode text not null default 'online'"));
  assert.ok(paperMigration.includes('alter column access_code_id drop not null'));
  assert.ok(paperMigration.includes('alter column session_token_hash drop not null'));
  assert.ok(paperMigration.includes('student_assessment_delivery_mode_guard'));
  assert.ok(paperMigration.includes('Paper and online attempts cannot be mixed'));
  assert.ok(paperMigration.includes('A paper result already exists'));
  assert.ok(paperMigration.includes('create_paper_assessment_attempt'));
  assert.ok(paperMigration.includes('jsonb_array_length(p_marks)'));
  assert.ok(paperMigration.includes('v_component_max := case v_pack.assessment_type'));
  assert.ok(paperMigration.includes('assessment_marking_events'));
  assert.ok(paperMigration.includes("marking_status,delivery_mode"));
  assert.ok(paperMigration.includes("'marked','paper'"));
  assert.ok(paperMigration.includes("v_attempt.delivery_mode <> 'paper'"));
  assert.ok(paperMigration.includes('revoke all on function public.create_paper_assessment_attempt'));
  assert.ok(paperMigration.includes('grant execute on function public.create_paper_assessment_attempt'));
  assert.ok(pupilEdge.includes('mode === "record_paper_marks"'));
  assert.ok(pupilEdge.includes('create_paper_assessment_attempt'));
});

test('pupil access codes have 64-bit random entropy and bounded redemption attempts', () => {
  assert.ok(pupilEdge.includes('randomHex(8).toUpperCase()'));
  assert.ok(assessmentSecurity.includes('/^[0-9A-F]{16}$/'));
  assert.ok(pupilEdge.includes('normalizeAssessmentAccessCode'));
  assert.ok(pupilEdge.includes('p_maximum: rateLimit.maximum'));
  assert.ok(pupilEdge.includes('maximum: 12'));
  assert.ok(pupilEdge.includes('maximum: 200'));
  assert.ok(rateLimitMigration.includes('on conflict (fingerprint_hash) do update'));
  assert.ok(rateLimitMigration.includes('request_count + 1'));
  assert.ok(rateLimitMigration.includes('security definer'));
  assert.ok(rateLimitMigration.includes('grant execute on function public.consume_assessment_rate_limit'));
  assert.ok(!rateLimitMigration.includes('to anon, authenticated'));
  assert.ok(pupilHtml.includes('maxlength="20"'));
});


test('SBA aggregation preview only uses fully released assessment attempts', () => {
  assert.ok(html.includes('SBA aggregation & report-card preview'));
  assert.ok(html.includes('data-tab="sba"'));
  assert.ok(html.includes(".eq('marking_status','released')"));
  assert.ok(html.includes(".not('released_at','is',null)"));
  assert.ok(html.includes("assessment_packs.class_subject_id"));
  assert.ok(html.includes("assessment_packs.academic_term_id"));
  assert.ok(html.includes("if(!old||percent>old.percent)"));
});

test('SBA aggregation preserves ABLA mark scales and leaves missing evidence blank', () => {
  assert.ok(html.includes("v/100*15"));
  assert.ok(html.includes("rawSba/60*50"));
  assert.ok(html.includes("examPercent/2"));
  assert.ok(html.includes("tasks.every(v=>v!==null)"));
  assert.ok(html.includes("scaledSba===null||exam50===null?null:scaledSba+exam50"));
});

test('SBA transfer recognises an existing empty report-card row and never duplicates it', () => {
  const start=html.indexOf('async function buildSbaPreview()');
  const end=html.indexOf('async function transferSbaDraftMarks()',start);
  assert.ok(start>=0&&end>start);
  const preview=html.slice(start,end);
  assert.ok(preview.includes('const hasExisting=!!old;'));
  assert.ok(preview.includes('existingMarks:hasExisting?existingFields.map'));
  assert.ok(preview.includes('eligibleRows=rows.filter(x=>x.final!==null&&!x.existingMarks)'));
});

test('SBA preview is read-only and reports existing official marks without overwriting', () => {
  const start=html.indexOf('async function buildSbaPreview()');
  const end=html.indexOf('async function transferSbaDraftMarks()',start);
  assert.ok(start>=0&&end>start);
  const preview=html.slice(start,end);
  assert.ok(preview.includes("db.from('academic_subject_results').select("));
  assert.ok(!['.insert(','.upsert(','.update(','.delete('].some(method=>preview.includes(method)));
  assert.ok(preview.includes('Existing marks are not changed.'));
  assert.ok(html.includes('Previewing is read-only.'));
  assert.ok(html.includes('function exportSbaPreview()'));
});


test('pupils can retrieve only their own result after leadership release', () => {
  const start=pupilEdge.indexOf('if (mode === "get_result")');
  const end=pupilEdge.indexOf('if (attempt.status !== "in_progress")',start);
  assert.ok(start>=0&&end>start);
  const handler=pupilEdge.slice(start,end);
  assert.ok(handler.includes('attempt.marking_status !== "released"'));
  assert.ok(handler.includes('attempt.released_at'));
  assert.ok(handler.includes('student_assessment_answers'));
  assert.ok(handler.includes('teacher_feedback'));
  assert.ok(!handler.includes('correct_answer'));
  assert.ok(pupilHtml.includes('id="viewResultButton"'));
  assert.ok(pupilHtml.includes("api('get_result'"));
  assert.ok(pupilHtml.includes('Your result is private'));
});

test('pupil session token is retained after submission for later result checking', () => {
  const start=pupilHtml.indexOf('async function submit(auto=false)');
  const end=pupilHtml.indexOf("$('codeForm').addEventListener",start);
  assert.ok(start>=0&&end>start);
  const submit=pupilHtml.slice(start,end);
  assert.ok(!submit.includes('clearSession()'));
  assert.ok(pupilHtml.includes("sessionStorage.setItem('abla_student_assessment_session'"));
  assert.ok(pupilHtml.includes("clearSession();state.token=null"));
});


test('SBA draft transfer is leadership-only, insert-only and skips incomplete or existing records', () => {
  assert.ok(html.includes('id="transferSbaDrafts"'));
  const start=html.indexOf('async function transferSbaDraftMarks()');
  const end=html.indexOf('function exportSbaPreview()',start);
  assert.ok(start>=0&&end>start);
  const transfer=html.slice(start,end);
  assert.ok(transfer.includes("['proprietor','administrator'].includes(state.profile.role)"));
  assert.ok(transfer.includes('r.final!==null&&!r.existingMarks'));
  assert.ok(transfer.includes("db.from('academic_subject_results').insert(payload)"));
  assert.ok(!transfer.includes('.upsert('));
  assert.ok(!transfer.includes('.update('));
  assert.ok(transfer.includes("status:'draft'"));
  assert.ok(transfer.includes('Existing records will never be updated.'));
});


test('verified Parent Portal shows only leadership-published academic results', () => {
  const start=pupilEdge.indexOf('if (mode === "parent_results")');
  const end=pupilEdge.indexOf('if (mode === "issue_codes")',start);
  assert.ok(start>=0&&end>start);
  const handler=pupilEdge.slice(start,end);
  assert.ok(handler.includes('/rest/v1/rpc/parent_portal_my_children'));
  assert.ok(handler.includes('Authorization: auth'));
  assert.ok(handler.includes('status=eq.published'));
  assert.ok(handler.includes('published_at=not.is.null'));
  assert.ok(handler.includes('isTestLabel(child.admission_number)'));
  assert.ok(parentHtml.includes('id="parentResultsPanel"'));
  assert.ok(parentHtml.includes("mode:'parent_results'"));
  assert.ok(parentHtml.includes('Only results approved and published'));
  assert.ok(parentHtml.includes('parent_portal_my_children'));
});


test('guardian result response is built only from the verified linked-child result query', () => {
  const start=pupilEdge.indexOf('if (mode === "parent_results")');
  const end=pupilEdge.indexOf('if (mode === "issue_codes")',start);
  assert.ok(start>=0&&end>start);
  const handler=pupilEdge.slice(start,end);
  assert.ok(handler.includes('const childIds = [...new Set(children.map'));
  assert.ok(handler.includes('const childFilter = "(" + childIds.map(eq).join(",") + ")"'));
  assert.ok(handler.includes('published_at&student_id=in." + childFilter'));
  assert.ok(handler.includes('const results = (selectedResults || []).flatMap'));
  assert.ok(handler.includes('const child = childById.get(row.student_id)'));
  assert.ok(handler.includes('if (!child || !classSubject || !term || finalScore === undefined) return []'));
  assert.ok(handler.includes('for (const row of allPublished || [])'));
  assert.ok(!handler.includes('const results = (allPublished || []).flatMap'));
  assert.ok(handler.indexOf('parent_portal_my_children') < handler.indexOf('const childIds ='));
  assert.ok(pupilEdge.includes('const dbAll = async (path: string, pageSize = 1000)'));
  assert.ok(pupilEdge.includes('Range: `${offset}-${offset + pageSize - 1}`'));
  assert.ok(pupilEdge.includes('response.headers.get("Content-Range")'));
  assert.ok(pupilEdge.includes('const [rangePart, totalPart] = contentRange.split("/")'));
  assert.ok(pupilEdge.includes('Number(rangeEnd) + 1 >= Number(totalPart)'));
  assert.ok(pupilEdge.includes('page.length < pageSize'));
  assert.ok(handler.includes('const selectedResults = await dbAll('));
  assert.ok(handler.includes('const allPublished = await dbAll('));
  assert.ok(!handler.includes('&limit=5000'));
  assert.ok(!handler.includes('&limit=10000'));
});


test('Parent Portal academic results script parses and uses the signed-in session', () => {
  const scripts=[...parentHtml.matchAll(/<script(?:\s[^>]*)?>([\s\S]*?)<\/script>/gi)]
    .map(match=>match[1]).filter(source=>source.trim());
  assert.ok(scripts.length>0);
  scripts.forEach((source,index)=>assert.doesNotThrow(
    ()=>new vm.Script(source,{filename:'parent-portal-'+index+'.js'})
  ));
  assert.ok(parentHtml.includes("db.auth.getSession()"));
  assert.ok(parentHtml.includes("'Authorization':'Bearer '+data.session.access_token"));
});

test('staff can print pupil assessment papers and a separate teacher marking key', () => {
  assert.ok(html.includes('async function printPaperAssessment(id,includeKey=false)'));
  assert.ok(html.includes('id="printPupilPaper"'));
  assert.ok(html.includes('id="printTeacherKey"'));
  assert.ok(html.includes("printPaperAssessment(id,false)"));
  assert.ok(html.includes("printPaperAssessment(id,true)"));
  assert.ok(html.includes('CONFIDENTIAL · TEACHER USE ONLY'));
  assert.ok(html.includes('IMAGE REQUIRED: this print layout does not embed an uploaded image'));
});

test('question library reuses approved questions only as reviewed import drafts', () => {
  assert.ok(html.includes('data-tab="library"'));
  assert.ok(html.includes('id="questionLibraryList"'));
  assert.ok(html.includes(".in('status',['approved','scheduled','open','closed','completed','released','archived'])"));
  assert.ok(html.includes("function reuseLibraryQuestion(id)"));
  assert.ok(html.includes('lessonTopics:[]'));
  assert.ok(html.includes('Add to import draft'));
  assert.ok(html.includes('link current lesson delivery records'));
});

test('approved question library copies questions into reviewable import drafts only', () => {
  assert.ok(html.includes('data-tab="library"'));
  assert.ok(html.includes("assessment_questions(id,question_number,question_type,question_text,options,correct_answer,marks,marking_guide)"));
  assert.ok(html.includes(".in('status',['approved','scheduled','open','closed','completed','released','archived'])"));
  assert.ok(html.includes("function reuseLibraryQuestion(id)"));
  assert.ok(html.includes("lessonTopics:[]"));
  assert.ok(html.includes("q.question_type!=='image_based'"));
  assert.ok(html.includes('link current lesson delivery records'));
});

test('curriculum coverage report is read-only and limited to approved assessment evidence', () => {
  const start=html.indexOf('async function loadCoverageReport()');
  const end=html.indexOf('function reuseLibraryQuestion(id)',start);
  assert.ok(start>=0&&end>start);
  const report=html.slice(start,end);
  assert.ok(report.includes("assessment_question_lessons(lesson_delivery_id)"));
  assert.ok(report.includes(".eq('academic_term_id',state.term.id)"));
  assert.ok(report.includes(".in('status',['approved','scheduled','open','closed','completed','released','archived'])"));
  assert.ok(!['.insert(','.upsert(','.update(','.delete('].some(method=>report.includes(method)));
  assert.ok(report.includes('No records were changed.'));
});


test('online assessment migration is a single complete SQL unit with no duplicated fragments', () => {
  assert.equal((pupilMigration.match(/^create table if not exists public\./gm) || []).length, 4);
  assert.equal((pupilMigration.match(/^create or replace function public\.claim_student_assessment_attempt/gm) || []).length, 1);
  assert.equal((pupilMigration.match(/^revoke all on function public\.claim_student_assessment_attempt/gm) || []).length, 1);
  assert.equal(pupilMigration.split('\n').filter(line => line.trim() === '),').length, 0);
  assert.ok(pupilMigration.trimEnd().endsWith('to service_role;'));
});

test('assessment migration rehearsal covers RLS, grants and service-only functions', () => {
  const boundary = readFileSync(new URL('./assessment-migration-boundary.sql', import.meta.url), 'utf8');
  for (const name of [
    'assessment_student_access_codes','student_assessment_attempts',
    'student_assessment_answers','assessment_portal_rate_limits',
    'assessment_marking_events','assessment_result_release_events'
  ]) assert.ok(boundary.includes(name), 'missing migration boundary coverage: ' + name);
  assert.ok(boundary.includes("has_function_privilege('anon'"));
  assert.ok(boundary.includes("has_function_privilege('authenticated'"));
  assert.ok(boundary.includes("has_function_privilege('service_role'"));
  assert.ok(boundary.includes('lesson_delivery_assessment_coverage_guard'));
});


test('online assessment migration validates every stored SHA-256 hash', () => {
  for (const column of ['code_hash','session_token_hash','fingerprint_hash']) {
    assert.ok(
      pupilMigration.includes(`${column} ~ '^[0-9a-f]{64}$'`),
      'missing strict SHA-256 hex constraint for ' + column
    );
  }
});


test('pupil access codes are not issued for empty or unsupported image-based assessments', () => {
  assert.ok(pupilEdge.includes('Add questions to this assessment before issuing pupil access codes.'));
  assert.ok(pupilEdge.includes('This assessment contains image questions. Use the printable paper assessment instead; no pupil access codes were issued.'));
});


test('pupil rate limits protect shared networks and individual access codes separately', () => {
  assert.ok(pupilEdge.includes('fingerprint(req, service, "shared-network")'));
  assert.ok(pupilEdge.includes('fingerprint(req, service, "code:" + code)'));
  assert.ok(pupilEdge.includes('maximum: 200'));
  assert.ok(pupilEdge.includes('maximum: 12'));
  assert.ok(pupilEdge.includes('agent + "|" + scope'));
});


test('isolated SQL lifecycle covers submission, teacher marking, leadership release and post-release lock', () => {
  assert.ok(lifecycleSql.includes('do $mark_release_lifecycle$'));
  assert.ok(lifecycleSql.includes("set status='submitted'"));
  assert.ok(lifecycleSql.includes('record_student_assessment_mark(v_attempt,v_written,1.5'));
  assert.ok(lifecycleSql.includes('release_student_assessment_result(v_attempt,v_user)'));
  assert.ok(lifecycleSql.includes('assessment_marking_events'));
  assert.ok(lifecycleSql.includes('assessment_result_release_events'));
  assert.ok(lifecycleSql.includes('A mark was unexpectedly changed after release'));
  assert.ok(lifecycleSql.includes('$mark_release_lifecycle$;'));
});
