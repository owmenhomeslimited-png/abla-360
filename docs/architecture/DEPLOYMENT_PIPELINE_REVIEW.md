# Deployment Pipeline Review — ABLA 360

**Review date:** 2026-12-25  
**Target:** GitHub Actions workflows deploying to the live ABLA 360 Supabase project.  
**Status:** Review and controlled workflow hardening on the feature branch; no production deployment was run.

## Executive conclusion

The current deployment workflows need stronger branch and environment boundaries before commercial multi-school work continues. A feature-branch push must never deploy a production Edge Function, and a function deployment should not silently apply every pending database migration.

## Findings

### DEPLOY-01 — Staff-management workflow can deploy from any branch push
`.github/workflows/deploy-staff-management.yml` originally triggered on `push` when the workflow file, staff management page or function source changed, with no branch filter. It then checked out the hard-coded `attendance-qr-development` branch and deployed that branch's function to the live ABLA Supabase project.

This means a push to a different branch could trigger a production deployment of code from a separate branch. The workflow also lacked a TypeScript validation step.

**Control:** remove automatic push deployment, make production deployment manual-only and main-branch-only, check out the selected main release commit, and type-check the function before deploying.

### DEPLOY-02 — QR deployment workflow couples function release with all pending database migrations
`.github/workflows/deploy-attendance-qr.yml` is manual-only, which is positive, but it checks out the selected branch, links the live production project, runs `supabase db push --linked --yes`, and then deploys the QR function. The workflow has no main-branch guard or explicit environment protection.

This can apply every pending migration present on the selected branch, not only a migration specifically required by the QR function.

**Control:** restrict the workflow to manual dispatch from main and a production environment. Keep migration deployment as a separately reviewed release action; do not bundle arbitrary pending schema changes into an Edge Function release.

### DEPLOY-03 — QR validation workflow has limited application coverage
`.github/workflows/validate-qr-release.yml` validates the QR function TypeScript and inline JavaScript for three HTML files. It does not cover the full set of application modules, tenant policies, SQL migration safety, or two-school acceptance tests.

**Control:** expand CI in stages to include all active HTML/JS modules, function type checks, SQL/migration linting and the synthetic two-school test suite before any multi-school release.

### DEPLOY-04 — Production environment protection is not proven
The workflow files do not establish whether the GitHub `production` environment has required reviewers or deployment branch restrictions. The repository environment settings must be checked and configured so a main-branch workflow dispatch cannot deploy without the intended release gate.

## Workflow hardening applied on this branch

Committed on the feature branch:
- removed push-triggered deployment from staff management;
- restricted both production function workflows to manual dispatch and `main` only;
- changed staff-management checkout to the selected release ref, removing the hard-coded development branch;
- added `deno check` before both function deployments;
- bound both deployment jobs to the `production` GitHub environment;
- removed `supabase db push --linked --yes` from the QR function deployment, so a function release no longer applies all pending database migrations;
- added read-only repository permissions and deployment concurrency groups.

The updated workflow files were fetched back from the branch and parsed as YAML. The workflows were not dispatched, and no production deployment was triggered. These changes are not active in production until the PR is reviewed and merged.

## Required release controls

1. Configure required reviewers and allowed branches on the GitHub `production` environment.
2. Keep Supabase access tokens and database passwords in protected GitHub secrets; never expose service-role keys in client code.
3. Separate database migration release from Edge Function release.
4. Run the migration diff and security review before applying production DDL.
5. Run function and application tests against a non-production environment before release.
6. Record deployed commit SHA, migration versions, Edge Function versions and verification results.
7. Preserve a rollback/containment plan for each production release.

**Release gate:** no tenant schema or privileged Edge Function deployment should be triggered from a feature branch.
