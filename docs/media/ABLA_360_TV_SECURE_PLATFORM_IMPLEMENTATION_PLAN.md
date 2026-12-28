# ABLA 360 TV — Secure Platform Implementation and Release Plan

**Status:** Engineering specification only. Nothing in this document is deployed as a database schema, policy, storage bucket, account workflow, payment integration or public feature.

## 1. Release objective

Move from the static public TV / Creator Studio / School Connect experience to a secure, affordable, moderated Ghana-focused creator and school-discovery service without putting ABLA's school-management operations at risk.

The public service must remain logically separate from pupil records, attendance, assessment, fee collection, staff records and school accounting. The first live release should prove identity, channel ownership, safe publishing and public playback before social interactions or advertising are introduced.

## 2. Tenant and identity model

### Identity
- Supabase Auth is the sole authentication identity source. Every user-owned row references `auth.users.id`.
- Public profile fields are stored separately from authentication metadata. Client-editable user metadata is never an authorisation source.
- Use a private membership/role table for platform-level roles and a tenant membership table for school/business memberships.
- A person may belong to more than one tenant; membership in one school never implies membership in another.
- Role assignment, suspension, verification, moderation decisions and entitlement changes are server-controlled and audited.

### Tenant boundary
- Every school-owned object carries a non-null `tenant_id` and, where appropriate, a `channel_id`.
- The database must verify that the channel, profile, post, enquiry and analytics row all belong to the same tenant.
- Tenant ownership is derived from trusted membership rows, not a client-supplied tenant identifier or profile field.
- Public reads use a narrow published projection/view containing only fields explicitly approved for public release.
- School administrators can manage only their tenant's profile, channel, content submissions, enquiries and aggregate analytics.
- Platform moderators receive only the access needed for review; they do not inherit school finance or pupil-record access.

## 3. Proposed logical data domains

These are design names, not instructions to create production tables.

| Domain | Core records | Boundary |
|---|---|---|
| Identity | public profiles, private memberships, account status | user identity and role separation |
| Channels | channels, channel members, verification history | personal, school or business owner |
| School Connect | public school profile, programme tags, public contacts, entitlement history | one school tenant per record |
| Media | media asset metadata, quarantine state, processing jobs | private object keys; no public bucket |
| Publishing | posts, captions, visibility, moderation state | draft/pending/published lifecycle |
| Engagement | follows, likes, saves, comments, blocks | actor and target ownership checks |
| Trust & safety | reports, moderation actions, appeals, audit log | append-only decisions |
| Enquiries | parent contact request, consent, delivery status | opt-in, routed to one school |
| Advertising | advertiser, campaign, creative, approval, schedule, payment reference | separate commercial ledger |
| Analytics | daily aggregates and event counters | tenant-scoped, privacy-minimised |

Avoid storing pupil names, admission numbers, class lists, guardian contact books, fee balances, attendance or academic results in the public-media data domain.

## 4. RLS and permission design requirements

Before any table is exposed through the Supabase API:

1. Enable RLS and test the anonymous, authenticated, tenant-member, moderator and platform-admin contexts.
2. Revoke broad default exposure only through a reviewed, table-by-table privilege plan; do not apply blanket grants or revokes to existing ABLA tables.
3. Anonymous users may select only explicitly published public projections and approved media delivery metadata.
4. Authenticated users may update only their own editable profile fields and their own eligible drafts.
5. Tenant administrators may modify records only where a trusted active membership grants the exact capability for that tenant.
6. Moderators may review and transition content through narrow server-side functions; they must not be able to rewrite creator ownership or school tenant ownership.
7. No client may directly write moderation decisions, role assignments, verification outcomes, payment status, subscription entitlements or audit events.
8. Use server-side RPCs for multi-record transitions. Validate actor, object ownership, tenant consistency, allowed state transition and idempotency inside the transaction.
9. Add negative tests: tenant A cannot read or change tenant B's drafts, enquiries, media, channel members or analytics; a creator cannot approve their own content; an anonymous user cannot fetch private media.
10. Keep existing ABLA 360 roles and operational tables unchanged until compatibility and privilege impacts are separately assessed.

## 5. Content and media lifecycle

Required state machine:

`draft → submitted → quarantined → reviewed → approved → published`

Alternative terminal or holding states: `rejected`, `withdrawn`, `suspended`, `removed`.

- Uploads must enter a private quarantine bucket, never a public bucket.
- Validate actual file signature as well as declared MIME type; enforce file size, duration, resolution and per-account quota.
- Calculate a checksum and record uploader, tenant/channel, object key, consent attestation, timestamps and processing status.
- Scan files and create safe playback renditions before approval. Never expose original quarantine object keys to public clients.
- Public playback must use only approved renditions. Signed URLs or a controlled delivery layer must respect publication state and takedowns.
- Provide a fast disable/takedown path that prevents new playback while preserving the evidence and audit history required for review.
- Set retention and deletion rules for rejected uploads, abandoned drafts, removed posts and derived renditions.
- Do not enable video uploads until storage, transcoding, egress, backup and moderation costs are priced and capped.

## 6. Child safety and school publishing

- No open direct messages in the first release.
- No public pupil accounts, searchable pupil profiles or public pupil directories.
- Identifiable children may appear only where the school has recorded the required parent/guardian consent and the content has passed review.
- Provide a school-level consent register and a content-to-consent reference; do not place consent evidence in public metadata.
- Provide reporting, blocking, takedown escalation and a documented response owner.
- Exclude private parent portal, attendance, welfare, results, fee and payment screens from all public advertising placements.
- Do not use pupil data for ad targeting, recommendation ranking or sale.
- Public school profile contacts must be specifically approved for publication by the school.

## 7. School Connect rules

- A school public profile is created only after tenant verification and an authorised administrator's approval.
- Subscriber benefits are resolved from a server-controlled entitlement record with effective dates and audit history. A client cannot grant itself a premium feature.
- Baseline profile and discovery benefits must be defined in the commercial schedule before subscriptions are sold.
- ABLA is identified as the founding school. The founding benefit schedule and fair-placement rules must be documented before competing school campaigns are accepted.
- Discovery ranking should consider relevance (location, level, programme and search intent). Paid placements are clearly labelled, capped and rotated; payment must not permanently hide organic results or displace ABLA.
- Parent enquiry is an explicit opt-in request. Collect only the contact details and message needed to respond, show a privacy notice, and route it only to the selected school.
- Enquiries must not automatically create pupil/admission records. The school decides whether to follow up or import an enquiry through its own controlled workflow.
- Analytics are aggregate and tenant-isolated; do not expose individual visitor identities to schools.

## 8. Social interactions and abuse controls

Introduce only after safe publishing is stable:
- Unique constraints prevent duplicate likes/follows/saves.
- Comment creation has length limits, rate limits, spam detection and block checks.
- Users can report posts, comments, channels and accounts with a defined reason set.
- Blocking must suppress unwanted interactions and content visibility according to the published policy.
- Moderation actions record actor, target, reason, evidence pointer, action, timestamp and appeal outcome.
- No fake engagement, purchased views, fabricated trending counts or seeded public posts.
- Trending and recommendations must use genuine, abuse-filtered activity and explainable signals.

## 9. Advertising and money movement

Advertising is a later release, not part of the first public creator launch.

- Verify advertiser identity and business contact details.
- Campaign submission, creative review, schedule, placement and payment verification are separate states.
- Sponsored content must be labelled at the point of display.
- A campaign cannot run until approval and confirmed payment state are recorded by trusted server-side processing.
- Advertising revenue is recorded separately from tuition, school shop sales and school operating income.
- Never mark a campaign paid from a client callback or screenshot.
- Do not connect mobile money, card processing or paid promotion until fees, refunds, reconciliation, charge disputes, tax/accounting treatment and operational ownership are documented.

## 10. Cost controls before media launch

Produce a monthly model for:
- original uploads and retained renditions,
- storage growth and backups,
- video processing/transcoding,
- bandwidth and public playback egress,
- moderation and support workload,
- analytics/event volume,
- third-party scanning or delivery services.

Initial launch should use conservative file limits, upload quotas, retention rules, maximum playback rendition sizes, daily usage alerts and an emergency upload-disable switch. Keep the public static pages available if uploads are paused. No paid plan or external service is to be activated without an explicit budget decision.

## 11. Required test matrix

| Test actor | Expected allowed | Expected denied |
|---|---|---|
| Anonymous visitor | read published public profile/post | drafts, private media, enquiries, analytics |
| Creator | manage own profile and drafts | approve own content, edit another creator's data |
| School admin A | manage school A profile/content/enquiries | read or alter school B records |
| School admin B | manage school B profile/content/enquiries | read or alter school A records |
| Moderator | review assigned public submissions and reports | change tenant ownership, access pupil/finance data |
| Advertiser | manage own campaign submission | self-approve or self-mark paid |
| Suspended user | limited account recovery/report path | publish, comment, follow or upload |
| Platform admin | audited platform operations | bypass audit or use school operational data without a separate authorised role |

Tests must include SQL-level RLS assertions, API-level checks, storage object access, state-transition tests, concurrency/idempotency and a disposable database restore.

## 12. Release sequence and gates

### Stage A — static experience
Complete public TV, Creator Studio information and School Connect information pages. No public data collection. This stage is complete in source; Pages deployment must be confirmed for each merge.

### Stage B — identity and channel ownership
Design and test auth, profiles, tenant memberships, role assignment, channel ownership and account recovery on a disposable project. Gate: tenant-isolation tests pass.

### Stage C — verified School Connect profiles
Add school verification, public profile approval, subscriber entitlements and public projections. Gate: school A/B isolation, public-field allowlist and entitlement-negative tests pass.

### Stage D — moderated media
Add private quarantine, validation, scan, review queue, approved playback and takedown. Gate: storage access tests, cost caps, consent workflow and moderation staffing are ready.

### Stage E — social graph
Add follows, likes, saves, comments, blocks and reports with rate limits. Gate: abuse, spam, block and moderation tests pass.

### Stage F — commercial advertising
Add verified advertiser accounts, campaign review, payment reconciliation, labelled placements and separate financial reporting. Gate: documented pricing, refunds, accounting and operations.

### Stage G — public launch
Use a limited invite cohort, monitor abuse and costs, exercise takedown and restore procedures, then expand gradually.

## 13. Production change-control rules

- No production migration until the exact migration has been reviewed, run on a disposable restore, tested against existing ABLA data and backed by a fresh verified backup.
- Do not edit or rewrite the historical migration ledger to make a deployment appear clean.
- Do not change existing staff roles, pupil data, fee balances, financial journals, storage policies or authentication settings as part of TV development.
- No automatic Supabase plan upgrade, paid media provider, payment processor or ad campaign activation.
- Every release must record commit, migration version (if any), test evidence, deployment status, rollback/disable path and live verification.
- A feature is not complete merely because code is merged. Report separately: merged, deployed, backend activated, and live-verified.

## 14. Current implementation truth

At the time this plan is authored:
- Public TV, Creator Studio and School Connect are static information/UX pages.
- There is no live public video feed or player backend.
- There are no public creator accounts, uploads, likes, comments, follows or real search service.
- School verification, tenant profiles, parent enquiries and subscriber entitlements are not activated.
- Advertiser onboarding, payments and campaign serving are not activated.
- Existing ABLA 360 pupil, staff and finance operations remain outside this TV foundation.

This distinction must remain visible in release notes and user-facing status reports.
