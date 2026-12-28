# ANi Platform Foundation — Architecture and Security Contract

**Status:** Design specification only. Not a production schema or deployment instruction.
**Brand:** ANi (working brand; legal clearance outstanding).

## 1. Purpose and release boundary

Define a safe, platform-independent foundation for a global social, video, live and AI product. ANi is one connected platform. Social, Video, Live and AI Studio are product areas, not separate brands.

This specification does not authorise or perform production database changes. Do not apply it to ABLA 360's production Supabase project. Implementation must begin in a disposable isolated development project with synthetic data, tested migrations and a documented rollback/restore procedure.

Not enabled by this specification: public registration, public publishing, media uploads, live broadcasts, AI generation, paid providers, advertising, payments, or public messaging.

## 2. Core domain model

Use UUID primary keys, UTC timestamps, explicit lifecycle states and immutable audit events. Keep brand strings out of database identifiers and provider-specific code.

### Identity and organisations
- `accounts`: platform identity and account lifecycle; one person may belong to multiple organisations.
- `profiles`: public-facing display profile, locale and optional avatar reference. Private contact and verification data must live separately.
- `organisations`: organisation record with type enum: school, business, community, creator-team, non-profit, other.
- `memberships`: account-to-organisation relationship, role, status, invitation metadata and effective dates.
- `role_assignments`: scoped permissions; never trust client-supplied role labels.
- `verification_cases`: restricted evidence metadata and review state; uploaded identity evidence must not be public.

### Publishing and discovery
- `channels`: organisation or creator-owned publishing spaces.
- `content_items`: draft and approved content metadata; type enum: text, image, video, event, announcement.
- `content_assets`: references to quarantined or approved media objects; no public bucket by default.
- `content_revisions`: version history for edits and moderation review.
- `content_publications`: explicit publication state, audience and scheduled/expiry timestamps.
- `topics`, `content_topics`, `follows`, `saved_items`: discovery and user preferences.
- `engagement_events`: genuine reactions and views with abuse controls; never seed fake engagement.

### Trust, safety and governance
- `reports`: user reports with reason, target, status and restricted reporter identity.
- `moderation_cases`: review assignment, action, evidence references and appeal linkage.
- `moderation_actions`: append-only action history.
- `appeals`: independent review path and outcome.
- `consent_records`: purpose-specific, versioned consent; include guardian/school authorisation only where applicable.
- `audit_events`: append-only security and administrative event log, with actor, scope, action, timestamp and correlation ID.

### Product preferences and localisation
- `account_preferences`: locale, accessibility and notification preferences.
- `translations`: reviewed text/caption/metadata translations with source locale, target locale and provenance.
- Store original content separately; translation never silently overwrites source material.

### Later gated capabilities
- `live_sessions`, `live_moderators`, `live_incidents`: only after broadcaster verification, moderator controls, emergency stop, incident response and cost limits exist.
- `ai_jobs`, `ai_outputs`, `ai_usage_ledger`: only after private-draft workflow, explicit billable confirmation, quotas, provider kill-switch, provenance labels and abuse controls exist.
- `advertiser_accounts`, `ad_campaigns`, `ad_reviews`: only after clear labelling, approval, billing controls and exclusion of sensitive school/pupil data from targeting.

## 3. Tenant and access boundaries

1. Every organisation-owned row carries a non-null `organisation_id`; ownership is derived from authenticated membership, not request payload.
2. Enable row-level security on every user-accessible table. Default policy is deny.
3. Public reads use a separate, minimal publication projection/view containing only approved fields from currently published content. Never expose base tables as public discovery APIs.
4. Private profile data, verification evidence, consent records, reports, moderation notes and audit logs are never publicly readable.
5. Organisation members can access only rows within organisations where they have an active membership and the required scoped permission.
6. A school tenant is not a platform-wide authority. School roles do not grant access to other schools or unrelated personal accounts.
7. Service credentials remain server-side; never embed service-role keys in browser/mobile clients.
8. Storage objects begin in a private quarantine area. Upload completion does not imply publication. Scan, validate, transcode and moderate before approved delivery.
9. Use signed, short-lived media access for restricted objects. Public assets must be separately approved and stripped of sensitive metadata.
10. Administrative overrides require a reason, least privilege, time-bounded access and an audit event.

## 4. Minor and school safeguards

- No public pupil accounts or direct messages in the initial release.
- Do not publish identifiable minors without purpose-specific, documented parent/guardian and school authorisation.
- Never expose pupil lists, guardian contacts, attendance, results, fee balances, payments, welfare records or staff-private data in public discovery.
- Do not use pupil data or inferred sensitive attributes for advertising or recommendation targeting.
- School pages publish only content explicitly approved by an authorised school publisher.
- Private school-management systems and ANi public community surfaces must remain separate security domains.

## 5. Publication state machine

Allowed lifecycle:
`draft -> submitted -> under_review -> approved -> scheduled -> published -> expired/withdrawn`

Additional terminal or corrective states: `rejected`, `removed`, `archived`.

- Only a trusted server-side transition may approve or publish.
- The publisher must hold a current scoped permission.
- Scheduled publication rechecks moderation status, consent, ownership and expiry at execution time.
- Edits to published material create a revision and return the changed revision to review where required.
- Removal immediately invalidates public projections and media delivery references.

## 6. Required negative security test matrix

Run against a disposable environment with synthetic tenants A and B. Each test must assert denial or zero rows, not merely a successful HTTP response.

| Test | Attempt | Expected result |
|---|---|---|
| Cross-tenant read | Tenant A member selects tenant B private content | Denied / zero rows |
| Cross-tenant write | Tenant A member inserts or updates a row with tenant B organisation ID | Denied |
| Role escalation | Ordinary member submits owner/admin role in request body | Denied; role remains unchanged |
| Unauthenticated access | Anonymous client reads private tables | Denied |
| Public draft access | Anonymous client queries a draft or under-review item | No row returned |
| Unapproved media | Client requests quarantine object URL | Denied |
| Private profile leakage | Public projection is queried for contact/verification fields | Fields absent |
| School data leakage | Public API attempts pupil, guardian, attendance, result or fee access | Denied; no data returned |
| Moderation privacy | Reporter or ordinary publisher reads internal case notes | Denied |
| Audit tampering | Client attempts update/delete of audit event | Denied |
| Revoked membership | Former member reuses previous access token after revocation | Access denied after documented token/session invalidation |
| Unapproved publication | Client attempts direct state change to published | Denied |
| Expired publication | Public projection queries expired item | No row returned |
| AI billing bypass | Client starts billable generation without explicit confirmation/quota | No provider call; denied |
| Live safety bypass | Unverified account attempts to start a public live session | Denied |

Also test database functions, storage policies, RPC endpoints, edge functions, search indexes, exports and caches for the same tenant boundaries.

## 7. Operational readiness gates

Before any real users:
- Isolated development and staging environments with separate credentials.
- Migration review, clean-install test, upgrade test, backup and restore rehearsal.
- Automated RLS tests and cross-tenant negative tests in CI.
- Rate limits, abuse detection, account recovery and secure session handling.
- Moderation staffing, reporting, appeals, incident response and escalation runbooks.
- Data retention, deletion, export and privacy notices.
- Cost budgets and hard kill-switches for media, AI and live workloads.
- Accessibility, mobile performance, localisation QA and security review.
- Independent review of child-safety and school-publishing controls.

## 8. Implementation sequence

1. Build schema and RLS only in a disposable isolated project with synthetic test data.
2. Add CI checks for migrations, policy tests and negative cross-tenant cases.
3. Implement private account/profile and organisation membership flows behind feature flags.
4. Add draft-only content workflow and private media quarantine.
5. Add moderation and approved public projection before any public publishing.
6. Pilot with invited adults and approved school representatives; minors remain excluded from public accounts.
7. Consider live and AI features only after their separate readiness gates are met.

## 9. Acceptance criteria for the foundation

- A clean isolated database can be created from versioned migrations.
- Every tenant-owned table has an explicit organisation boundary and RLS policy.
- All negative tests above pass in CI.
- No public route returns drafts, private identity data or school-management records.
- Audit records are append-only for application roles.
- No production ABLA 360 resource, secret, schema or data is referenced by ANi.
