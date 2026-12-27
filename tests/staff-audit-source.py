from pathlib import Path

source = Path("supabase/functions/staff-management/index.ts").read_text()
required = {
    "invitation audit": 'recordStaffAudit("staff_invited"',
    "resend audit": 'recordStaffAudit("staff_invitation_resent"',
    "password reset audit": 'recordStaffAudit("staff_password_reset_requested"',
    "staff access update audit": 'recordStaffAudit("staff_access_updated"',
}
for label, needle in required.items():
    if needle not in source:
        raise SystemExit(f"FAIL: missing {label}")
if source.count("if (!await recordStaffAudit(") < 3:
    raise SystemExit("FAIL: invitation/resend/reset branches must check audit-write result")
if "if (!auditSaved)" not in source:
    raise SystemExit("FAIL: staff update branch must check audit-write result")
if 'actor_id: authData.user.id' not in source or 'table_name: "staff_profiles"' not in source:
    raise SystemExit("FAIL: audit writer missing actor or target table identity")
if 'if (!canManageStaff(profile?.role, profile?.is_active))' not in source:
    raise SystemExit("FAIL: proprietor access guard missing")
print("Staff audit source-path checks: PASS")
