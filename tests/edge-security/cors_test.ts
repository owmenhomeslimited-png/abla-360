import { assertEquals, assertFalse, assert } from "jsr:@std/assert";
import { corsHeaders, isAllowedOrigin } from "../../supabase/functions/_shared/cors.ts";

Deno.test("allows the ABLA production Pages origin", () => {
  const req = new Request("https://example.test", { headers: { Origin: "https://owmenhomeslimited-png.github.io" } });
  assert(isAllowedOrigin(req));
  assertEquals(new Headers(corsHeaders(req)).get("Access-Control-Allow-Origin"), "https://owmenhomeslimited-png.github.io");
  const allowedHeaders = new Headers(corsHeaders(req)).get("Access-Control-Allow-Headers") || "";
  for (const header of ["authorization", "x-client-info", "apikey", "content-type", "x-retry-count", "traceparent", "tracestate", "baggage"]) {
    assert(allowedHeaders.includes(header));
  }
});

Deno.test("rejects an unrelated browser origin without reflecting it", () => {
  const req = new Request("https://example.test", { headers: { Origin: "https://attacker.example" } });
  assertFalse(isAllowedOrigin(req));
  assertEquals(new Headers(corsHeaders(req)).get("Access-Control-Allow-Origin"), null);
});

Deno.test("allows non-browser requests without granting a browser origin", () => {
  const req = new Request("https://example.test");
  assert(isAllowedOrigin(req));
  assertEquals(new Headers(corsHeaders(req)).get("Access-Control-Allow-Origin"), null);
});

import { canManageStaff, canUseLessonPlanner } from "../../supabase/functions/_shared/staff-access.ts";

Deno.test("staff management is proprietor-only and requires an active profile", () => {
  assert(canManageStaff("proprietor", true));
  assertFalse(canManageStaff("proprietor", false));
  for (const role of ["administrator", "teacher", "finance", null, undefined]) {
    assertFalse(canManageStaff(role, true));
  }
});

Deno.test("lesson planning is limited to active proprietor, administrator and teacher", () => {
  for (const role of ["proprietor", "administrator", "teacher"]) {
    assert(canUseLessonPlanner(role, true));
    assertFalse(canUseLessonPlanner(role, false));
  }
  for (const role of ["finance", "parent", null, undefined]) {
    assertFalse(canUseLessonPlanner(role, true));
  }
});
