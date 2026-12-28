# Schocial — Product Roadmap and Delivery Guardrails

**Status:** Active product direction  
**Working product name:** Schocial  
**Future naming option:** ANi may be reconsidered as a rebrand after legal, domain and app-store checks. It is not a second platform or a current implementation target.  
**Last updated:** 28 December 2026

## 1. Product direction

Schocial is a global social, video and creator platform connecting individuals, families, schools, creators, communities, organisations and businesses. Education is an important founding community, not the limit of the product.

The product should feel like one connected platform with integrated areas for:
- **Social:** profiles, posts, photos, stories, follows, communities and messaging.
- **Video:** short and long-form video, creator channels, playlists, discovery and sharing.
- **Live:** moderated live broadcasts and approved public events.
- **AI Studio:** assisted scripting, storyboards, image/video creation and editing, with explicit cost controls.
- **Organisations:** verified school, community and business profiles, with role-based administration.

These are product areas within Schocial, not separate competing brands.

## 2. Brand and naming guardrails

- Keep Schocial as the active name and preserve its existing project identity.
- Do not rename the project to ANi or create a second ANi platform at this stage.
- Keep ANi concepts and prior design work as future rebrand reference only. Reconsider only after trademark, domain, social-handle and app-store clearance, followed by an explicit migration decision.
- Keep Schocial's visual identity independent from ABLA school colours and school-management branding.
- Avoid hard-coding the public brand name into database identifiers, API contracts, storage paths or provider integrations; this makes a future lawful rebrand safer.
- Use clear product language such as Video, Live and AI Studio. Do not revive legacy ABLA-specific media labels as Schocial product names.

## 3. Current repository baseline

The current `Schocial.html` is a static public preview. It presents discovery categories and a founding-school card, but its own interface states that public publishing is not active. Its navigation still links to legacy `ABLA_360_TV_*` pages. These are not evidence of a production-ready global social platform.

The repository also contains ABLA 360 school-management code and production-oriented Supabase migrations. Therefore:
- Do not connect Schocial to the ABLA 360 production Supabase project, credentials, storage buckets, user records or school data.
- Do not run Schocial migrations against the ABLA database.
- Before Schocial needs persistent backend services, establish a separately governed repository and isolated development/staging infrastructure. Any non-zero infrastructure cost must be disclosed and approved before provisioning.
- Until isolation exists, keep Schocial work limited to static preview, product specifications, local tests and other changes that cannot touch ABLA production.

## 4. Delivery sequence

### Release 0 — Brand and public preview
- Keep the public preview accurate and mobile-friendly.
- Replace legacy ABLA media navigation with Schocial-native sections and clearly labelled preview states.
- Keep search and category controls honest: do not imply live search or content exists when it does not.
- No public registration, uploads, posts, payments, advertisements or paid AI jobs.

**Exit gate:** Public preview is accurate, links remain within the Schocial experience, accessibility basics are checked, and no inactive feature is presented as operational.

### Release 1 — Isolated platform foundation
- Establish separate Schocial development and staging environments.
- Implement authentication, account recovery, age-appropriate onboarding and profile foundations.
- Add organisation membership and scoped roles for schools, businesses and communities.
- Apply default-deny authorisation, row-level tenant isolation, audit events, rate limits, secret management and backup/restore procedures.
- Add privacy notices, consent capture, account export/deletion and retention rules.

**Exit gate:** Automated tests prove that one user or organisation cannot read or modify another organisation's private data; recovery and operational procedures are rehearsed.

### Release 2 — Social publishing and discovery
- Start with a controlled invited-adult pilot.
- Add posts, photos, follows, comments, reactions, reporting, moderation queues and appeals.
- Add safe discovery and transparent ranking principles.
- Delay direct messaging until abuse reporting, blocking, rate limits and moderation operations are proven.
- Never fabricate accounts, engagement, views, comments or creator activity.

**Exit gate:** Moderation, reporting, appeals, blocking, privacy controls and incident response work before wider publishing is enabled.

### Release 3 — Video and creator tools
- Add creator profiles, channels, short/long video, playlists and discovery.
- Quarantine uploads; validate file type and size; scan, strip risky metadata, transcode and store privately until approved.
- Add copyright reporting/takedown, consent controls, quotas and storage/egress budgets.

**Exit gate:** Upload abuse controls, moderation workflow, copyright response and cost limits are tested.

### Release 4 — Multilingual experience
- Localise interface strings and support captions, subtitles, translation and voiceover.
- Preserve original content and clearly label machine translations.
- Roll out languages in quality-assured phases, including Ghanaian languages such as Twi/Akan, Ewe, Ga and Dagbani.
- Do not promise equal translation or speech quality across every language at launch.

**Exit gate:** Language quality, user correction/reporting and fallback to original content are tested.

### Release 5 — AI Studio
- Start with private drafts and non-public outputs.
- Support scripting, storyboards and assisted media creation in staged capabilities.
- Require explicit confirmation before any billable generation.
- Display AI provenance labels, quotas, per-user/org spend limits and a global provider kill switch.
- Prohibit unauthorised impersonation and voice cloning; apply heightened safeguards for minors.

**Exit gate:** Cost ceilings, consent, provenance, abuse handling and provider shutdown are demonstrated.

### Release 6 — Live
- Pilot with invited, verified adult broadcasters and approved events.
- Require a moderator, viewer reporting, emergency stream termination, recording/consent policy and incident response.
- Add concurrency, bandwidth and storage limits before expanding access.

**Exit gate:** Safety and operational controls are rehearsed in a limited pilot.

### Release 7 — Organisations and monetisation
- Add verified business and organisation profiles.
- Review and label paid advertising clearly; separate advertising from ordinary posts.
- Do not target adverts using pupil, guardian, school-fee, attendance, results, welfare or other sensitive records.
- Keep adverts out of private school portals and sensitive account screens.
- Provide transparent billing, refunds, advertiser records and fraud controls before taking payments.

**Exit gate:** Advert review, disclosures, privacy, payment reconciliation, refunds and abuse response are operational.

## 5. Child and school safety baseline

- No public pupil accounts or pupil-to-pupil direct messaging in the initial releases.
- Identifiable minors must not be published without documented, appropriate parent/guardian and school consent.
- Do not expose pupil, guardian, staff, attendance, academic results, fees, payment or welfare information in public discovery.
- School accounts must use verified organisational administrators and scoped staff roles.
- Schools may publish approved public news, events and learning content; school-management records remain in the separate ABLA 360 system.
- Reporting, moderation, appeals, blocking and incident response are release prerequisites, not optional later enhancements.

## 6. Engineering and operational rules

- Keep Schocial data, credentials, storage, deployments and billing separate from ABLA 360 and TONMA.
- Use environment separation: local/development, staging and production.
- Default-deny access; enforce authorisation server-side and at the data layer.
- Use tenant-scoped data access and automated cross-tenant negative tests.
- Keep feature flags off for registration, publishing, messaging, uploads, AI, live, advertising and payments until their release gates pass.
- Use observability, backup/restore tests, security review, accessibility checks, cost budgets and rollback/disable procedures.
- Do not make production changes or provision paid infrastructure without a clear safety case and disclosed cost.

## 7. Immediate next tasks

1. Refine `Schocial.html` so its navigation and discovery areas are Schocial-native and no longer route users into legacy ABLA media pages.
2. Create a separate Schocial application workspace/repository before implementing backend functionality.
3. Define the isolated development/staging architecture and confirm its cost before creating any paid resources.
4. Build Release 1 identity and organisation foundations with automated authorisation and tenant-isolation tests.
5. Keep all public participation features disabled until the relevant release gates are met.

## 8. Definition of done

A feature is not complete merely because a screen exists. It is complete only when its normal and failure paths, authorisation, privacy, moderation, accessibility, monitoring, cost controls, tests and disable/rollback procedure have been demonstrated.
