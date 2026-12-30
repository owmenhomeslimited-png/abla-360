# Academic, guardian and school-shop migration deployment review — 2026-12-28

## Scope

Focused source-to-live review of five repository migrations on `main`:
- primary assessment registers;
- secure report-card details;
- two-parent registration;
- school sales/inventory foundation;
- opening-balance register foundation.

The live comparison used read-only PostgreSQL catalogue queries against Supabase project `ffpxqqwtxfffmvmacweo`. This is not a complete historical migration reconstruction.

## Live deployment findings

| Area | Repository source | Live catalogue result | Status |
|---|---|---|---|
| Primary assessment | `academic_assessment_configs`, `academic_subject_results`, teacher/management policies | Both tables exist | Present in live schema |
| Report-card details | `academic_report_card_details`, leadership policies | Table exists | Present in live schema |
| Two-parent registration | `guardians.email` and `staff_save_student_registration_two_parents(jsonb,uuid,jsonb,jsonb,uuid,uuid)` | RPC exists | Present in live schema |
| Sales/inventory | `school_products`, `school_sales`, `school_sale_items`, `school_stock_movements`, summary views and stock/sale RPCs | None of the four tables or two reviewed RPC names appears in live catalogue | Repository-only; not deployed |
| Opening balance | two register tables and three staging RPCs | Tables and RPC signatures absent | Repository-only; not deployed |

## Tenant-security findings

### Academic assessment and report cards

The source migration adds unique keys such as `(academic_term_id, student_id, class_subject_id)` and `(academic_term_id, student_id)`. These are sensible within a single school but are not sufficient tenant boundaries. Once terms and pupils are school-owned, enforce same-school membership between:
- assessment config and academic term;
- result, term, pupil and class subject;
- report-card detail, term, pupil and academic class;
- teacher assignment, staff membership, class subject and academic year.

The teacher policies correctly attempt to tie the teacher to the assigned class/subject and active pupil. They rely on global staff profiles, global class/term relationships and globally named records. Preserve the teaching-assignment rule while replacing global identity checks with active school membership and same-school joins. Do not weaken the current draft/submitted/returned workflow or management approval controls.

### Two-parent registration

The live RPC is present. Source review shows it authorises through global proprietor/administrator staff roles, then:
- creates or updates a pupil by UUID;
- accepts existing mother/father guardian IDs after checking only the relationship label;
- creates guardian rows globally;
- creates pupil/guardian links without a school membership predicate.

This is a material multi-school isolation gap. A future tenant-aware version must derive the active school from trusted membership, validate pupil ownership, validate each existing guardian's school relationship, and create guardian links only within that school. It must preserve the additive behaviour: supplied parent links are added/updated; existing links are not silently deleted. A shared guardian may legitimately have relationships with multiple schools, but each relationship and parent account entitlement must be scoped to the relevant school.

### Sales and inventory

The migration source proposes four new school-shop tables and two security-invoker summary views, plus stock receipt and sale completion RPCs. These objects are not in the live database. Do not treat the school-shop UI or migration file as proof that persistence is deployed.

Before this migration is ever applied, add school ownership to products, sales, sale items and stock movements; enforce same-school references between product/sale/account/stock movement; scope SKU and sale-number uniqueness by school; and make stock locking, quantity calculation, void/reversal controls and summary views school-filtered. The current source uses global staff-role checks and globally selected chart-of-account IDs. Preserve deterministic product locking and stock sufficiency checks while adding school constraints. Do not deploy this migration unchanged.

### Opening balances

The separate opening-balance source is also not deployed. Its current global batch reference, accounting-year lookup and chart-of-accounts lookup must become school-scoped. The submit RPC currently stages a balanced batch but does not post a journal; retain that separation and do not imply opening balances have been posted.

## Operational decisions

1. Do not run any of the repository-only migrations as part of this audit.
2. Keep the live academic and guardian workflows operating; no production DDL or data changes were made.
3. Treat multi-school release as blocked until the control plane, school memberships, composite same-school references and cross-school negative tests exist.
4. Keep UI availability separate from database deployment status. A page or migration file does not prove its backing tables/RPCs exist.
5. Continue comparing exact migration versions with the live migration ledger and object catalogues. A missing object may have been omitted from deployment or later altered; do not assert which without matching history.

## Evidence boundary

Live catalogue confirms the assessment tables, report-card table and two-parent RPC exist; it confirms the four sales/inventory tables, two reviewed sales RPC names, and opening-balance objects are absent. No production object, policy, grant or row was changed.
