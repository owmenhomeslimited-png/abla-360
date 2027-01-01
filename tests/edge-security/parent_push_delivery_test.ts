import {
  classifyParentPushError,
  parentPushDeliveryOutcome,
} from "../../supabase/functions/_shared/parent-push-delivery.ts";

Deno.test("404 and 410 endpoints are classified as expired", () => {
  if (classifyParentPushError(404) !== "expired") throw new Error("404 must expire");
  if (classifyParentPushError(410) !== "expired") throw new Error("410 must expire");
});

Deno.test("transient and unknown provider failures are retried", () => {
  for (const status of [0, 401, 429, 500, 503]) {
    if (classifyParentPushError(status) !== "failed") {
      throw new Error("Expected retryable failure for status " + status);
    }
  }
});

Deno.test("one accepted device plus one transient failure retries guardian delivery", () => {
  if (parentPushDeliveryOutcome(1, 0, 1) !== "retry") {
    throw new Error("Partial multi-device delivery must retry");
  }
});

Deno.test("all transient device failures retry", () => {
  if (parentPushDeliveryOutcome(0, 0, 2) !== "retry") {
    throw new Error("All transient failures must retry");
  }
});

Deno.test("successful device plus expired endpoint completes without retry", () => {
  if (parentPushDeliveryOutcome(1, 1, 0) !== "sent") {
    throw new Error("Expired endpoints must not force a retry");
  }
});

Deno.test("only expired endpoints produce no_device", () => {
  if (parentPushDeliveryOutcome(0, 2, 0) !== "no_device") {
    throw new Error("All expired endpoints should produce no_device");
  }
});

Deno.test("zero or invalid counters fail closed to no_device", () => {
  if (parentPushDeliveryOutcome(Number.NaN, 0, Number.NaN) !== "no_device") {
    throw new Error("Invalid counters must not claim success");
  }
});

import { isApprovedParentPushEndpoint } from "../../supabase/functions/_shared/parent-push-delivery.ts";

Deno.test("only approved browser push service HTTPS endpoints are accepted", () => {
  const accepted = [
    "https://fcm.googleapis.com/fcm/send/example",
    "https://updates.push.services.mozilla.com/wpush/v2/example",
    "https://web.push.apple.com/example",
    "https://sub.notify.windows.com/example",
  ];
  for (const endpoint of accepted) {
    if (!isApprovedParentPushEndpoint(endpoint)) {
      throw new Error("Expected approved push endpoint: " + endpoint);
    }
  }
});

Deno.test("arbitrary HTTPS hosts and URL tricks are rejected as push endpoints", () => {
  const rejected = [
    "https://example.com/push",
    "https://127.0.0.1/admin",
    "https://localhost/",
    "http://fcm.googleapis.com/send",
    "https://fcm.googleapis.com.evil.example/send",
    "https://fcm.googleapis.com@evil.example/send",
    "https://fcm.googleapis.com:8443/send",
    "https://user@fcm.googleapis.com/send",
  ];
  for (const endpoint of rejected) {
    if (isApprovedParentPushEndpoint(endpoint)) {
      throw new Error("Unexpectedly accepted untrusted push endpoint: " + endpoint);
    }
  }
});
