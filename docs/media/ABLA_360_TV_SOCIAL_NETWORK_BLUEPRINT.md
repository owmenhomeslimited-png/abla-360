# ABLA 360 TV — Social Network Product Blueprint

## Product ambition
Build a community-first social video and media network inspired by familiar social platforms, but differentiated for Ghanaian creators, education, local communities and small businesses. Public discovery and viewing remain open without registration. An account is required to publish or interact.

## Product principles
1. Public-first discovery: anonymous visitors can browse and watch approved public content.
2. Creator ownership: people and organisations can build channels and manage their own content.
3. Trust before reach: identity, moderation, consent and reporting precede public uploads and comments.
4. Separate commercial activity: sponsored content is labelled; advertiser billing and school finance records are separate from creator engagement.
5. Privacy by default: never expose pupil, parent, guardian, staff, academic or fee records through public content.
6. Cost-aware delivery: media size, transcoding, bandwidth, retention and storage budgets must be understood before enabling uploads.

## School Connect & Growth (core commercial-school benefit)
ABLA 360 TV is also a public discovery and outreach channel for schools using the commercial ABLA 360 school-management platform. A subscribing school receives a verified public school presence as part of its defined subscription entitlement, subject to school verification, profile completion and publishing rules. This creates an additional benefit beyond internal administration software.

School capabilities:
- Verified public school profile: approved name, location, contact channels, levels, programmes, facilities and school description.
- School-owned public channel for approved photos, videos, events, educational content and achievements.
- Public school discovery with filters such as location, school level and programmes.
- Parent enquiry/contact action routed to school-approved contact details; no pupil or guardian database is exposed.
- Admission announcements and open-day/event notices, clearly identified as school information.
- School analytics: profile visits, content views, shares and enquiry counts, with privacy-respecting aggregated reporting.
- Optional enhanced promotion/featured placements for schools, clearly labelled as sponsored and subject to campaign approval.
- Entitlements are linked to the school's commercial ABLA subscription and verified tenant identity. A school must never gain access to another school's records, audience enquiries or analytics.

Commercial rules:
- Define exactly which profile, channel, publishing and analytics benefits are included in each school subscription tier before launch.
- Core verified profile and baseline discovery should be a meaningful subscriber benefit; paid boosts must be optional, transparent and labelled.
- Do not promise enrolment increases, guaranteed leads, reach or ranking. Report actual verified impressions, views and enquiries.
- School profile ownership and admin access belong to authorised school tenant administrators; staff permissions are delegated by the school.
- Enquiries are opt-in contact requests and must not be mixed into student admissions records until the school deliberately reviews and imports them.
- No sale of pupil/parent data, no targeting based on pupil records, and no commercial adverts inside fee, results, attendance or welfare screens.


## Founding-school protection and fair competition
Ampontuah Best Link Academy (ABLA), the school that originated the ABLA 360 platform, is the designated founding school. The product and commercial terms must recognise this founding contribution without making misleading promises or unfairly suppressing other schools.

Founding-school safeguards to be defined in the commercial terms before school subscriptions launch:
- Maintain an accurate, verified ABLA public school profile and channel, with a clearly disclosed founding-school designation.
- Include a baseline founding-school presence and agreed founding benefits without requiring ABLA to purchase its own standard subscriber package. Any enhanced paid campaign remains optional and separately accounted for.
- Do not allow paid placements to permanently displace ABLA's founding profile or make it undiscoverable. Sponsored placements must be labelled, limited, and rotated under published rules.
- Use relevance-based discovery (location, school level, programme and visitor intent), not pay-to-win rankings. Do not guarantee ABLA or any school a fixed number of views, enquiries or admissions.
- Keep other schools' campaigns out of ABLA's private parent portal, pupil records, results, attendance, fee/payment, welfare and internal management screens. Public TV placements remain on designated public discovery surfaces.
- Apply the same verification, content quality, child-safety and moderation standards to ABLA and every other school.
- Give each school control only over its own profile, channel, enquiries and analytics. Never expose one school's private operational data to another.
- Publish a clear founding-school benefit schedule and commercial placement policy before accepting money from competing schools; changes to founding benefits require documented governance and notice.

These are product and policy requirements for design and commercial review, not a claim that legal exclusivity or perpetual contractual rights already exist. Final benefits and duration must be written into the commercial subscription terms and approved before launch.

## Product modules
- Public discovery: home feed, category feeds, search, trending, channel pages, public video playback.
- Creator Studio: registration, profile/channel setup, upload queue, drafts, content status, analytics.
- School Connect & Growth: verified school profiles, school channels, school discovery, parent enquiries and subscriber visibility analytics.
- Social graph: follow/unfollow, likes, comments, saves, share links, block and mute.
- Trust & Safety: reports, moderation queue, appeals, content strikes, age/consent checks, audit trail.
- Business suite: verified business channels, clearly labelled sponsored posts, campaign scheduling, payment status and reporting.
- Administration: roles, review decisions, user support, abuse response, content takedown and audit logs.

## Access model
- Anonymous visitor: read published public profiles and content only.
- Registered member: profile, follow, like, save, comment and report, subject to rate limits and privacy settings.
- Creator: submit/edit own drafts and view own channel analytics; cannot self-approve public content.
- Moderator: review content/reports and take documented moderation actions; no finance permissions by default.
- School tenant administrator: manage only their school's verified public profile, authorised content and aggregate visibility/enquiry analytics according to subscription entitlements.
- Advertiser/business: manage own business profile and submit sponsored campaigns; no direct publishing of paid campaigns before approval and payment verification.
- Platform administrator: manage configuration and roles with audited, least-privilege access.

## Core data model (proposed, not deployed)
- tv_profiles: auth user identity, public handle, display name, avatar, biography, visibility and status.
- tv_channels: owner, channel type, title, category, verification and publication state.
- tv_media_assets: private storage object key, media type, byte size, duration, checksum, scan/transcode state and retention metadata.
- tv_posts: channel, caption, visibility, moderation state, publication timestamp and media reference.
- tv_follows, tv_likes, tv_saves: unique actor/target relations.
- tv_comments: post, author, body, moderation state, parent comment and timestamps.
- tv_reports, tv_moderation_actions: report reason, evidence pointer, reviewer, decision, rationale and audit metadata.
- tv_school_public_profiles: tenant-linked verified school identity, approved public details, location, levels, contacts and publication state.
- tv_school_entitlements: subscription-linked features, quotas, status, renewal window and entitlement audit history.
- tv_school_enquiries, tv_school_analytics: opt-in parent contact requests and privacy-respecting aggregate metrics, isolated by school tenant.
- tv_advertiser_accounts, tv_campaigns: business identity, creative, schedule, placement, price, payment verification and approval state.

## Security and moderation requirements
- Supabase Auth identity only; never trust user-editable profile metadata for authorisation.
- RLS enabled on every exposed table. Ownership checks must bind rows to auth.uid(); moderation/admin access uses trusted role records, not client claims.
- Public reads are limited to explicitly published and approved content. Drafts, pending, rejected and private assets remain inaccessible to anonymous users.
- Uploads go to private/quarantine storage first. Enforce allowed MIME types, file size, duration, quotas, malware/content scanning, and signed playback URLs where appropriate.
- Creator uploads never publish automatically. Moderation decisions are append-only/audited.
- Comments and engagement need rate limits, spam controls, block/report flows and abuse handling.
- Child-safety controls: no open direct messaging in initial release; no public pupil profiles; documented guardian/school consent for identifiable minors; rapid takedown process.
- Advertisements are clearly labelled and reviewed; exclude sensitive pupil, academic, fee and payment screens.
- No fake/sample engagement metrics or seeded public posts.

## Delivery stages
1. UX foundation: public discovery and Creator Studio information (static, no data collection).
2. School Connect foundation: school profile/channel UX, subscription entitlements, public discovery and parent enquiry journey.
3. Identity and profiles: auth, verified handles, channel applications, role model and account recovery.
4. Secure media pipeline: private quarantine storage, limits, validation, review queue and approved playback.
5. Social graph: follows, likes, saves, comments, sharing, blocking and reporting.
6. Discovery quality: search, categories, trending and transparent recommendation signals.
7. Business and monetisation: verified business channels, sponsored campaigns, payment reconciliation and revenue reporting.
8. Reliability: monitoring, backups, abuse response, data export/deletion, cost controls and incident runbooks.

## Explicit launch gates
Do not enable user uploads, public comments, paid campaigns or public creator registration until the corresponding auth/RLS/storage/moderation/privacy/cost controls have passed isolated tests and a reviewed release. Do not apply production schema migrations or activate paid storage/services as part of the static UX stage.
