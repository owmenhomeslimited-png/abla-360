import { assertEquals } from "jsr:@std/assert";
import { buildParentAssessmentResults } from "../../supabase/functions/_shared/parent-assessment-results.ts";

const childA = "11111111-1111-4111-8111-111111111111";
const childB = "22222222-2222-4222-8222-222222222222";
const sampleChild = "33333333-3333-4333-8333-333333333333";
const termId = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
const classSubjectId = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";

const row = (id: string, studentId: string, tasks: number[], exam: number | null) => ({
  id,
  student_id: studentId,
  academic_term_id: termId,
  class_subject_id: classSubjectId,
  task_1_class_test: tasks[0],
  task_2_individual_test: tasks[1],
  task_3_group_work: tasks[2],
  task_4_project_work: tasks[3],
  exam_raw_mark: exam,
  subject_remark_override: null,
  teacher_comment: "Keep practising.",
  published_at: "2026-12-20T10:00:00Z",
});

Deno.test("parent results return only verified linked children while ranking against classmates", () => {
  const results = buildParentAssessmentResults({
    children: [
      { student_id: childA, full_name: "Linked Pupil", admission_number: "ABLA-001", class_name: "Class 4" },
      { student_id: sampleChild, full_name: "Sample Pupil", admission_number: "DEMO-001" },
    ],
    selectedResults: [
      row("result-a", childA, [12, 12, 12, 12], 80),
      row("result-b", childB, [15, 15, 15, 15], 100),
      row("result-sample", sampleChild, [15, 15, 15, 15], 100),
    ],
    allPublished: [
      row("result-a", childA, [12, 12, 12, 12], 80),
      row("result-b", childB, [15, 15, 15, 15], 100),
    ],
    classSubjects: [{ id: classSubjectId, class_id: "cccccccc-cccc-4ccc-8ccc-cccccccccccc", subject_id: "dddddddd-dddd-4ddd-8ddd-dddddddddddd" }],
    terms: [{ id: termId, academic_year: "2026/2027", term_name: "First Term" }],
    classes: [{ id: "cccccccc-cccc-4ccc-8ccc-cccccccccccc", class_name: "Class 4" }],
    subjects: [{ id: "dddddddd-dddd-4ddd-8ddd-dddddddddddd", subject_name: "Mathematics" }],
  });

  assertEquals(results.length, 1);
  assertEquals(results[0].student_id, childA);
  assertEquals(results[0].student_name, "Linked Pupil");
  assertEquals(results[0].final_score, 80);
  assertEquals(results[0].sba_score, 40);
  assertEquals(results[0].exam_score, 40);
  assertEquals(results[0].grade, "A");
  assertEquals(results[0].subject_remark, "Excellent");
  assertEquals(results[0].subject_position, 2);
});

Deno.test("parent result builder excludes unpublished, incomplete and invalid marks", () => {
  const incomplete = { ...row("result-incomplete", childA, [15, 15, 15, null as unknown as number], 100) };
  const unpublished = { ...row("result-unpublished", childA, [15, 15, 15, 15], 100), published_at: null };
  const results = buildParentAssessmentResults({
    children: [{ student_id: childA, full_name: "Linked Pupil", admission_number: "ABLA-001" }],
    selectedResults: [incomplete, unpublished],
    allPublished: [incomplete, unpublished],
    classSubjects: [{ id: classSubjectId, class_id: "cccccccc-cccc-4ccc-8ccc-cccccccccccc", subject_id: "dddddddd-dddd-4ddd-8ddd-dddddddddddd" }],
    terms: [{ id: termId, academic_year: "2026/2027", term_name: "First Term" }],
    classes: [{ id: "cccccccc-cccc-4ccc-8ccc-cccccccccccc", class_name: "Class 4" }],
    subjects: [{ id: "dddddddd-dddd-4ddd-8ddd-dddddddddddd", subject_name: "Mathematics" }],
  });
  assertEquals(results.length, 0);
});
