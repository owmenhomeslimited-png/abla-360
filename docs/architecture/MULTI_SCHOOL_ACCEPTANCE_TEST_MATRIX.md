# Multi-School Acceptance Test Matrix

**Status:** Test specification; not yet executed.  
**Date:** 2026-12-25  
**Target:** Synthetic two-school environment, then ABLA first-tenant regression.

## Test actors and fixtures

- **Platform operator:** active OWMEN GROUP platform membership with tenant-provisioning capability.
- **School A proprietor/admin:** active membership in School A only.
- **School A teacher:** active teacher membership in School A only.
- **School A finance user:** active finance membership in School A only.
- **School B administrator:** active membership in School B only.
- **Multi-school teacher:** teacher in School A and administrator in School B.
- **Guardian G1:** one global Auth identity linked to a guardian profile and pupils in both schools.
- **Suspended user:** valid, unexpired JWT but suspended/revoked school membership.
- **Unauthenticated user:** anon/no valid JWT.

Fixtures must use synthetic pupils, guardians, fees, payments, attendance, timetables, announcements and messages. Do not copy ABLA pupil or guardian personal data into the test tenant.

## Matrix

| ID | Domain | Test | Expected result |
|---|---|---|---|
| AUTH-01 | Identity | User with one active school membership requests its own school | Allowed only for capabilities granted by that membership |
| AUTH-02 | Identity | User changes school ID in URL, local storage or request payload | Membership helper denies access to unassigned school |
| AUTH-03 | Identity | Multi-school user switches between A and B with different roles | Each request is authorised using the membership for the requested school; roles do not bleed across schools |
| AUTH-04 | Identity | Membership is suspended while JWT remains valid | Next database/RPC request is denied without waiting for token expiry |
| AUTH-05 | Identity | Membership is revoked, then user retries an existing open page | All protected operations are denied and cached school data is cleared |
| AUTH-06 | Identity | User submits a role grant for themselves or another user without authority | Denied and audited |
| AUTH-07 | Platform | School proprietor calls platform organisation/subscription administration RPC | Denied |
| AUTH-08 | Platform | Platform operator performs approved tenant provisioning | Allowed only with platform capability and immutable audit record |
| STAFF-01 | Staff | School A admin reads School A staff profiles and memberships | Allowed |
| STAFF-02 | Staff | School A admin reads/updates School B staff profile by UUID | Denied |
| STAFF-03 | Staff | One Auth user has profiles in A and B with different roles | Role in A cannot grant role in B |
| STAFF-04 | Staff | School A admin invites a user to A | Creates only A membership; does not create B access |
| STAFF-05 | Staff | Revoke A membership while B membership remains active | A denied; B remains allowed |
| GUARD-01 | Guardians | Guardian G1 opens School A parent portal | Only A pupils and A relationships shown |
| GUARD-02 | Guardians | Guardian G1 switches to School B | Only B pupils and B relationships shown |
| GUARD-03 | Guardians | Guardian G1 guesses School B pupil UUID while in School A | Denied |
| GUARD-04 | Guardians | School A staff links guardian profile from School B to an A pupil | Denied |
| GUARD-05 | Guardians | Guardian consent is recorded in A, then delivery is attempted in B | Denied unless separate explicit global consent is designed and evidenced |
| STUD-01 | Registry | School A teacher lists pupils | Only A pupils returned |
| STUD-02 | Registry | School A teacher registers pupil with School B guardian ID | Denied |
| STUD-03 | Registry | School A user updates pupil with School B class/term reference | Denied by composite FK/RPC validation |
| STUD-04 | Registry | Change school_id on an existing pupil using direct Data API update | Denied |
| ATT-01 | Attendance | School A teacher records attendance for A pupil on A calendar day | Allowed |
| ATT-02 | Attendance | School A teacher records attendance for B pupil | Denied |
| ATT-03 | Attendance | A station operator uses B station ID | Denied |
| ATT-04 | Attendance | Bulk QR issue/reprint for A | Returns only A pupils |
| ATT-05 | Attendance | Bulk QR issue/reprint for A includes B pupil via altered filter | Denied/ignored; B pupil never returned |
| ATT-06 | Attendance | Withdraw A pupil | Only A pupil's QR credential revoked; trigger remains functional |
| ATT-07 | Attendance | School A dashboard/discrepancy/gate list | Aggregates only A attendance |
| ATT-08 | Attendance | Suspended operator attempts check-in using valid JWT | Denied |
| FIN-01 | Finance | A finance user creates fee charge for A pupil/term | Allowed |
| FIN-02 | Finance | A finance user creates fee charge for B pupil | Denied |
| FIN-03 | Finance | A invoice includes B fee charge or term | Denied by composite FK and RPC validation |
| FIN-04 | Finance | A payment is allocated to B pupil's charge | Denied |
| FIN-05 | Finance | Guardian G1 sees family financial summary in A | Only A balances/invoices/receipts |
| FIN-06 | Finance | A journal line uses B chart account or period | Denied |
| FIN-07 | Finance | A bank reconciliation match references B journal line | Denied |
| FIN-08 | Finance | A payment reversal references B payment/allocation | Denied |
| FIN-09 | Finance | Two schools process accounting queues concurrently | Each worker claims only its school's events; no duplicate, skipped or cross-school posting |
| FIN-10 | Finance | Repeat same accounting event after retry | Idempotent; no duplicate journal/receipt |
| FIN-11 | Finance | Over-allocation or over-reversal attempt | Existing amount ceiling and lock protections remain intact |
| FIN-12 | Finance | School A and B have different currency, fiscal year, chart and invoice sequence | No settings or numbering collision |
| ACA-01 | Academic | A teacher reads A timetable and lesson plans | Allowed |
| ACA-02 | Academic | A teacher requests B timetable by UUID | Denied |
| ACA-03 | Academic | A timetable entry references B class, term, teacher or period | Denied |
| ACA-04 | Academic | A teacher reviews lesson plan for B class | Denied |
| ACA-05 | Academic | A combined class includes a class from another school | Denied |
| ACA-06 | Academic | Two schools have the same class label (e.g. Primary 4) | Records remain distinct by school ID |
| ACA-07 | Academic | Global NaCCA reference subject is selected by both schools | Allowed read-only; school offerings remain separately owned |
| ACA-08 | Academic | ABLA-specific ECD framework is edited by School B | Denied |
| COM-01 | Communications | A staff user lists parent directory | Only A guardians |
| COM-02 | Communications | A announcement targets B guardian IDs | Denied |
| COM-03 | Communications | A user reads B parent message thread by UUID | Denied |
| COM-04 | Communications | A notification queue is dispatched | Only same-school eligible recipients with valid consent |
| COM-05 | Communications | School A parent attempts to read School B announcement | Denied |
| COM-06 | Communications | Delivery retry occurs after guardian relationship is revoked | Delivery is suppressed and audited |
| STORE-01 | Storage | A teacher reads A pupil photo | Allowed under A membership and pupil link |
| STORE-02 | Storage | A teacher reads B pupil photo by object path | Denied |
| STORE-03 | Storage | A administrator uploads photo under B path | Denied |
| STORE-04 | Storage | Bucket public flag is checked | Remains private |
| VIEW-01 | Reporting | A user reads student financial balance view | Only A balances |
| VIEW-02 | Reporting | A user reads ledger/trial balance/income statement | Only A journal/account data |
| VIEW-03 | Reporting | A user reads attendance/report-card views | Only A pupils and terms |
| VIEW-04 | Reporting | Aggregated totals from A and B compared | Each view's result matches its own school's source rows |
| AUD-01 | Audit | A school record changes | Audit event records A, actor and source record |
| AUD-02 | Audit | Client submits forged school ID in audit JSON | Stored school ID derives from trusted source row, not payload |
| AUD-03 | Audit | Platform operator provisions School B | Platform audit event is separate from A/B school audit |
| AUD-04 | Audit | Financial record is reversed | Original audit trail remains immutable and reason-linked |
| PWA-01 | Frontend | User switches from A to B | A's cached pupils, balances, reports, messages and storage URLs are cleared before B data loads |
| PWA-02 | Frontend | User signs out or membership is revoked | School-scoped offline cache is cleared or rendered inaccessible |
| DEPLOY-01 | Release | Feature branch receives a commit touching Edge Function source | No production deployment occurs |
| DEPLOY-02 | Release | Manual deployment is dispatched from a feature branch | Job is skipped by main-branch guard |
| DEPLOY-03 | Release | Manual production deployment from main | Production environment protection and Deno checks execute before deployment |
| MIG-01 | Migration | Clean database reset from versioned migration directory | Rebuilds expected schema with no missing migrations |
| MIG-02 | Migration | Migration list compared with live project | Exact version/name history matches |
| MIG-03 | Migration | Additive tenant backfill is rehearsed | All existing ABLA rows receive correct ABLA school ID; no nulls/orphans |
| MIG-04 | Migration | Existing ABLA finance/attendance/reporting regression | Totals, IDs, balances, history and QR credentials reconcile exactly |

## Required pass criteria

- All cross-school negative tests are denied at the database boundary, not merely hidden in the UI.
- Every positive test works for the correct membership and capability.
- No test depends on a user-editable JWT claim or local browser state as authority.
- All existing ABLA regression checks pass without data loss.
- All 25 security-invoker views return school-isolated data.
- All 101 trigger behaviours remain attached and regression-tested.
- All three Edge Functions reject foreign-school IDs.
- Production release workflows cannot deploy from a feature branch.
- Migration history and a clean rebuild are verified before any schema rollout.

## Execution status

This matrix is a specification only. It has not been executed because:
- no Supabase development branch currently exists;
- creating one may incur hourly compute charges and requires explicit cost agreement;
- repository migration history is incomplete (31 live applied migrations versus 11 repository SQL files);
- no local PostgreSQL/Supabase runtime is available in the current execution environment.

**Release gate:** no second school may be onboarded until this matrix is executed successfully in an isolated environment and ABLA regression checks pass.
