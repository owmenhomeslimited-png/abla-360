export type ParentAssessmentResultInput = {
  children: any[];
  selectedResults: any[];
  allPublished: any[];
  classSubjects: any[];
  terms: any[];
  classes: any[];
  subjects: any[];
};

const uuidPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const isTestLabel = (value: unknown) => /\b(test|demo|sample)\b/i.test(String(value ?? ""));

function scoreRow(row: any): number | null {
  const rawTasks = [row.task_1_class_test, row.task_2_individual_test, row.task_3_group_work, row.task_4_project_work];
  if (rawTasks.some((value) => value === null || value === undefined || String(value).trim() === "")) return null;
  if (row.exam_raw_mark === null || row.exam_raw_mark === undefined || String(row.exam_raw_mark).trim() === "") return null;
  const tasks = rawTasks.map(Number);
  const exam = Number(row.exam_raw_mark);
  if (!tasks.every((mark) => Number.isFinite(mark) && mark >= 0 && mark <= 15) || !Number.isFinite(exam) || exam < 0 || exam > 100) return null;
  return Math.round((tasks.reduce((sum, mark) => sum + mark, 0) / 60 * 50 + exam / 2) * 100) / 100;
}

/** Build parent-visible results only from verified linked children; classmates are used solely for ranking. */
export function buildParentAssessmentResults(input: ParentAssessmentResultInput): any[] {
  const children = (Array.isArray(input.children) ? input.children : []).filter((child) =>
    child?.student_id && uuidPattern.test(String(child.student_id)) &&
    !isTestLabel(child.admission_number) && !isTestLabel(child.full_name)
  );
  const childById = new Map<string, any>(children.map((child) => [String(child.student_id), child]));
  const selectedResults = (Array.isArray(input.selectedResults) ? input.selectedResults : []).filter((row) =>
    childById.has(String(row.student_id)) && row.published_at
  );
  const scoreById = new Map<string, number>();
  const rankGroups = new Map<string, Array<{ id: string; score: number }>>();
  for (const row of Array.isArray(input.allPublished) ? input.allPublished : []) {
    if (!row.published_at) continue;
    const score = scoreRow(row);
    if (score === null) continue;
    scoreById.set(String(row.id), score);
    const groupKey = String(row.academic_term_id) + "|" + String(row.class_subject_id);
    if (!rankGroups.has(groupKey)) rankGroups.set(groupKey, []);
    rankGroups.get(groupKey)!.push({ id: String(row.id), score });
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
  const classSubjectById = new Map<string, any>((input.classSubjects || []).map((row) => [String(row.id), row]));
  const classNameById = new Map<string, string>((input.classes || []).map((row) => [String(row.id), String(row.class_name || "")]));
  const subjectNameById = new Map<string, string>((input.subjects || []).map((row) => [String(row.id), String(row.subject_name || "")]));
  const termById = new Map<string, any>((input.terms || []).map((row) => [String(row.id), row]));

  const results = selectedResults.flatMap((row) => {
    const child = childById.get(String(row.student_id));
    const classSubject = classSubjectById.get(String(row.class_subject_id));
    const term = termById.get(String(row.academic_term_id));
    const finalScore = scoreById.get(String(row.id));
    if (!child || !classSubject || !term || finalScore === undefined) return [];
    const taskMarks = [row.task_1_class_test, row.task_2_individual_test, row.task_3_group_work, row.task_4_project_work].map(Number);
    const examMark = Number(row.exam_raw_mark);
    const sbaRaw = taskMarks.reduce((sum, mark) => sum + mark, 0);
    const grade = finalScore >= 80 ? "A" : finalScore >= 70 ? "B" : finalScore >= 60 ? "C" : finalScore >= 50 ? "D" : finalScore >= 40 ? "E" : "F";
    const computedRemark = finalScore >= 80 ? "Excellent" : finalScore >= 70 ? "Exceeds Expectations" : finalScore >= 60 ? "Very Good" : finalScore >= 50 ? "Good" : finalScore >= 40 ? "Satisfactory" : "Needs Improvement";
    return [{
      student_id: row.student_id,
      student_name: child.full_name,
      admission_number: child.admission_number,
      class_name: classNameById.get(String(classSubject.class_id)) || child.class_name || "Class",
      academic_year: term.academic_year,
      term_name: term.term_name,
      subject_name: subjectNameById.get(String(classSubject.subject_id)) || "Subject",
      task_1_class_test: taskMarks[0],
      task_2_individual_test: taskMarks[1],
      task_3_group_work: taskMarks[2],
      task_4_project_work: taskMarks[3],
      sba_raw: Math.round(sbaRaw * 100) / 100,
      sba_score: Math.round((sbaRaw / 60 * 50) * 100) / 100,
      exam_score: Math.round((examMark / 2) * 100) / 100,
      final_score: finalScore,
      grade,
      subject_remark: String(row.subject_remark_override || "").trim() || computedRemark,
      teacher_comment: row.teacher_comment || "",
      subject_position: rankById.get(String(row.id)) || null,
      published_at: row.published_at,
    }];
  });
  return results.sort((a, b) =>
    String(b.published_at).localeCompare(String(a.published_at)) ||
    String(a.student_name).localeCompare(String(b.student_name)) ||
    String(a.subject_name).localeCompare(String(b.subject_name))
  );
}
