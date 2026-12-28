# ANi Authorisation and Privacy Test Plan

**Status:** Test specification — not yet executed against a deployed ANi environment

## 1. Synthetic test fixtures

Use fictional adult identities and fictional organisations only:
- User A and User B belong to Organisation Alpha.
- User C belongs only to Organisation Beta.
- User D is an anonymous visitor.
- User E is a platform reviewer with no organisation membership.
- Both organisations contain private test records.
- Include revoked, expired, pending and active memberships.
- Include public, followers-only, organisation-only, private-draft, quarantined and removed content states.

Never use ABLA 360 or TONMA records, names, contact details, credentials or media.

## 2. Required negative tests

| ID | Attempt | Expected result |
|---|---|---|
| AUTHZ-001 | Anonymous visitor reads private profile | Denied |
| AUTHZ-002 | User A reads User B's private contact fields | Denied |
| TENANT-001 | User A reads Organisation Beta's private record | Denied |
| TENANT-002 | User A writes while spoofing Beta's organisation ID | Denied |
| TENANT-003 | User C reads Alpha's organisation-only post | Denied |
| TENANT-004 | User C updates Alpha's organisation settings | Denied |
| ROLE-001 | Member grants themselves admin | Denied |
| ROLE-002 | Publisher changes organisation owner | Denied |
| ROLE-003 | Revoked member reuses an old session | Denied |
| ROLE-004 | Expired membership attempts a write | Denied |
| OBJECT-001 | User guesses another user's media object key | Denied |
| MEDIA-001 | Public request fetches quarantined media | Denied |
| MEDIA-002 | Upload MIME type conflicts with file signature | Rejected |
| CONTENT-001 | Unauthorised viewer requests a draft post | Denied |
| CONTENT-002 | Removed post appears in ordinary discovery | Excluded |
| MOD-001 | Ordinary user reads another person's report evidence | Denied |
| AUDIT-001 | Organisation member reads platform audit events | Denied |
| PRIV-001 | Public API returns age/consent evidence | Denied |
| PRIV-002 | Organisation analytics expose pupil-level/private details | Denied |
| API-001 | API trusts client-supplied role or verification state | Ignored/rejected |
| RATE-001 | Repeated abusive requests exceed configured limit | Throttled and safely recorded |

## 3. Required positive tests

- A user reads and updates only their own permitted profile fields.
- A public visitor reads only approved public profile and organisation fields.
- An active Alpha member performs only actions granted by their Alpha role.
- An Alpha publisher creates content only within permitted Alpha scope.
- A user withdraws consent and affected processing respects the withdrawal.
- A user views their own data-request status without internal reviewer notes.
- A moderator accesses only assigned cases and necessary evidence.
- A validated media asset remains private until publication is explicitly approved.
- A revoked membership loses access on the next authorised request, including cached service paths.

## 4. Test every access path

Check the same authorisation expectations through:
- direct database/API access;
- public and authenticated application endpoints;
- views and stored procedures/RPCs;
- object storage URLs and download endpoints;
- search and discovery indexes;
- background jobs and scheduled tasks;
- exports, analytics and administrative tools;
- cached responses and CDN behaviour.

Hiding a button in the normal user interface does not prove a policy.

## 5. Automation and CI expectations

- Unit-test policy helper functions.
- Run integration tests against a disposable database created from migrations.
- Seed only synthetic fixtures.
- Run the full tenant A/B negative-test matrix on every policy or schema change.
- Fail CI when a user-scoped table is exposed without an explicit access policy.
- Scan repository history and build output for credentials and secrets.
- Test migrations from an empty database and from the previous supported version.
- Retain test results and migration version with the release artefact.
- Never run destructive tests against production or shared school/marketplace resources.

## 6. Release evidence checklist

- [ ] Clean migration test passes.
- [ ] Tenant isolation matrix passes.
- [ ] Anonymous access tests pass.
- [ ] Role escalation tests pass.
- [ ] Revocation and expiry tests pass.
- [ ] Storage quarantine tests pass before media release.
- [ ] Privacy/export/deletion tests pass.
- [ ] Backup restore is demonstrated.
- [ ] Monitoring and cost limits are verified.
- [ ] Security review findings are resolved or explicitly risk-accepted by the accountable owner.

## 7. Current execution status

No ANi database has been provisioned for these tests. No test in this document should be reported as passed until it has run against an isolated, disposable ANi environment and its output has been retained.
