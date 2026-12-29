/** Pure validation helpers shared by the pupil assessment Edge Function and its tests. */
export function normalizeAssessmentAccessCode(value: unknown): string | null {
  const code = String(value ?? "").replace(/\\s+/g, "").toUpperCase();
  return /^[0-9A-F]{16}$/.test(code) ? code : null;
}

export function isValidAssessmentSessionToken(value: unknown): value is string {
  return typeof value === "string" && /^[0-9a-f]{64}$/i.test(value);
}

export function isAssessmentWindowOpen(
  status: unknown,
  opensAt: unknown,
  closesAt: unknown,
  now: Date,
): boolean {
  if (!["scheduled", "open"].includes(String(status ?? ""))) return false;
  const start = Date.parse(String(opensAt ?? ""));
  const end = Date.parse(String(closesAt ?? ""));
  if (!Number.isFinite(start) || !Number.isFinite(end) || end <= start) return false;
  const current = now.getTime();
  return current >= start && current < end;
}

export function isAssessmentCodeIssuable(
  status: unknown,
  opensAt: unknown,
  closesAt: unknown,
  now: Date,
): boolean {
  if (!["scheduled", "open"].includes(String(status ?? ""))) return false;
  const start = Date.parse(String(opensAt ?? ""));
  const end = Date.parse(String(closesAt ?? ""));
  return Number.isFinite(start) && Number.isFinite(end) && end > start && end > now.getTime();
}

export function scoreObjectiveAnswer(
  correctAnswer: unknown,
  submittedAnswer: unknown,
  maximumMarks: number,
): number {
  if (!Number.isFinite(maximumMarks) || maximumMarks <= 0) return 0;
  const correct = String(correctAnswer ?? "").trim().toLowerCase();
  const submitted = String(submittedAnswer ?? "").trim().toLowerCase();
  return correct !== "" && correct === submitted ? maximumMarks : 0;
}
