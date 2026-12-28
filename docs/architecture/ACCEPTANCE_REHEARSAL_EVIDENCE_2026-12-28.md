# ABLA 360 Acceptance Rehearsal Evidence

**Recorded:** 28 December 2026  
**Repository:** `owmenhomeslimited-png/abla-360`  
**Purpose:** Record verified automated checks without overstating the broader school acceptance status.

## Verified GitHub Actions results

The following workflow runs were completed successfully. Links open the original GitHub Actions records.

| Area | Result | Evidence |
|---|---|---|
| School app static validation | PASS | [Run #130](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52323547646) |
| Edge security unit tests | PASS | [Run #11](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52325210073) |
| Live Edge Function CORS and unauthenticated-boundary smoke tests | PASS | [Run #5](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52326681294) |
| GitHub Pages deployment | PASS | [Run #412](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52326907569) |
| Class-assignment role-policy isolated rehearsal | PASS | [Run #1](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52167699886) |
| Staff-audit isolated rehearsal | PASS | [Run #3](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52172307173) |
| School sales and inventory isolated rehearsal | PASS | [Run #6](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52177625732) |
| Accounting-year transition isolated rehearsal | PASS | [Run #2](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52179631668) |
| Opening-balance register isolated rehearsal | PASS | [Run #1](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52180069247) |
| Verified fee-health summary isolated rehearsal | PASS | [Run #2](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52183938263) |
| Declarative baseline isolated rehearsal | PASS | [Run #2](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52135871348) |
| Encrypted backup archive inventory | PASS | [Run #4](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52132382077) |
| Database isolated restore rehearsal | PASS | [Run #3](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52267660070) |

The isolated finance, policy, staff-audit, baseline and archive rehearsals ran against disposable test environments. Their successful results do not represent live end-user acceptance of every module.

## Storage backup and restore distinction

- The encrypted Storage backup workflow run available in the inspected history is [run #3](https://github.com/owmenhomeslimited-png/abla-360/actions/runs/52126769954). Its successful job is `storage-backup`.
- The current workflow source contains a dependent `storage-restore-rehearsal` job that restores into a disposable local Supabase Storage service and checks object count, byte total and per-object SHA-256.
- The available run history does not yet show a completed execution of that newer combined Storage workflow with both jobs. The successful database restore rehearsal above is a separate workflow and is not evidence of a Storage restore.
- No claim is made that the Storage restore rehearsal has passed until its own job appears as successful in GitHub Actions.

## Current Supabase read-only snapshot

- Project: `ffpxqqwtxfffmvmacweo`
- Edge Functions: `attendance-qr` ACTIVE v10, `staff-management` ACTIVE v7, `lesson-plan-ai` ACTIVE v4; JWT verification is enabled on all three.
- Applied migration history returned 37 entries.
- Supabase checks completed with no critical findings in the returned warning-level snapshot. Remaining warnings include leaked-password protection disabled, 75 authenticated-callable SECURITY DEFINER functions, and 21 multiple-permissive-policy findings. These require targeted review; no blanket permission or policy changes are recommended.

## Acceptance boundary and remaining release gates

1. The full multi-school acceptance matrix remains a specification, not a completed test. It requires synthetic School A/School B fixtures and must prove cross-school isolation at the database boundary.
2. A complete browser/device acceptance pass is still required for the live user journeys: student registry, attendance/QR, parent portal, invoices and family statements, finance, academic results/report cards, timetables, staff communications and PWA installation/update.
3. Storage restore rehearsal needs its own successful combined-workflow evidence.
4. Migration history reconciliation remains separate from these successful isolated rehearsals. Do not fabricate historical migrations or apply unverified recovery SQL.
5. Do not use production pupil/guardian data in synthetic tenant tests. Do not run destructive production tests.

**Interpretation:** These results demonstrate meaningful automated and isolated regression coverage. They do not certify the entire ABLA 360 application as production-ready or complete the multi-school release gate.
