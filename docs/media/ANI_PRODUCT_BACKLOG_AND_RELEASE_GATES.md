# ANi Product Backlog and Release Gates

**Status:** Planning baseline. ANi is a working brand only; trademark, domain and app-store clearance remain outstanding.
**Scope:** Product planning only. This document does not authorise production services, user registration, public publishing, paid providers or database changes.

## Product promise

ANi is one global platform connecting Social, Video, Live and AI Studio. It serves individuals, families, creators, communities, schools, organisations and businesses. Education is a founding community, not the product boundary.

## Release 0 — Brand and public preview

**Purpose:** Explain the product without pretending that unfinished features are available.

- Responsive landing page and eye identity.
- Clear working-brand and legal-clearance notice.
- No fake counters, testimonials, user profiles or engagement claims.
- No registration, uploads, public posts, payments or paid AI calls.

**Exit checks:** Mobile and desktop visual review; accessible contrast and keyboard navigation; all links work; privacy and legal notices reviewed; public preview does not expose private school information.

## Release 1 — Secure identity and organisation foundation

**Purpose:** Establish the account and permission model before user-generated content.

- One account identity with profile, locale, accessibility and notification preferences.
- Secure sign-up, sign-in, recovery, session revocation and account deletion/export.
- Optional organisation membership for schools, businesses, communities, creator teams and non-profits.
- Scoped roles and invitations; least privilege and audit events.
- Age-appropriate onboarding and safeguarding controls.
- Separate private verification evidence from public profile fields.

**Exit checks:** Threat model reviewed; rate limits and abuse controls enabled; tenant A/B isolation tests pass; anonymous and unauthorised access tests pass; recovery and deletion tested; no organisation role can access another tenant.

## Release 2 — Social publishing and discovery (invited adult pilot)

**Purpose:** Introduce controlled participation with a safe review path.

- Profiles, follows, text/photo posts, stories, comments and reactions.
- Community spaces and organisation channels.
- Draft, submit, review, approve, schedule, publish, expire and withdraw workflow.
- Reporting, moderation queues, appeals and repeat-abuse controls.
- Public discovery reads only an approved, minimal publication projection.
- Private messaging remains disabled until blocking, reporting, spam controls, age safeguards and moderation operations are ready.

**Exit checks:** No direct client approval/publish path; drafts and private fields never appear publicly; report-to-action workflow rehearsed; moderation coverage and incident escalation available; invited-adult pilot review completed.

## Release 3 — Video and creator tools

**Purpose:** Add media without making uploads public by default.

- Private upload quarantine, file validation, malware scanning, metadata stripping and transcoding.
- Short- and long-form playback, creator channels, playlists and captions.
- Copyright complaint, takedown, repeat-infringer and appeal workflows.
- Storage quotas, bandwidth budgets, abuse limits and provider kill-switch.
- Clear labels for AI-generated or AI-assisted media.

**Exit checks:** Storage policies and signed URL expiry tested; unapproved assets inaccessible; upload abuse and cost limits tested; content takedown invalidates delivery; accessibility captions and mobile playback reviewed.

## Release 4 — Multilingual experience

**Purpose:** Expand language access progressively and honestly.

- Localised interface, search, captions, subtitles and translation workflows.
- Preserve original content and show translation provenance.
- Human review for high-impact, safety, legal and school communications.
- Prioritise English and phased Ghanaian language support including Twi/Akan, Ewe, Ga and Dagbani, then expand by measured quality.
- Do not claim equal quality across all languages until evaluated.

**Exit checks:** Locale fallback works; original content remains available; machine translations are labelled; safety-critical translations have review routes; language quality is measured before promotion.

## Release 5 — AI Studio (private drafts first)

**Purpose:** Provide creative assistance without surprise charges or unsafe impersonation.

- Script, storyboard, caption, voiceover and editing assistance.
- Text-to-video and image-to-video only through explicit, user-confirmed jobs.
- Private draft output by default; publishing requires the normal moderation workflow.
- Clear AI provenance labels and user rights/consent checks.
- No unauthorised real-person impersonation or voice cloning.
- Per-account quotas, transparent estimates, spend caps and a global provider kill-switch.

**Exit checks:** No provider call before explicit confirmation; failed/cancelled jobs do not create hidden charges; usage ledger reconciles; abuse and impersonation tests pass; minor safeguards independently reviewed.

## Release 6 — Live experiences

**Purpose:** Introduce real-time broadcasting only after safety operations are ready.

- Verified adult broadcasters and approved organisation hosts.
- Named moderators, audience controls, report tools and emergency stream-end.
- Recording consent, retention and takedown controls.
- Capacity, bandwidth and cost limits; incident response and escalation.

**Exit checks:** Live incident rehearsal passes; emergency stop verified; moderation coverage is scheduled; unauthorised broadcasters are blocked; recording consent and retention are enforced.

## Release 7 — Business and monetisation

**Purpose:** Add commercial participation transparently and without exploiting sensitive data.

- Verified business profiles and clearly labelled adverts.
- Human approval, scheduling, expiry, advertiser records and billing reconciliation.
- No pupil, guardian, attendance, results, fee or welfare data used for targeting.
- Ads excluded from private school-management, results, fee and payment screens.
- Public discovery remains useful without requiring payment; paid placements are limited and labelled.

**Exit checks:** Advertiser verification and ad review work; billing and refund controls reconcile; targeting restrictions tested; complaints and takedown process available; no pay-to-win school ranking.

## Cross-cutting non-negotiable gates

1. **Environment separation:** Dedicated ANi development and staging resources; never reuse ABLA 360 production Supabase, secrets, storage or school data.
2. **Data minimisation:** Collect only necessary data; define retention, export and deletion before launch.
3. **Security:** Default-deny row-level security, tenant isolation, secure server-side secrets, rate limits, audit logs and independent review.
4. **Child safety:** No public pupil accounts or direct messages in the initial release. Identifiable minors require documented, purpose-specific guardian and school authorisation.
5. **Trust:** Reporting, moderation, appeals and incident response before public publishing.
6. **Accessibility:** Mobile-first, keyboard-accessible, screen-reader-friendly and readable contrast.
7. **Reliability:** Backups and restore rehearsals, monitoring, error reporting, capacity and cost budgets.
8. **Truthfulness:** Never fabricate users, activity, views, reviews, testimonials or launch status.
9. **Legal:** Confirm brand, privacy, child-safety, copyright, advertising and consumer obligations in target markets before launch.
10. **Feature flags:** Registration, publishing, messaging, uploads, AI, live, advertising and payments remain off until their release gates pass.

## Immediate next technical sequence

1. Confirm a separately funded/available ANi development environment; do not create a paid resource without explicit cost approval.
2. Build versioned migrations in that isolated environment using synthetic tenant A/B fixtures.
3. Automate clean-install, upgrade, RLS and negative cross-tenant tests in CI.
4. Implement private identity and organisation membership behind disabled feature flags.
5. Complete security review and restore rehearsal before any invited-user pilot.

## Security and data-contract companion documents

- [ANi Data, Privacy and Authorisation Contract](ANI_DATA_PRIVACY_AND_AUTHORIZATION_CONTRACT.md) — logical data domains, identity/tenancy model, role boundaries, access rules, child safeguards and threat model.
- [ANi Authorisation and Privacy Test Plan](ANI_AUTHORIZATION_PRIVACY_TEST_PLAN.md) — synthetic fixtures, tenant-isolation negative tests, positive permission tests and CI expectations.

These companion documents are specifications only. They do not represent deployed controls or passed tests.

## Definition of “ready”

A feature is not ready because its screen exists. It is ready only when its permissions, failure paths, moderation/operations, privacy, cost controls, accessibility, tests and rollback/disable mechanism have all been demonstrated.
