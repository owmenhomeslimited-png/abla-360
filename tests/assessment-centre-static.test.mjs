import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const html = readFileSync(new URL('../ABLA_360_Teaching_Assessment_SBA_Centre.html', import.meta.url), 'utf8');

test('assessment centre inline JavaScript parses', () => {
  const scripts = [...html.matchAll(/<script(?:\\s[^>]*)?>([\\s\\S]*?)<\\/script>/gi)]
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
  assert.equal((html.match(/\$\\('previewPack'\\)\\.addEventListener/g) || []).length, 1);
});

test('pupil testing is not exposed before its secure attempt workflow exists', () => {
  assert.ok(!html.includes('student_assessment_attempts'));
  assert.ok(!html.includes('service_role'));
  assert.ok(!html.includes('OPENAI_API_KEY'));
});
