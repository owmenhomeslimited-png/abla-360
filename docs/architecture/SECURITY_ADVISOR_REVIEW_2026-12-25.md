# ABLA 360 security and database-advisor review

**Review date:** 25 December 2026  
**Environment:** Production Supabase project `ABLA-360` (`ffpxqqwtxfffmvmacweo`)  
**Scope:** Read-only review of Supabase Security and Performance Advisor findings. No database or application configuration was changed during this review.

## Findings snapshot

The Supabase Security Advisor reported:

- **20 tables with RLS enabled but no policies.** The findings include tables in the private `abla_private` schema and parent-notification/guardian tables in `public`. A table with RLS enabled and no policies is normally inaccessible through policy-governed client queries; this may be intentional for server-only tables. Each table must be classified by its intended access path before any policy is added.
- **75 SECURITY DEFINER functions executable by the `authenticated` role.** This is a review priority, not proof that every function is exploitable. Each function needs inspection of its body, ownership checks, input validation, intended caller, grants and exposed API surface. Do not blanket-revoke or convert functions without dependency and workflow analysis.

The Performance Advisor also reported foreign-key indexes that may be missing, unused indexes, and multiple permissive policies. These are optimisation candidates, not automatic instructions to change production. Confirm query patterns, constraints and policy semantics before applying changes.

## Required remediation approach

1. Obtain a trusted backup/export or reviewed schema baseline and reconcile the repository's migration history before schema changes.
2. Build an inventory of the 20 no-policy tables: owner, schema exposure, service-role/server-only use, client use, and expected access path.
3. Review the 75 SECURITY DEFINER functions individually. Record purpose, caller, ownership/role checks, search path, grants, data touched and dependent application flows.
4. Prioritise functions that mutate finance, guardian/student relationships, staff access, attendance or other sensitive records.
5. Test proposed changes in an isolated environment against the real application workflows before production release.
6. Re-run Supabase advisors and targeted role/RLS tests after each approved change.

## Explicit safeguards

- Do not add a broad `TO authenticated USING (true)` policy to silence an advisor.
- Do not blanket-revoke function execution or switch every function to SECURITY INVOKER.
- Do not drop indexes solely because an advisor labels them unused; usage statistics may be reset or incomplete.
- Do not alter production migration history to make the repository appear synchronised.
- Do not apply production DDL until the migration-history mismatch has been resolved through trusted source material.
- Keep service-role and other secret credentials out of browser code and Git.

## Parent Web Push dependency

Parent PWA installation and service-worker display handling are present, but Web Push delivery is not active. The dedicated subscription schema, guardian consent, authenticated registration/revocation, VAPID secret configuration, sender function, delivery lifecycle and real-device acceptance tests remain outstanding. Existing SMS/WhatsApp consent must not be reused as Web Push consent.

## Status

This document records a read-only snapshot and a safe remediation plan. It does not certify the production database as fully secure or ready for unrestricted commercial multi-school deployment.
