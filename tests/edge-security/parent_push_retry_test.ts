import { assertEquals } from "jsr:@std/assert";
import { parentPushRetryState } from "../../supabase/functions/_shared/parent-push-retry.ts";

const NOW = Date.parse("2027-01-01T12:00:00.000Z");

Deno.test("first transient failure is queued with a two-minute delay", () => {
  const state = parentPushRetryState(1, NOW);
  assertEquals(state.status, "queued");
  assertEquals(state.processing_started_at, null);
  assertEquals(state.next_attempt_at, "2027-01-01T12:02:00.000Z");
});

Deno.test("retry delay grows exponentially but is capped at sixty minutes", () => {
  assertEquals(parentPushRetryState(2, NOW).next_attempt_at, "2027-01-01T12:04:00.000Z");
  assertEquals(parentPushRetryState(4, NOW).next_attempt_at, "2027-01-01T12:16:00.000Z");
  assertEquals(parentPushRetryState(8, NOW).next_attempt_at, "2027-01-01T13:00:00.000Z");
});

Deno.test("fifth failed attempt is terminal and clears the processing claim", () => {
  const state = parentPushRetryState(5, NOW);
  assertEquals(state.status, "failed");
  assertEquals(state.processing_started_at, null);
});

Deno.test("invalid attempt counts fail closed as exhausted", () => {
  assertEquals(parentPushRetryState(Number.NaN, NOW).status, "failed");
});
