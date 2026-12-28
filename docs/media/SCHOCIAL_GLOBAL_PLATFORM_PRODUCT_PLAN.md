# Schocial — Global Platform Product Plan

Status: product and engineering plan only. This document does not activate accounts, uploads, public publishing, live streaming, AI generation, translation services, advertising, payments or paid infrastructure.

## 1. Product direction

Schocial is a global social, video and creator platform for people, creators, families, organisations, schools and businesses. Education is an important founding community, not the limit of the product.

Temporary brand: Schocial. Naming and final brand clearance are deferred; product architecture must avoid hard-coding the brand into data models, URLs, provider integrations or irreversible identifiers.

Product promise: discover, create, watch, communicate and connect across communities and languages.

Core principles:
- Open public discovery: visitors can browse approved public content without an account.
- Participation with trust: accounts, identity checks, permissions, moderation and abuse controls precede publishing and engagement.
- Universal access: interface localisation and Unicode are foundational; translation and speech capabilities expand by language quality and provider coverage.
- Creator choice: users retain control of drafts, publication, audience and deletion.
- Safety by design: adults-only creator launch initially; no public pupil accounts or direct messaging in the first release.
- Privacy separation: no ABLA 360 pupil, guardian, staff, attendance, academic, fee, payment or welfare records enter public Schocial systems.
- Cost transparency: no paid media, AI, translation or streaming service without budgets, quotas, alerts and a disable switch.
- Honest product states: never display invented users, views, likes, comments, live audiences or generated content.

## 2. Audience and product areas

One platform with shared identity and navigation, but permission-separated workspaces:

- Social: profiles, public posts, photos, stories, follows, saves and moderated comments.
- Video / Schocial TV: short and long videos, creator channels, playlists and discovery.
- Live: scheduled and live broadcasts, event pages, viewer playback and moderated interaction.
- AI Studio: prompt-to-video, image-to-video, script/storyboard assistance, captions, voiceover, translation and editing assistance.
- Languages: localised interface, translated public text, subtitles, captions, speech-to-text and voiceover where supported.
- Communities: interest-based spaces and organisation-led communities, with clear owners and moderators.
- Business: verified business profiles and clearly labelled advertising, introduced only after advertiser review and billing controls.
- Schools: verified school profiles and approved channels, opt-in enquiries and subscriber benefits. Schools are one organisation type, not the whole network.

## 3. Navigation concept

Mobile-first primary navigation:
1. Home — personalised feed with clear following/discovery controls.
2. Explore — search and discovery across people, channels, topics, videos and organisations.
3. Create — post, photo, video, schedule live event or open AI Studio.
4. TV — dedicated video viewing and creator channels.
5. Profile — personal account and creator/organisation switching where authorised.

Secondary destinations: Notifications, Saved, Communities, Business tools, School Connect, Settings, Language and Safety Centre.

Live broadcasts appear in Explore/TV and relevant followed-channel surfaces; do not force unsolicited autoplay with sound.

## 4. Multilingual foundation

Treat language as a platform capability, not a premium-only gate.

Data and application requirements:
- Store text as Unicode; use UTF-8 end to end and locale-aware sorting/search.
- Store a user's preferred interface locale separately from each post's detected or author-declared content language.
- Keep original text immutable; store translations as separate, attributed versions with provider/model, locale, timestamp and review status.
- Always make the original available and label machine translations.
- Allow users to correct or report poor translations.
- Support right-to-left layout for applicable scripts and locale-aware dates, numbers and pluralisation.
- Search should support language-aware tokenisation and, where available, transliteration and cross-language discovery.
- Do not claim every language has equal translation, speech recognition or voice quality. Maintain a capability matrix with tested quality levels.
- Prioritise Ghanaian languages and high-demand global languages using user research; include Twi/Akan, Ewe, Ga and Dagbani in the early language research plan.
- Human review is required for safety notices, legal notices, consent, school information and other high-impact translations.

Language rollout:
A. Localise navigation, account, accessibility and safety-critical UI.
B. Add on-demand text translation with original/translated toggle.
C. Add captions and subtitles for approved video.
D. Add speech-to-text and translated subtitles for tested languages.
E. Add generated voiceovers/dubbing only where consent, voice rights, quality and cost controls are met.

## 5. AI Studio

Initial safe workflow:
1. User describes the intended video and audience.
2. System checks policy, rights and prompt safety.
3. Show a storyboard/script preview before generation.
4. Show provider, estimated cost/credit use, duration and output settings.
5. Require explicit user confirmation before any billable generation.
6. Generate privately into a draft, never directly to public feed.
7. Label AI-generated or materially AI-altered media.
8. Let the user review, edit, download or delete the draft.
9. Require ordinary publishing permissions and moderation before public release.

Feature sequence:
- Script and storyboard assistant first (low infrastructure burden).
- Captions, subtitles and simple editing assistance next.
- Image-to-video and text-to-video through replaceable providers after budget tests.
- Voiceover and dubbing only with licensed voices, clear synthetic-media labels and anti-impersonation controls.

Safeguards:
- No cloning or impersonation of a real person's voice or likeness without verifiable authorisation.
- Stronger restrictions for minors and public figures.
- No generation that sexualises or exploits minors.
- Disclose synthetic media and preserve provenance where technically available.
- Enforce per-user quotas, maximum duration/resolution, daily spend caps and provider kill switches.
- Never expose provider API keys in browser code.

## 6. Live broadcasting

Live is a later gated capability, not part of the first public MVP.

Minimum launch controls:
- Verified adult broadcaster and approved channel.
- Scheduled event metadata and explicit start/stop state.
- Broadcast key/token issued server-side and revocable.
- Moderator assignment and pre-flight checklist.
- Viewer report, block and emergency end-stream controls.
- Chat disabled by default for first pilot; if enabled later, rate limits, slow mode, filters and moderators are mandatory.
- Clear recording/retention notice and consent from participants.
- Separate consent and safeguarding process for any identifiable child; no child-operated public broadcasts.
- Stream health, bandwidth, concurrent viewer and cost limits with automatic shutdown thresholds.
- Incident response, replay review and takedown workflow.
- Pilot with invited adult creators and controlled school events only after school consent procedures pass.

## 7. Trust, safety and privacy

Carry forward the existing Schocial security plan as a mandatory contract:
- Adult-only initial creator registration; age threshold and verification must be reviewed for launch jurisdictions.
- No public pupil accounts and no direct messages in initial release.
- No public display of private ABLA 360 or school-management records.
- Identifiable minors in media require documented, specific, current school and parent/guardian consent; consent withdrawal triggers prompt unpublishing.
- Report and block controls on public content and profiles.
- Moderation states: draft, pending, approved, rejected, restricted, removed and appealed.
- Creators cannot approve their own content.
- Moderators see assigned safety work only, not pupil records or school finance.
- Verified organisation membership is separate from user authentication.
- Every organisation resource is tenant-scoped; enforce RLS and server-side authorisation.
- Public reads expose only approved projections; private reports, drafts, memberships, enquiries and billing never become public.
- Audit sensitive administrative actions and support account suspension, export and deletion.

## 8. Business and school participation

- Individuals and creators can participate without belonging to an organisation.
- Organisations have verified profiles and delegated memberships.
- Schools receive verified public profiles and defined channel benefits through eligible subscriptions, subject to verification and entitlement checks.
- Parent enquiries are opt-in contact leads, not student admissions records; collect minimal information and set retention/deletion deadlines.
- Business advertising is clearly labelled, reviewed, capped and rotated.
- No pupil-derived targeting, sale of personal data or advertising in private school-management/parent screens.
- Founding-school recognition and benefits must be documented in commercial terms; no permanent pay-to-win rankings or guaranteed views/leads/admissions.
- Advertiser billing and platform revenue records remain separate from school fee ledgers.

## 9. Phased delivery plan

### Phase 0 — Static public experience (current)
- Landing/discovery, TV, Creator Studio information, School Connect information and community guidelines.
- Validate navigation, accessibility, responsive behaviour and deployment.
- No registration, publishing, uploads, engagement, AI generation, live stream or payments.

### Phase 1 — Foundation in an isolated test environment
- Identity lifecycle, adult-account policy, profile privacy and session revocation.
- Organisation and channel membership model.
- Localisation framework and first language catalogue.
- RLS policy matrix and automated negative cross-tenant tests.
- Moderation/reporting workflows and audit trail.
- Disposable database only; do not apply TV schema to production ABLA 360.

### Phase 2 — Approved profiles and text-first social
- Verified creator/organisation profiles and public-safe projections.
- Draft posts and moderated text/photo submissions after private quarantine exists.
- Follow, save, comment, block and report only after rate limits and moderation are tested.
- No direct messaging.

### Phase 3 — Video publishing and playback
- Private quarantine, file signature validation, scanning, metadata stripping, transcodes, approved renditions, quotas and deletion.
- Cost forecasting and alerting before provider selection.
- Public playback only for approved assets.

### Phase 4 — Multilingual and AI assistance
- Text translation, captions and subtitle workflows with original text retained.
- AI script/storyboard and editing assistance.
- Billable video generation only after provider comparison, explicit user confirmation, budgets and quotas.

### Phase 5 — Controlled live pilot
- Adult verified broadcasters, scheduled events, assigned moderators, emergency shutdown, stream quotas and incident rehearsal.
- No unrestricted public live until operational safety evidence is retained.

### Phase 6 — Business, schools and monetisation
- School verification, tenant-scoped channel, opt-in enquiry and subscription entitlement.
- Business verification, labelled campaign review, payment reconciliation and refunds.
- No advertising or payment activation before legal, financial and security reviews.

### Phase 7 — Gradual public expansion
- Independent security review, privacy review, child-safety rehearsal, backup/restore, moderation staffing, cost budget, support and rollback.
- Invitation-only pilot before broad registration.

## 10. Architecture principles

- Keep the product brand configurable; do not bake Schocial into database identifiers.
- Separate identity, organisations, content, media, moderation, translation, AI jobs, live sessions, advertising and billing into logical domains.
- Use provider adapters for media delivery, live streaming, translation, speech and AI generation so vendors can be replaced.
- Store media in object storage, never as video blobs in PostgreSQL.
- Use asynchronous jobs for scanning, transcoding, translation and generation; persist job state, retries, cost and failure reason.
- Keep provider secrets server-side.
- Apply least privilege, RLS, server-side authorisation, rate limits, quotas and audit logging.
- Separate production ABLA 360 school operations from public platform data and infrastructure.
- Prefer a low-cost, replaceable architecture; do not commit to paid services until a tested cost model and explicit budget exist.

## 11. Release evidence checklist

Every phase must retain:
- Source commit and reviewed pull request.
- Automated tests, including unauthorised and cross-tenant negative cases.
- Accessibility and responsive checks.
- Privacy and retention review.
- Moderation and incident-response evidence where applicable.
- Backup/restore and rollback evidence before production data changes.
- Usage/cost estimates and alert thresholds before paid providers are enabled.
- Deployment run and a post-deployment smoke test.

## 12. Current implementation truth

The existing Schocial landing, TV, Creator Studio, School Connect and Community Guidelines are public static interfaces. Successful GitHub Pages deployment does not mean account creation, media uploads, playback backend, social engagement, live streaming, AI generation, translation services, advertising or payments are operational. No production database migration, storage bucket, streaming provider or paid AI provider is authorised by this plan.
