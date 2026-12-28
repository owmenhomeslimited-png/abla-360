# ABLA 360 TV — Security Architecture and Launch Plan

Status: design specification only. Nothing in this document is a deployed database schema, enabled account workflow, public upload service, or commercial commitment.

## 1. Release objective
Turn the static public TV and School Connect experience into a safe, affordable, multi-tenant Ghanaian creator, school and community network. Public visitors may discover approved public material without registering. Registration is required for publishing and engagement. A screen is not evidence that its feature is active.

The first live release must be narrow: verified adult creator accounts, approved channels, controlled media submissions, moderation and public playback. School and advertiser workflows follow only after the core controls pass isolated tests.

## 2. Non-negotiable boundaries
- No public pupil accounts, pupil profiles, pupil-to-pupil messaging or behavioural targeting from pupil records.
- No direct messages in the first release.
- Identifiable children may appear only where documented school and parent/guardian consent has been obtained, recorded, remains valid and can be withdrawn. Provide rapid takedown.
- Never expose student, guardian, staff, attendance, results, fees, payment, welfare or internal school records in public feeds, search, analytics or advertising.
- Public school profiles contain only school-approved public facts and school-approved contact routes.
- A parent enquiry is a separate opt-in lead, not a student admission record. It must not automatically create or update a pupil.
- No paid placement may permanently suppress the founding school or make another verified school undiscoverable. Sponsored placement is labelled, limited and rotated.
- No fake/sample posts, views, likes, ratings, enquiries or testimonials.
- No upload, public registration, comments, campaigns or payment collection until their individual release gates pass.
- Do not upgrade Supabase, add a paid media provider, or create recurring costs without an explicit budget decision.

## 3. Identity and role model
Authentication proves who signed in; it does not by itself prove that a person owns a school, channel or advertiser account.

Use trusted server-managed role and membership records. Never authorise with user-editable profile metadata or client-supplied role names.

Proposed identities:
- member: adult account holder with a verified email or phone and accepted platform terms.
- creator: member approved to submit content to one or more channels.
- channel owner: person or organisation responsible for a channel.
- school tenant: separately verified school organisation mapped to exactly one ABLA 360 tenant identifier.
- school member: account with an explicit membership row and narrow school role.
- advertiser: verified business organisation with campaign submission rights only.
- moderator: trained reviewer with content/report permissions but no school finance or pupil-record access.
- platform administrator: tightly limited operational role, protected by MFA and audited actions.

School roles are separate from global platform roles: school_owner, school_admin, school_editor, school_analyst. A person may belong to more than one school, but each request must be scoped to the selected membership and its tenant. Never rely on a user-provided tenant ID.

## 4. Proposed data boundaries
The following are logical domains, not approved migration names or deployed tables.

### Identity and membership
- tv_member_profiles: public-safe display name, handle, avatar reference, biography, visibility and lifecycle state. Do not copy private auth metadata into public fields.
- tv_organisations: organisation type, legal/verification state and responsible contact reference.
- tv_organisation_memberships: organisation ID, auth user ID, scoped role, status, inviter and audit timestamps.
- tv_channel_memberships: channel ID, user ID, channel role and status.

### Publishing
- tv_channels: owner organisation or creator, type, title, category, verification and publication state.
- tv_media_assets: private object key, owner, MIME type, byte size, duration, checksum, scan/transcode state, retention and deletion state.
- tv_posts: channel, caption, media reference, visibility, moderation state, author and publication timestamps.
- tv_post_versions: immutable or versioned content snapshots for moderation and audit.

### Engagement and safety
- tv_follows, tv_likes, tv_saves: unique actor/target pairs with abuse controls.
- tv_comments: post, author, body, parent reference, moderation state and timestamps.
- tv_blocks: actor/blocked account pair; block must suppress interactions and appropriate discovery.
- tv_reports: reporter, target, reason, evidence pointer, state and timestamps.
- tv_moderation_actions: reviewer, action, reason, policy code, target, timestamp and append-only audit fields.
- tv_appeals: appeal, reviewer assignment, decision and rationale.

### School Connect
- tv_school_public_profiles: one verified school organisation/tenant mapping, approved public details, levels, programmes, location, contacts, status and publication state.
- tv_school_entitlements: tenant-linked feature, quota, status, effective dates and entitlement audit history. A UI flag is never sufficient to grant access.
- tv_school_enquiries: opt-in parent contact request, selected school, consent text/version, minimal contact details, delivery state, retention deadline and deletion state.
- tv_school_analytics_daily: aggregated counts only, with minimum cohort thresholds where needed to reduce re-identification risk.

### Advertising
- tv_advertiser_accounts: verified business ownership and status.
- tv_campaigns: submitted creative, schedule, placement, targeting restrictions, price, payment verification and approval state.
- tv_campaign_events: impression/click accounting with anti-fraud controls and no pupil-derived targeting.
- Billing and settlement records remain separate from school fee ledgers; only approved platform accounting events may be exported to the platform's own finance process.

## 5. Tenant isolation and RLS contract
RLS is required on every exposed table. Policies must be table-specific and tested for anonymous users, ordinary members, creators, moderators, school users from tenant A, school users from tenant B, advertisers and platform administrators.

Required rules:
1. Anonymous reads are restricted to explicitly published, approved public projections. Never expose base draft, report, moderation, membership, enquiry or billing tables.
2. A school member can read or update only rows whose organisation membership is active and whose organisation maps to the row's tenant. Updates require both USING and WITH CHECK ownership predicates.
3. School analytics and enquiries are scoped to the same tenant. Cross-tenant reads and writes must fail even if a user guesses an ID.
4. Creator write access is limited to channels where the creator has an active membership. Creators cannot approve or publish their own pending content.
5. Moderators can access assigned moderation work only. They do not gain school membership, finance or pupil data access by virtue of moderator status.
6. Advertisers can manage only their own business account and draft campaign submissions. They cannot publish, approve or alter payment verification.
7. Platform administrator privileges are not represented by user-editable claims. Sensitive actions require a server-side role check, MFA and an audit record.
8. Every update policy includes both USING and WITH CHECK. Ownership and tenant identifiers cannot be reassigned by clients.
9. Public views must use PostgreSQL 15+ security_invoker=true or an equivalently reviewed safe projection. Views that bypass RLS must not be exposed to anon/authenticated.
10. Do not add SECURITY DEFINER functions in exposed public schema as a shortcut. Any truly necessary privileged function requires a fixed search_path, explicit auth/role checks, narrow grants, review and advisor/test evidence.

## 6. Media upload and playback
- Use a private quarantine bucket; no direct anonymous write access.
- Server-issued upload authorisation checks account state, channel membership, entitlement, quota, allowed type, maximum bytes and duration.
- Validate actual file signatures, not only browser MIME labels or filename extensions.
- Generate checksums; scan for malware and policy-violating material; strip unnecessary metadata such as GPS/EXIF before publication.
- Uploads remain private while queued, rejected or under appeal.
- A separate reviewer decision is required before an asset can enter the public delivery path.
- Public playback references only approved renditions. Prefer controlled signed URLs or a provider with documented privacy, deletion and cost behaviour.
- Define maximum upload size/duration, per-account and per-tenant quotas, retention, deletion, bandwidth alerts and a hard disable switch before enabling upload.
- Do not use a public bucket for quarantine. Do not store video bytes in Postgres.
- No video service or transcoding provider is selected or authorised by this document.

## 7. Child safety, moderation and appeals
- Initial creator registration is adult-only, subject to a clear age threshold and identity/contact verification suitable to the launch jurisdiction.
- No public pupil profiles or direct messages.
- Obtain and retain evidence of guardian and school permission for identifiable minors; consent must be specific to the intended public use and revocable.
- Offer visible report controls on every public post/channel and a block control for signed-in users.
- Moderation queue must support pending, approved, rejected, restricted, removed and appealed states.
- Moderators record a reason code and decision; high-impact actions require a second reviewer.
- Publish community rules, prohibited content categories, response targets, appeal process and emergency escalation contacts before launch.
- Keep moderation evidence private and retention-limited. Never publish reporter identities.
- Establish a documented child-safety escalation and rapid removal procedure before school media is accepted.

## 8. School verification and founding-school fairness
- Verify school identity and authority to represent it before a public profile can be published.
- Map the verified school to the correct ABLA 360 tenant using a trusted administrative process; never accept a tenant ID from a public form as proof.
- The school's authorised administrators control only their own approved profile, channel, enquiries and analytics.
- Public directory ranking uses relevance (location, school level, programmes and visitor intent); payment cannot buy permanent top placement.
- Sponsored content is labelled, capped and rotated under published rules.
- ABLA is shown as the disclosed founding school, with baseline presence and benefits to be defined in commercial terms before accepting competing-school subscriptions.
- Do not promise views, leads, admissions or revenue.
- A parent enquiry includes clear consent, purpose, privacy notice, contact preference and retention/deletion rules. Do not ask for pupil medical, fee or academic data.

## 9. Release sequence and acceptance gates
### Gate 0 — Static UX (current stage)
- Public TV, Creator Studio and School Connect information pages.
- No data collection, accounts, upload, public engagement or paid campaign.
- Verify navigation and deployment.

### Gate 1 — Identity and access in an isolated test project
- Authentication, adult-account policy, profile lifecycle, recovery and session handling.
- Trusted organisation, school and channel membership model.
- RLS policy matrix and automated cross-tenant negative tests.
- MFA and audited moderator/admin operations.
- No production migration until a disposable restore/clean-install test and backup/release review pass.

### Gate 2 — School profile publishing
- Verified school onboarding and tenant mapping.
- Approved public fields only; entitlement enforcement server-side.
- Preview/review/publish workflow and school-specific analytics isolation.
- No enquiries until consent, retention and delivery controls are tested.

### Gate 3 — Media submission and playback
- Private quarantine storage, quotas, actual file validation, scanning, metadata stripping, review queue, approved renditions, deletion and cost alerts.
- Moderation cannot be bypassed by changing a post's status from the client.

### Gate 4 — Social engagement
- Follow, like, save, comment, block and report.
- Rate limits, spam/abuse detection, moderation, privacy controls and account deletion.
- No direct messaging in the initial release.

### Gate 5 — Parent enquiries
- Explicit opt-in, privacy notice and minimal data.
- Verified delivery to school-approved contact, audit, retention and deletion.
- No automatic pupil creation or import.

### Gate 6 — Advertising and monetisation
- Advertiser verification, creative review, campaign approval, labelled placement, schedule, payment reconciliation, refund/dispute handling and revenue accounting.
- No advertising in private school-management or parent-record screens.
- No payment collection until financial, legal and operational reconciliation is approved.

### Gate 7 — Public launch
- Independent security review, RLS tests, moderation rehearsal, child-safety rehearsal, backup/restore evidence, cost budget, incident runbook, data export/deletion, support process and rollback plan.
- Gradual invitation-only launch before broad public registration.

## 10. Mandatory automated test matrix
For every exposed resource, test at minimum:
- anon: can read only approved public projection; cannot read drafts, pending content, profiles with private fields, memberships, reports, enquiries or campaigns.
- member A: cannot change another member's profile, post or engagement record.
- creator A: cannot publish or approve own pending post; cannot edit channel B.
- school tenant A: can manage only its own profile and channel; cannot read or mutate tenant B profile, enquiry, entitlement or analytics.
- school tenant B: reciprocal negative test against tenant A.
- moderator: can review assigned reports/posts but cannot read school fees, pupils, finance or unrelated tenant data.
- advertiser A: cannot access advertiser B campaigns, cannot self-approve or mark payment verified.
- suspended/deleted user: cannot create or change content; session revocation and token expiry behaviour are verified.
- malformed/oversized/unsupported upload: rejected before public visibility.
- rejected, removed, blocked and expired content: inaccessible through direct object URL and public API.
- consent withdrawn: affected identifiable-child content is promptly unpublished and deletion/retention workflow recorded.

Tests must assert zero cross-tenant rows, not merely that the UI hides them.

## 11. Operational readiness
Before each public release, retain:
- source commit and migration checksum;
- disposable restore/clean-install results;
- RLS and negative-test output;
- security advisor output and reviewed exceptions;
- backup ID, restore rehearsal and retention/expiry;
- media storage and bandwidth cost forecast;
- moderation rota, escalation contact and response targets;
- privacy/consent notices and retention schedule;
- deployment run and post-deployment smoke test;
- rollback/disable procedure.

## 12. Current truth
As of this specification:
- Public TV and Creator Studio are static interfaces.
- School Connect is a static founding-school directory preview.
- No real TV accounts, channel ownership, uploads, playback backend, social engagement, public school profiles, parent enquiry capture, advertiser campaigns or payments are activated.
- No TV-specific database migration, bucket or paid media service is authorised by this plan.
- Production ABLA 360 finance, pupil and staff data must remain isolated from public media features.
