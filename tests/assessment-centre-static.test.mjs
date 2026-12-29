import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const html = readFileSync(new URL('../ABLA_360_Teaching_Assessment_SBA_Centre.html', import.meta.url), 'utf8');
const migration = readFileSync(new URL('../supabase/migrations/20261229100000_create_teaching_assessment_sba_foundation.sql', import.meta.url), 'utf8');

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

test('pupil testing is not exposed before its secure attempt workflow exists', () => {
  assert.ok(!html.includes('student_assessment_attempts'));
  assert.ok(!html.includes('service_role'));
  assert.ok(!html.includes('OPENAI_API_KEY'));
});

test('database migration rejects missing taught-lesson links and protects linked coverage', () => {
  assert.ok(migration.includes("coalesce(jsonb_typeof(v_question->'lesson_delivery_ids'),'') <> 'array'"));
  assert.ok(migration.includes('before update of delivery_status, lesson_plan_id on public.lesson_delivery_records'));
  assert.ok(migration.includes('new.lesson_plan_id is distinct from old.lesson_plan_id'));
  assert.ok(migration.includes('security invoker'));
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
