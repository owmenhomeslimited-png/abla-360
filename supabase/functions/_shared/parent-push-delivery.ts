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
