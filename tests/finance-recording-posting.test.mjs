import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const html = readFileSync(new URL('../ABLA_360_Finance_Recording.html', import.meta.url), 'utf8');

test('payment receipts invoke the authenticated accounting receipt processor', () => {
  assert.match(html, /db\.rpc\('process_accounting_payment_receipts',\{p_limit:50\}\)/);
  assert.match(html, /Receipt journal posted successfully/);
});

test('school expenses invoke the authenticated accounting expense processor', () => {
  assert.match(html, /db\.rpc\('process_accounting_school_expenses',\{p_limit:50\}\)/);
  assert.match(html, /Expense journal posted successfully/);
});

test('advance-school-fee receipts are not falsely reported as posted', () => {
  assert.match(html, /advance-school-fees journal processor is not yet enabled/);
  assert.match(html, /accountingKind='pending'/);
});

test('saved records distinguish posting/refresh problems from a failed insert', () => {
  assert.match(html, /Receipt saved; accounting posting is pending/);
  assert.match(html, /Expense saved; accounting posting is pending/);
  assert.match(html, /recordSaved\?'Receipt saved, but a follow-up step failed:/);
  assert.match(html, /recordSaved\?'Expense saved, but a follow-up step failed:/);
  assert.match(html, /Payment was not saved:/);
  assert.match(html, /Expense was not saved:/);
  assert.match(html, /\.pending\{color:#8a6420\}/);
});
