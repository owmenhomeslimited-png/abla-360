export function canManageStaff(role: unknown, isActive: unknown): boolean {
  return isActive === true && role === "proprietor";
}

export function canUseLessonPlanner(role: unknown, isActive: unknown): boolean {
  return isActive === true && ["proprietor", "administrator", "teacher"].includes(String(role));
}
