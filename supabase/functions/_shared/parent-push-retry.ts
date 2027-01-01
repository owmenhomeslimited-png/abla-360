export type ParentPushRetryState = {
  status: "queued" | "failed";
  processing_started_at: null;
  next_attempt_at: string;
};

export function parentPushRetryState(
  attempts: number,
  nowMs = Date.now(),
): ParentPushRetryState {
  const safeAttempts = Number.isFinite(attempts)
    ? Math.max(0, Math.floor(attempts))
    : 5;
  const exhausted = safeAttempts >= 5;
  const delayMinutes = Math.min(60, 2 ** Math.max(1, safeAttempts));
  return {
    status: exhausted ? "failed" : "queued",
    processing_started_at: null,
    next_attempt_at: new Date(nowMs + delayMinutes * 60_000).toISOString(),
  };
}
