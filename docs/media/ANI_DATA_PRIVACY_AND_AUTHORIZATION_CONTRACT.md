# ANi Data, Privacy and Authorisation Contract

**Status:** Architecture specification only — not a deployed schema  
**Version:** 1.0  
**Scope:** ANi platform foundation

## 1. Non-negotiable boundaries

1. ANi must have its own application environment, database, authentication configuration, object storage, secrets, backups, monitoring and billing limits.
2. No ABLA 360 pupil, guardian, staff, attendance, assessment, fee, payment, welfare or school-operational data may be copied into ANi.
3. No TONMA customer, seller, order, payment or marketplace data may be copied into ANi.
4. Every organisation-owned record must have an explicit organisation scope. Membership in one organisation grants no access to another.
5. Deny by default. Missing, malformed, expired or ambiguous permission results in denial.
6. Public discovery exposes only fields explicitly approved for public display.
7. Use synthetic adults and fictional organisations in development and tests.
8. Brand labels remain configurable; do not make the current working name a permanent database identifier.

## 2. Identity and tenancy model

The platform has global user identities and separately scoped organisation memberships.

- **User:** one authenticated human identity; may participate in social features and belong to several organisations.
- **Profile:** public-facing and private attributes are separated.
- **Organisation:** a school, business, creator team, community operator or other approved entity.
- **Membership:** relationship between a user and an organisation, including status and scoped roles.
- **Role:** a named capability bundle, never a substitute for checking organisation scope.
- **Service identity:** a non-human workload identity with narrowly scoped permissions.

Every organisation-owned record carries an organisation identifier. The server checks active membership against the target record on every request. Never trust an organisation identifier, role or verification state supplied by a client.

## 3. Logical data domains

These are conceptual entities, not executable SQL. Concrete types, indexes, constraints and deletion behaviour require reviewed implementation.

### Identity and access
- users: internal identifier, authentication subject reference, account status and timestamps.
- profiles: user identifier, display name, handle, avatar reference, biography and visibility.
- profile_private: restricted contact, age-assurance and recovery attributes; never exposed through public APIs.
- organisations: identifier, type, display name, verification status and lifecycle state.
- memberships: organisation, user, membership status, accepted/revoked timestamps.
- role_assignments: organisation, user, role key, grantor, expiry and revocation metadata.
- consent_records: subject, purpose, notice/version, consent status, evidence reference, timestamp, expiry and withdrawal timestamp.
- age_assurance_records: minimal assurance outcome, method/provider reference, policy version and retention deadline. Avoid identity-document storage unless separately approved.

### Social and community
- posts: author, visibility, publication state, content reference, timestamps and optional organisation scope.
- post_revisions: versioned edits and moderation history.
- comments: post, author, visibility/state and timestamps.
- reactions: user, target and reaction type; enforce uniqueness rules.
- follows: follower/followed identifiers and state.
- communities: owner, visibility, rules version and status.
- community_memberships: community, user, role and state.
- reports: reporter, target, category, evidence reference, status and handling timestamps.
- moderation_cases: restricted case metadata, assigned reviewer, decision, appeal status and audit references.
- blocks: blocker and blocked user identifiers, enforced in visibility and interaction checks.

### Media and creator tools
- media_assets: owner, storage key, media type, size, checksum, scan/processing status, visibility and retention state.
- media_derivatives: source asset, derivative key, processing profile and status.
- creator_channels: owner, display metadata, visibility and verification status.
- playlists and playlist_items: owner and ordered references to approved media.
- copyright_cases: claimant, asset reference, notice status, response and resolution metadata.

Uploads begin in private quarantine. Only validated, scanned, policy-approved and processed assets can be published. No unrestricted public upload bucket.

### Trust, operations and configuration
- audit_events: actor/service, action, target, organisation scope, timestamp, request correlation ID and outcome. Never log passwords, tokens or unnecessary personal data.
- feature_flags: feature key, environment, rollout scope, enabled state and change metadata.
- rate_limit_events: pseudonymous subject/key, action bucket and time window with retention limits.
- notification_preferences: user, channel, purpose and preference state.
- data_subject_requests: request type, verification state, status, deadline and completion evidence.
- security_incidents: severity, affected service/data categories, response owner, timeline and closure evidence.

Messaging, payments, advertising, AI jobs and live-stream records are outside the first-release schema. Each needs a separate design, threat review, consent and retention rules, cost controls and release gate.

## 4. Organisation roles and capability model

Suggested roles are scoped to one organisation.

| Role | Intended capabilities |
|---|---|
| owner | Manage organisation settings and membership; cannot bypass platform safety controls |
| admin | Manage approved operations and members within granted scope |
| publisher | Create and manage approved organisation content |
| moderator | Review reports and moderate within assigned scope |
| analyst | Read explicitly approved aggregate analytics; no private user records |
| member | Use member-only features granted by the organisation |
| viewer | Read approved organisation content only |

Platform trust-and-safety staff use a separate privileged access path, just-in-time elevation, reason capture, audit logging and periodic review. Support staff do not silently inherit organisation-owner permissions.

Every authorisation decision checks:
- authenticated subject is valid and active;
- requested action is allowed for the role;
- membership is active and not expired or revoked;
- membership organisation matches the target record;
- target state permits the action;
- privacy, age, consent and moderation restrictions are satisfied.

## 5. Row-level and service authorisation rules

Apply equivalent controls at database and trusted service/API layers. Client-side hiding is not security.

| Data area | Anonymous/public | Signed-in user | Organisation member | Elevated reviewer |
|---|---|---|---|---|
| Public profile | Approved public fields only | Same | Same | Restricted support access only when justified |
| Private profile/contact | Deny | Own record only | Deny by default | Just-in-time, audited access |
| Organisation profile | Approved public fields | Approved public fields | Scoped member fields | Audited support access |
| Memberships/roles | Deny | Own membership summary | Own organisation scope as role permits | Just-in-time audited access |
| Posts/comments | Published and audience-authorised only | Audience-authorised | Organisation scope as role permits | Assigned moderation case only |
| Quarantined media | Deny | Own upload status only | Own organisation upload status | Assigned moderation/security scope |
| Reports/cases | Deny | Own report status only | Deny unless explicitly assigned | Assigned case only |
| Audit events | Deny | Deny | Deny by default | Narrow audited operational access |
| Consent/age assurance | Deny | Own status and controls only | No underlying evidence | Restricted purpose-bound access |

Implementation requirements:
- Keep private data in non-public schemas/tables and service-only operations.
- Enable row-level security on every user- or organisation-scoped table before API exposure.
- Add explicit policies for SELECT, INSERT, UPDATE and DELETE; no broad authenticated-user access policy.
- Ensure views, RPCs, background jobs, exports and storage access preserve scope.
- Use server-controlled claims or membership lookups. Never trust client-supplied role, user ID, verification or consent state.
- Revoke membership immediately and ensure existing sessions cannot preserve stale access.
- Test anonymous access, direct API calls and guessed object identifiers.
- Document soft deletion, legal retention and eventual purge rules.

## 6. Child safety and school safeguards

- No public pupil accounts or pupil-to-pupil direct messaging in initial releases.
- No public profiles for minors by default.
- Identifiable minors in media require documented, purpose-specific parent/guardian consent and organisation approval.
- Never expose a child's school, class, timetable, attendance, academic performance, fee status, guardian contact or welfare information.
- Never use school operational records for advertising targeting, commercial personalisation or model training.
- School Connect uses approved public school content and aggregate insights only; no pupil-level records.
- Reporting, blocking, moderation escalation and takedown paths must exist before public publishing.
- Age-appropriate access and guardian workflows require jurisdiction-aware legal and product review.

## 7. Data classification and handling

| Classification | Examples | Minimum handling |
|---|---|---|
| Public | Approved posts, public organisation details | Publish only after visibility and moderation checks |
| Internal | Feature configuration, non-sensitive operational metadata | Authenticated staff/service access |
| Confidential | Private profiles, membership details, unpublished drafts | Least privilege, encryption, access logging |
| Restricted | Age/consent evidence, reports, incidents, sensitive media | Separate access path, purpose limitation, short retention where possible |

Encrypt in transit and at rest. Keep secrets in managed secret storage, never in source control, browser bundles, logs or fixtures. Define retention and deletion schedules before collecting each data category. Backups must be access-controlled and restore-tested; document backup expiry behaviour for deletion requests.

## 8. Threat model

| Threat | Required mitigation |
|---|---|
| Cross-organisation leakage | Organisation-scoped policies; tenant A/B negative tests; server-side membership checks |
| Insecure object reference | Authorise every object lookup and storage key; opaque IDs are defence-in-depth only |
| Privilege escalation | Server-owned roles; constrained grants; re-authentication for sensitive actions; audit |
| Stolen session/token | Short-lived access, secure refresh, revocation and rate limits |
| Malicious uploads | Quarantine, type/size validation, malware scanning, metadata stripping and safe transcoding |
| Harassment/harmful content | Reporting, blocking, moderation queue, appeals and incident response |
| Scraping/spam | Rate limits, abuse detection, graduated friction and monitoring |
| Insider misuse | Least privilege, just-in-time access, reason capture, audit and review |
| Cost exhaustion | Per-user/org quotas, upload limits, AI/live kill switches and spend alerts |
| Supply-chain compromise | Dependency review, reproducible builds, secret scanning and vulnerability response |

## 9. Release gates

A release is blocked until all applicable evidence exists:
- Separate ANi development and staging resources are confirmed.
- A clean-environment migration applies from zero.
- Policy tests prove cross-tenant and unauthorised access is denied.
- Anonymous and unauthenticated API paths are tested.
- Authentication recovery, session revocation and role changes are tested.
- Upload quarantine and failure handling are tested before media is enabled.
- Moderation, reporting, blocking, appeals and incident ownership are operational before publishing.
- Consent, age assurance, retention, export and deletion are reviewed.
- Backup restoration and rollback/disable procedures are demonstrated.
- Monitoring, rate limits, cost caps and emergency feature switches are active.
- Accessibility and mobile usability checks are complete.
- Legal review covers launch jurisdictions, privacy, minors, copyright and platform terms.

## 10. Build sequence

1. Create a separate ANi source repository and isolated development environment.
2. Implement identity, profile separation, organisations, memberships, scoped roles and audit events.
3. Add automated policy tests before social features.
4. Add reporting, blocking, moderation and appeals before invited adult publishing.
5. Add quarantined media and creator tools only after upload-security gates pass.
6. Design messaging, AI, live, advertising and payments as separate reviewed capabilities.

## 11. Explicit non-goals

This document does not create tables, configure authentication, enable public registration, create storage buckets, process personal data, authorise paid services or declare ANi production-ready. It is a reviewable contract for future implementation.
