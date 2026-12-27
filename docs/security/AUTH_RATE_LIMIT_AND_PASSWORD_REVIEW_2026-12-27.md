# ABLA 360 — Auth password and rate-limit review

Date: 2026-12-27
Project: `ffpxqqwtxfffmvmacweo`
Method: Supabase Management API read-only GET, executed by GitHub Actions workflow `ABLA 360 read-only Auth settings review`.
Production impact: None. No Auth settings were changed.

## Verified configuration values

The read-only Auth config response returned:

| Setting | Current value | Notes |
|---|---:|---|
| Minimum password length | 6 | Below Supabase's recommended minimum of 8. |
| Password requirements | null | No additional character-class requirement reported. |
| Email send limit | 30 per hour | Project-wide Auth email sending limit returned by the Management API. |
| OTP request limit | 30 | Current configured value. |
| Token refresh/sign-in limit | 150 | Current configured value. |
| Verification request limit | 30 | Current configured value. |
| Anonymous sign-in limit | 30 | Current configured value. |
| Minimum email resend interval per user | 60 seconds | Applies to confirmation, OTP/magic-link and password-reset flows according to Supabase Auth rate-limit documentation. |
| Leaked-password protection | Not returned by the Management API response | Supabase Security Advisor previously reported it disabled. Supabase documentation says leaked-password protection requires Pro plan or above. |

## Decision and safety boundary

- No password policy, email limit, SMTP, or other Auth setting was changed.
- Raising minimum password length from 6 to 8 may affect existing users whose passwords are shorter. Assess the sign-in/password-reset impact and communicate with staff before changing it.
- Do not upgrade ABLA to Pro solely to enable leaked-password protection without the owner's explicit budget decision.
- The current 30-per-hour project email cap and 60-second per-user interval provide platform-level controls for staff invitations and password-reset email flows. No separate per-proprietor throttle was added.
- If invitation volume grows or custom email delivery is introduced, review the project-wide limit and custom SMTP configuration before changing rate limits.
- The read-only audit workflow reports only selected non-secret settings. It does not print the full Auth configuration or credentials.
