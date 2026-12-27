import { assertEquals, assertFalse, assert } from "jsr:@std/assert";
import { corsHeaders, isAllowedOrigin } from "../../supabase/functions/_shared/cors.ts";

Deno.test("allows the ABLA production Pages origin", () => {
  const req = new Request("https://example.test", { headers: { Origin: "https://owmenhomeslimited-png.github.io" } });
  assert(isAllowedOrigin(req));
  assertEquals(new Headers(corsHeaders(req)).get("Access-Control-Allow-Origin"), "https://owmenhomeslimited-png.github.io");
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
