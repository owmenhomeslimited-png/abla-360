# Tenant Review: ABLA 360 Application Routes and Client Data Access

**Review date:** 2026-12-25  
**Source:** Static source inspection of the ABLA 360 GitHub Pages application on `feature/multi-school-foundation-assessment`.  
**Status:** Source review only. No frontend files, live users, database records or deployments were changed.

## Scope

Inspected the main Student Registry/PWA shell (`index.html`), Central Dashboard and 27 school module pages covering academic calendar, report cards, attendance, finance, invoices/receipts, gate operations, QR cards, lesson planning, Live Desk, parent portal, communications, staff management and curriculum/timetable management.

A static source scan found authentication/session handling in the modules and direct Supabase table/RPC access, but no `school_id`, `tenant_id`, active-school selector or school-membership context marker in the inspected route source. This is consistent with the current single-school architecture.

This is a static source inventory, not a live browser penetration test. Some module files are legacy/alternate invoice and receipt layouts; the production navigation path should be confirmed before deciding which copies to retire.

## Executive conclusion

The frontend currently assumes one ABLA school. Modules commonly authenticate a user, read a global `staff_profiles` row, check a global role, then query school data directly or call a SECURITY DEFINER RPC. There is no active-school selection or server-verified school context in the inspected pages.

A school selector added only to the UI would not fix this. Every direct table operation, RPC, storage request and Edge Function must enforce school membership server-side. The client may send a selected school identifier as a request hint, but it must never be treated as proof of access.

## Route and data dependency inventory

| Application area | Inspected data/RPC dependencies | Tenant conversion requirement |
|---|---|---|
| Student Registry / PWA shell (`index.html`) | `staff_profiles`, `students`, `academic_terms`; guardian linking/registration RPCs; fee charge, adjustment and payment correction RPCs; student photo upload | Add active school context to registry reads/writes, guardian links, term lookups, finance actions and photo object paths. Preserve offline/PWA and registration workflows. |
| Central Dashboard | `staff_profiles`, `students`, school calendar confirmations/events, financial balance views, terms, Live Desk messages; attendance and announcement summary RPCs | Dashboard counts and summaries must be derived only from the active school; school selection must be verified on every request. |
| Academic Calendar | `staff_profiles`, `academic_terms`, `set_current_academic_term` | Current term is per school, not global. |
| Report Cards / Academic Performance | terms, classes, subjects, teacher assignments, curriculum subjects, students, assessment results, report-card details, attendance summary RPC | All pupils, terms, class/subject records, assignment rows and report-card details must belong to one school. |
| Attendance discrepancy/settings/classroom/gate modules | attendance RPCs, students, school calendar days, station ID, classroom attendance RPCs | Enforce school membership on station, operator, pupil, attendance record and calendar day. |
| Daily Teaching Confirmation | calendar confirmations, staff profiles and calendar days | Confirming teacher and calendar day must be in the same school. |
| Family Statements / Invoices / Receipts | pupils, guardian links, guardians, finance views, fee charges, payments, allocations, invoice items and invoice views; fee adjustment/payment correction/invoice RPCs | Enforce school ownership across the complete financial relationship chain and prevent cross-school family aggregation. |
| Finance Control Centre / Recording / Financial Year Setup | staff profile, balance sheet RPC, chart of accounts, payments, expenses, FY setup RPC | Account hierarchy, settings, financial years, periods, payments and expenses are school-owned. |
| Lesson Planning | terms, classes, class-teacher assignments, subjects, combined sessions, timetables, lesson plans, staff profiles and reviews | Teacher assignment, class, subject, term and review authority must share active school context. |
| Curriculum / Timetable Manager | terms, classes, staff, curriculum subjects, periods, class subjects, teacher assignments, timetables, entries and combined-class sessions | All timetable dependencies and direct inserts/updates must be tenant-scoped; preserve conflict checks. |
| Live Desk Manager | system and management messages, staff profiles | Management messages are school-owned; platform notices must be a separate explicit platform-to-school channel. |
| Parent Portal | parent calendar events and parent portal RPCs for pupils, finance, announcements and messaging | Resolve active school guardian relationship; only return records for that school. |
| Staff Communications | staff profile and announcement, guardian directory, notification preview, readership and messaging RPCs | Restrict guardian directory, announcements, message threads and delivery recipients to the active school. |
| Staff Management | `staff-management` Edge Function | Separate platform identity administration from school-specific membership and role management. |
| Pupil QR Cards | staff profiles, students and private `student-photos` storage | Scope pupil records, QR credentials and storage object ownership to the school. |

## Cross-cutting source findings

### APP-01 — No active school context in inspected frontend routes
None of the 28 inspected application HTML files contains an explicit school/tenant ID, active-school selection or school-membership context marker. This is expected for the current ABLA-only deployment but is a hard blocker for shared multi-school operation.

### APP-02 — Direct table writes bypass a central tenant-aware service layer
The registry, timetable and finance modules perform direct Supabase reads and writes, including pupil registration/deletion/photo updates, teacher assignment upserts, timetable creation/publication, payment and expense recording. RLS currently supplies the database boundary. Each affected table's future RLS policies must enforce active membership and same-school relationships, and any direct writes that can bypass required business logic should be routed through validated RPCs.

### APP-03 — Global staff-profile checks are repeated across modules
Dashboard, registry, academic, finance, attendance and communications pages commonly load a global `staff_profiles` row and inspect its global role/active flag. These checks are UX gates only; they do not replace server-side authorisation. The target model must resolve the active school membership on the server for each sensitive operation.

### APP-04 — Parent portal is RPC-based but not school-context-aware
The parent portal relies on RPCs for children, balances, invoices, receipts, announcements and messaging. This centralises important checks but still derives scope from global guardian identity and links. Apply school scope inside every RPC and ensure a parent linked to more than one school can switch context without blending the records.

### APP-05 — Timetable and lesson-plan modules mix direct writes with RPC writes
Timetable pages directly create/update timetable rows and assignment rows, while combined-class operations and lesson-plan review use RPCs. A tenant migration must secure both pathways; protecting only the RPCs leaves direct Data API operations exposed.

### APP-06 — Finance UI has multiple legacy/alternate copies
Dashboard and Student Registry navigation both point to `ABLA_360_Invoices_Integrated_Fixed.html`, which is the canonical invoice route in the inspected navigation. The alternate `ABLA_360_Invoices_Display_Fix.html`, `ABLA_360_Invoices_Integrated(1).html` and `ABLA_360_Invoices_Integrated.html` files are not linked by those top-level routes. Do not delete them until all internal links and external bookmarks are checked; if retained, they must receive the same tenant-aware RLS/RPC protections as the canonical route. Receipt print layouts are not top-level navigation entries and must be checked for inbound links before retirement.

### APP-07 — Storage path and bucket policy must be tenant-aware
The QR card module reads student photos from the private `student-photos` bucket. The storage object policies currently rely on global staff-role helpers. Future object paths should encode a stable school namespace, and policies must validate the school membership plus the pupil/object relationship. Do not make the bucket public.

## Required frontend architecture

1. Add a reusable authenticated app bootstrap that validates the session and retrieves permitted school memberships from a server-controlled source.
2. Add an explicit active-school switcher for users with multiple school memberships. Default selection must not grant access by itself.
3. Keep the active school context in application state for navigation and display, but revalidate membership and record ownership in every database policy/RPC/Edge Function.
4. Ensure school switching clears cached pupils, guardians, reports, finance balances, announcements, messages, timetable data and storage URLs from the prior school before loading the next.
5. Avoid trusting local storage, URL parameters, hidden form fields or user-editable JWT metadata as authorisation.
6. Include school context in logs and audit correlation, derived from validated membership.
7. Ensure PWA/offline caches are partitioned by school and user, and are purged on sign-out, membership revocation or school switch.
8. Preserve the current ABLA single-school experience as the default first-tenant path, without exposing a school selector to users who only have one permitted school unless product design requires it.

## Acceptance tests

- A user with one membership cannot choose an arbitrary school by changing a URL, local state or request payload.
- A multi-school teacher sees only the selected school's pupils, class assignments, timetable, lesson plans and attendance.
- Switching schools clears previous school data and refreshes every module's server-verified context.
- Direct Data API SELECT/INSERT/UPDATE/DELETE attempts across school boundaries are denied by RLS.
- Direct RPC calls with a foreign school's UUID are denied even when the caller has a valid JWT.
- Parent portal financial and communication records remain isolated when the guardian has pupils in multiple schools.
- Storage object paths and reads/writes are restricted to the correct school and pupil.
- PWA offline cache does not leak one school's data into another school's session.
- Suspended/revoked membership blocks requests without waiting for a JWT refresh.
- Every current ABLA route continues to work after ABLA is mapped as the first tenant.

## Recommended implementation sequence

1. Finalise the membership schema and server-side active-school resolver.
2. Build shared auth/bootstrap and school-switch state without yet enabling tenant-sensitive reads.
3. Implement database RLS/RPC boundaries and storage path validation.
4. Migrate each module family with regression tests: registry, attendance, academic, communications, finance, parent portal and staff management.
5. Add PWA cache partitioning and school-switch invalidation.
6. Run the two-school test suite against every direct table and RPC path.
7. Verify the canonical production navigation and retire/lock any unused legacy copies.

**Release gate:** the current frontend is not ready for multiple schools. No school switcher should be enabled until server-side membership enforcement, direct table RLS, RPC checks, storage policies and two-school tests are complete.


### APP-08 — Canonical invoice route confirmed

The Central Dashboard and Student Registry both link to `ABLA_360_Invoices_Integrated_Fixed.html`. This resolves the primary invoice navigation path. The similarly named alternate invoice pages are not in the inspected top-level navigation. Their retirement remains a separate dependency check; no route was deleted.
