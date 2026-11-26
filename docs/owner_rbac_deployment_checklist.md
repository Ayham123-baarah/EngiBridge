# EngiBridge RBAC + moderated submissions: deployment checklist

> **Historical document — retired Supabase architecture.**
>
> This checklist describes the previous Supabase-based authorization design.
> It is retained for development history only.
>
> The current application uses NestJS, Prisma, PostgreSQL, and server-side JWT authorization.
> Do not execute the legacy migration or deployment commands below against the current database.

**Status: DRAFT, NOT DEPLOYED.** The code requires review, local Flutter analysis/tests,
a staging migration test, staging permission/RLS checks, and the application owner's explicit authorization before
production deployment. Branch base: `feature/marketplace-create-listing`.
Do not apply `supabase/proposals/marketplace_admin_moderation.sql` from PR #10;
it is the older marketplace-only design and conflicts with app-wide RBAC.

## Invariants
- Exactly zero or one owner before bootstrap; after operator bootstrap exactly one.
- Only a trusted database operator can insert/replace the owner.
- Authenticated clients cannot directly INSERT/UPDATE/DELETE user_roles,
  admin_permissions, permissions, admin_audit_log, or moderation events.
- Only owner RPCs can appoint/revoke admins and toggle individual permissions.
- Each admin can hold marketplace.review/approve/reject and
  projects.review/approve/reject separately.
- Only approved Marketplace listings/projects are visible to other students.
- Owner is allowed to moderate their own submissions; actions are audited.
- Rejections require a note; decision and event are written atomically.

## Before deployment
1. Review the migration for least-privilege, RLS, function owners and grants.
2. Run `flutter analyze` and `flutter test` on the feature branch.
3. Run `supabase/tests/owner_rbac_preflight.sql` against the current database as a read-only prerequisites check. This has completed successfully against the live EngiBridge baseline (2026-11-09); it does NOT prove the new migration works.\n4. Test the SQL migration and rollback on an isolated Supabase staging database.
5. Verify the owner's UUID from `auth.users` and `public.profiles` using a
   trusted operator. Do not match by display name.
6. Confirm PR #8/#9 SQL dependencies have been applied (the marketplace
   foundation is already on production), and avoid the obsolete PR #10 SQL.
7. Require an explicit approval before migrating production.

## Free local database validation (no hosted DB, no paid branch)
- On **Windows**, install/start Docker Desktop (Linux containers), checkout
  `feature/owner-rbac-complete`, then run from the repository root:
  `powershell -ExecutionPolicy Bypass -File .\\supabase\\tests\\run_owner_rbac_local.ps1`
- On Linux/macOS with Docker Engine, run:
  `bash supabase/tests/run_owner_rbac_local.sh`
- Both runners start a disposable **PostgreSQL 17** container with
  `--network none` and *no published host ports*. Initial Docker image
  download may require internet and disk space but uses no Supabase service.
- The isolated baseline `supabase/tests/local_rbac_baseline.sql` creates
  only synthetic users and a mock `auth.uid()`, plus the Marketplace
  foundation tracked in PR #8. The RBAC migration then runs unchanged.
- Both scripts execute schema/privilege catalog checks, simulate four users,
  verify Marketplace + project moderation privacy and audits, assert rollback,
  and remove the entire disposable container even on failures.
- **Status: automated runners committed, NOT executed in the assistant
  environment**, which has neither Docker nor PostgreSQL available.
  A passing run must be confirmed from the actual terminal output.
- Local SQL role-claim simulation does not replace authenticated Supabase
  JWT/PostgREST integration testing. Never use these fixtures or scripts
  against the live EngiBridge project.

## Required staging verification (not yet run)
- Do **not** run the RBAC migration, staging fixtures, or privilege simulations on production.
- Use a genuinely isolated staging database with at least four staged signed-in
  accounts that each have a `public.profiles` row and no seeded owner.
- After the migration, execute `supabase/tests/owner_rbac_permission_checks.sql`
  as a privileged operator for schema, grants, function and RLS catalog checks.
- For behavior checks, explicitly opt in using
  `SET engi_test.allow = 'STAGING_ONLY';` on the *staging connection*, then execute
  `supabase/tests/owner_rbac_staging_integration.sql` **as a single batch with
  stop-on-error enabled**. It uses `SET LOCAL ROLE authenticated` with a
  simulated user ID, performs owner/admin/student, Marketplace and independent project moderation
  checks, then rolls back. A failed batch requires an explicit `ROLLBACK`
  before the connection is reused.
- Simulation via `request.jwt.claim.sub` does not validate actual JWT handling.
  Repeat security tests through authenticated PostgREST/Supabase clients with
  separate real staging sessions, including project moderation and privacy, to validate real token handling.
- A dedicated GitHub Actions workflow at `.github/workflows/owner_rbac_flutter_checks.yml`\n  was added to execute `flutter analyze` and `flutter test` on the feature\n  branch with Flutter 3.47.9. Check its actual run status before merging;\n  workflow creation alone is NOT a passing test. Also run the checks locally\n  if GitHub Actions is unavailable.
- Draft PR #11 is based on feature/marketplace-create-listing. PRs #8/#9 are
  still open drafts, even though their database foundations were applied.
  Ensure feature dependencies land in the correct order; never apply PR #10.

## After migration and with explicit owner approval
1. Privileged database operator seeds the verified owner UUID:
   `INSERT INTO public.user_roles(user_id,role) VALUES('<VERIFIED_AUTH_UUID>','owner');`
   Never run this statement with a guessed UUID or in the Flutter client.
2. Owner signs in; Administration appears. Owner can grant admin role and
   selectively toggle individual permissions.
3. A normal student without role cannot access role or permission writes.
4. An admin given only marketplace.review sees pending listings but cannot
   approve/reject. One given review+approve can approve but not reject.
5. A project reviewer sees submitted projects; project approve/reject remain
   independent, and a student can see own pending/rejected projects.
6. On rejected listing/project, owner of submission sees rejection_reason;
   unrelated users cannot see pending or rejected submissions.
7. Rejected items without 5+ character note must fail. Reviewing the same
   item twice must fail. Audit event must identify moderator.
8. Deleting admin role cascades their permission assignments but audit history
   remains. Admin cannot self-promote or make themselves owner.
9. Restore/smoke-test the existing TechnoLab combined catalog and ordinary
   listing creation workflows.

## Known scope boundaries
- TechnoLab catalog update buttons, support reports, image upload, messaging,
  owner transfer workflow and publication editing are not implemented here.
  Their permission codes reserve future authorization gates only.
- An approved student submission cannot yet be edited/re-submitted. That
  workflow should return the submission to pending.
- A one-owner partial UNIQUE index enforces **at most** one owner; bootstrap
  and protected owner life-cycle are needed to ensure **at least** one.
- No test execution or live database deployment is claimed by these files.
