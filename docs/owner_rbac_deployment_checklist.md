# EngiBridge RBAC + moderated submissions: deployment checklist

**Status: DRAFT, NOT DEPLOYED.** The code requires review, local Flutter analysis/tests,
a staging migration test, and the application owner's explicit authorization before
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
3. Test the SQL migration and rollback on an isolated Supabase staging database.
4. Verify the owner's UUID from `auth.users` and `public.profiles` using a
   trusted operator. Do not match by display name.
5. Confirm PR #8/#9 SQL dependencies have been applied (the marketplace
   foundation is already on production), and avoid the obsolete PR #10 SQL.
6. Require an explicit approval before migrating production.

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
