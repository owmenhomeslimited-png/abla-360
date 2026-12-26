# ABLA 360 security and database-advisor review

**Review date:** 25 December 2026  
**Environment:** Production Supabase project `ABLA-360` (`ffpxqqwtxfffmvmacweo`)  
**Scope:** Read-only review of Supabase Security and Performance Advisor findings. No database or application configuration was changed during this review.

## Findings snapshot

The Supabase Security Advisor reported:

- **20 tables with RLS enabled but no policies.** The findings include tables in the private `abla_private` schema and parent-notification/guardian tables in `public`. A table with RLS enabled and no policies is normally inaccessible through policy-governed client queries; this may be intentional for server-only tables. Each table must be classified by its intended access path before any policy is added.
- **75 SECURITY DEFINER functions executable by the `authenticated` role.** This is a review priority, not proof that every function is exploitable. Each function needs inspection of its body, ownership checks, input validation, intended caller, grants and exposed API surface. Do not blanket-revoke or convert functions without dependency and workflow analysis.

The Performance Advisor also reported foreign-key indexes that may be missing, unused indexes, and multiple permissive policies. These are optimisation candidates, not automatic instructions to change production. Confirm query patterns, constraints and policy semantics before applying changes.


## Additional catalog verification

A read-only PostgreSQL catalog check found 107 SECURITY DEFINER functions across `public` and `abla_private`: 75 in `public` are executable by `authenticated`, and none in `public` are executable by `anon`. The inspected functions had an explicit empty `search_path` function setting, which is a useful hardening measure but does not replace per-function authorisation review.

One private-schema trigger function, `abla_private.auto_revoke_student_qr_credentials()`, inherits EXECUTE from the default ACL, but `anon` has no USAGE privilege on `abla_private`; this does not make the function directly reachable through the Data API. It should remain classified as an internal trigger routine unless a reviewed design requires otherwise. This illustrates why advisor/catalog flags must be interpreted alongside schema privileges and actual call paths.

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


## Targeted parent, guardian and finance function review

A read-only source review was performed for five high-impact SECURITY DEFINER routines. All five set an empty function-level `search_path`; that is positive hardening, but the routines still require caller/ownership and business-rule review.

| Function | Observed safeguards | Follow-up |
|---|---|---|
| `create_abla_invoice(...)` | Requires a signed-in user with proprietor, administrator or finance role; validates charge ownership, academic year/term, duplicates and already-invoiced charges. | The function body contains no test/demo-record guard. Add server-side test-record exclusion only after migration history and accounting dependencies are reconciled. |
| `create_fee_charge_batch(...)` | Requires signed-in authorised finance/leadership staff; validates an active academic term, positive amount, target type and active enrolment. | The function body contains no test/demo-record guard. Verify test/demo pupil exclusion at the database boundary before genuine bulk billing. |
| `link_parent_account(...)` | Restricts linking to proprietor/administrator and requires the target Auth user to have a verified email or phone. | Confirm guardian ownership, uniqueness and account activation lifecycle as part of the complete parent-onboarding review. |
| `parent_portal_my_children()` | Resolves children through the signed-in user's active guardian account and guardian-to-student links; filters to active enrolment. | Retain this user-bound filtering and test with two unrelated parent accounts to verify isolation. |
| `staff_link_guardian_to_student(...)` | Restricts changes to proprietor/administrator, locks and verifies an active pupil, validates guardian input and avoids duplicate relationship rows. | Test primary-guardian changes and concurrent linking in an isolated environment before production hardening. |

**Important finance safeguard:** the two finance routines above do not themselves identify test/demo records in their function bodies. Existing application-side filters must not be treated as the sole protection against test charges being invoiced or new charges being generated. Do not run bulk billing or invoice test records. The required server-side correction remains blocked until the production migration-history mismatch is reconciled and a reviewed migration can be prepared safely.

This is a source-level review, not a penetration test or proof that every caller path is safe.


## Follow-up: test-marked fee batches and invoice selection

A further read-only data check found one fee-charge batch marked as test/demo/sample, with one linked fee charge and one existing invoice linked to that test-marked source. The fee-charge table has no dedicated `is_test` flag; the current operational marker is carried by batch metadata and/or charge descriptions. This makes it important to inspect the linked batch, not only the charge description.

The invoice selection code previously filtered test labels from each charge description, but did not inspect `fee_charge_batches.description` or `batch_reference`. A small application-side correction is being prepared in the invoice and family-statement pages to:
- fetch the linked fee-batch marker for each charge;
- hide charges whose own description or linked batch description/reference is marked test/demo/sample; and
- flag invoices whose linked invoice items originate from a test-marked fee batch.

This is an additional user-interface safeguard only. It does **not** replace a database-side validation in `create_abla_invoice`, which remains a required follow-up after migration-history reconciliation. The current invoice view exposes `invoice_id` as its key; the client-side test-invoice matching uses that key.

## 2026-12-26 follow-up: database-side invoice guard design (read-only inspection)

The live project was checked again after the invoice-page safeguards were merged. The project reported `ACTIVE_HEALTHY`. No database writes were made.

### Confirmed live function behaviour

The live definition of `public.create_abla_invoice(uuid,text,text,uuid[],date,date)`:
- requires an authenticated proprietor, administrator or finance staff role;
- locks the selected `fee_charges` rows with `FOR UPDATE`;
- checks that every charge exists and belongs to the requested pupil, academic year and term;
- rejects duplicate selections and charges already present in `invoice_items`;
- inserts the invoice and its invoice-item links.

The function does not inspect test/demo/sample labels before inserting invoice items.

### Confirmed schema relationships

- `fee_charges.batch_id` is nullable and references `fee_charge_batches.id` with `ON DELETE RESTRICT`.
- `fee_charges` and `fee_charge_batches` both contain `description`.
- `fee_charge_batches` contains unique `batch_reference`.
- `invoice_items.fee_charge_id` references `fee_charges.id` and is unique.
- `invoice_items.invoice_id` references `invoices.id`.

There is no dedicated `is_test` column on either fee table in the inspected schema. The existing classification therefore relies on textual markers in the charge description and, where present, the linked batch description/reference.

### Proposed server-side rule for the future reviewed migration

Before creating an invoice, the database routine should reject the selection if any selected charge has a test/demo/sample marker in its own description or in the description/reference of its linked batch. The check must be performed inside the same SECURITY DEFINER function and transaction as the invoice creation, after validating/locking the selected charges and before inserting the invoice. It must handle a null `batch_id` by still checking the charge description.

A later hardening pass should consider replacing textual markers with a dedicated, explicitly governed test-record attribute, but that is a separate schema and data-migration decision. Do not infer or automatically relabel historical finance records.

### Release gate remains unchanged

This design note is not an executable migration and has not been applied. The live migration register still contains 31 applied entries while the repository currently tracks only 11 migration SQL files, with the previously recorded missing historical SQL unresolved. Do not apply the function replacement, repair migration history, or run production `db push` until trusted migration source material or a reviewed schema baseline is recovered and compared. No invoice, fee charge, guardian, pupil or payment records were modified.
