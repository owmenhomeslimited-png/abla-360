export type ParentPushDeviceErrorClass = "expired" | "failed";
export type ParentPushDeliveryOutcome = "sent" | "retry" | "no_device";

export function classifyParentPushError(statusCode: number): ParentPushDeviceErrorClass {
  return statusCode === 404 || statusCode === 410 ? "expired" : "failed";
}

export function parentPushDeliveryOutcome(
  sent: number,
  expired: number,
  failed: number,
): ParentPushDeliveryOutcome {
  const delivered = Number.isFinite(sent) ? Math.max(0, Math.floor(sent)) : 0;
  const transientFailures = Number.isFinite(failed) ? Math.max(0, Math.floor(failed)) : 0;
  // Expired endpoints are revoked and do not require a retry.
  void expired;
  if (delivered > 0) return transientFailures > 0 ? "retry" : "sent";
  return transientFailures > 0 ? "retry" : "no_device";
}

const APPROVED_PUSH_HOSTS = [
  "fcm.googleapis.com",
  "push.services.mozilla.com",
  "web.push.apple.com",
  "notify.windows.com",
];

/**
 * Browser push endpoints are supplied by the client, so restrict them to
 * known browser push-service domains before the server makes an outbound
 * request. This prevents an authenticated caller using the sender as an
 * arbitrary HTTPS/SSRF proxy.
 */
export function isApprovedParentPushEndpoint(value: string): boolean {
  try {
    const endpoint = new URL(value);
    if (
      endpoint.protocol !== "https:" ||
      endpoint.username !== "" ||
      endpoint.password !== "" ||
      endpoint.port !== "" ||
      endpoint.hash !== ""
    ) return false;
    const hostname = endpoint.hostname.toLowerCase();
    return APPROVED_PUSH_HOSTS.some((domain) =>
      hostname === domain || hostname.endsWith("." + domain)
    );
  } catch {
    return false;
  }
}


/** Validate browser-supplied endpoint and key material before storing it. */
export function isValidParentPushSubscription(
  endpoint: string,
  p256dh: string,
  auth: string,
): boolean {
  return endpoint.length <= 2048 &&
    isApprovedParentPushEndpoint(endpoint) &&
    /^[A-Za-z0-9_-]{16,256}$/.test(p256dh) &&
    /^[A-Za-z0-9_-]{8,128}$/.test(auth);
}
