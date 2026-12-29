import { assertEquals } from "jsr:@std/assert";
import {
  isAssessmentCodeIssuable,
  isAssessmentWindowOpen,
  isValidAssessmentSessionToken,
  normalizeAssessmentAccessCode,
  scoreObjectiveAnswer,
} from "../../supabase/functions/_shared/assessment-security.ts";

Deno.test("access codes are normalised to uppercase and whitespace is ignored", () => {
  assertEquals(normalizeAssessmentAccessCode(" abcd 1234 efab 5678 "), "ABCD1234EFAB5678");
});

Deno.test("access codes reject incorrect length and non-hex characters", () => {
  assertEquals(normalizeAssessmentAccessCode("ABCDEF123456789"), null);
  assertEquals(normalizeAssessmentAccessCode("ABCDEF12345678901"), null);
  assertEquals(normalizeAssessmentAccessCode("ABCDEF12345678G0"), null);
  assertEquals(normalizeAssessmentAccessCode(null), null);
});

Deno.test("session tokens require exactly 256 bits represented by 64 hex characters", () => {
  assertEquals(isValidAssessmentSessionToken("a".repeat(64)), true);
  assertEquals(isValidAssessmentSessionToken("A".repeat(64)), true);
  assertEquals(isValidAssessmentSessionToken("a".repeat(63)), false);
  assertEquals(isValidAssessmentSessionToken("a".repeat(65)), false);
  assertEquals(isValidAssessmentSessionToken(null), false);
});

Deno.test("assessment opening time is inclusive and closing time is exclusive", () => {
  const opens = "2027-01-05T08:00:00.000Z";
  const closes = "2027-01-05T09:00:00.000Z";
  assertEquals(isAssessmentWindowOpen("scheduled", opens, closes, new Date(opens)), true);
  assertEquals(isAssessmentWindowOpen("open", opens, closes, new Date("2027-01-05T08:30:00.000Z")), true);
  assertEquals(isAssessmentWindowOpen("open", opens, closes, new Date(closes)), false);
});

Deno.test("assessment window rejects draft, malformed and inverted schedules", () => {
  const opens = "2027-01-05T08:00:00.000Z";
  const closes = "2027-01-05T09:00:00.000Z";
  assertEquals(isAssessmentWindowOpen("draft", opens, closes, new Date("2027-01-05T08:30:00.000Z")), false);
  assertEquals(isAssessmentWindowOpen("open", "bad-date", closes, new Date(opens)), false);
  assertEquals(isAssessmentWindowOpen("open", closes, opens, new Date(opens)), false);
});

Deno.test("teachers may issue codes before opening but not after closing", () => {
  const opens = "2027-01-05T08:00:00.000Z";
  const closes = "2027-01-05T09:00:00.000Z";
  assertEquals(isAssessmentCodeIssuable("scheduled", opens, closes, new Date("2027-01-05T07:00:00.000Z")), true);
  assertEquals(isAssessmentCodeIssuable("open", opens, closes, new Date("2027-01-05T09:00:00.000Z")), false);
  assertEquals(isAssessmentCodeIssuable("draft", opens, closes, new Date("2027-01-05T07:00:00.000Z")), false);
});

Deno.test("objective answers are case- and whitespace-insensitive", () => {
  assertEquals(scoreObjectiveAnswer("  TRUE ", "true", 2), 2);
  assertEquals(scoreObjectiveAnswer("Option B", " option b ", 1.5), 1.5);
});

Deno.test("objective answers award zero for blanks, wrong answers and invalid marks", () => {
  assertEquals(scoreObjectiveAnswer("TRUE", null, 2), 0);
  assertEquals(scoreObjectiveAnswer("TRUE", "FALSE", 2), 0);
  assertEquals(scoreObjectiveAnswer("", "", 2), 0);
  assertEquals(scoreObjectiveAnswer("TRUE", "TRUE", 0), 0);
  assertEquals(scoreObjectiveAnswer("TRUE", "TRUE", Number.NaN), 0);
});
