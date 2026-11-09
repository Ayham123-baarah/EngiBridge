-- STAGING ONLY. Run after applying the RBAC migration to an isolated DB.
-- This script must NEVER be run on the production project.
-- Requirements: >=3 distinct existing auth users with public.profiles rows,
--              no existing owner role; privileged SQL operator.
-- Explicitly opt in on the STAGING connection first:
--   SET engi_test.allow = 'STAGING_ONLY';
-- Execute the entire script as one batch with stop-on-error enabled.
-- All test changes are inside a transaction and end with ROLLBACK.
BEGIN;
DO $guard$
BEGIN
  IF current_setting('engi_test.allow', true)
     IS DISTINCT FROM 'STAGING_ONLY' THEN
    RAISE EXCEPTION 'Blocked: staging-only opt-in is required';
  END IF;
  IF to_regclass('public.user_roles') IS NULL
     OR to_regclass('public.admin_permissions') IS NULL THEN
    RAISE EXCEPTION 'RBAC migration has not been applied';
  END IF;
END;
$guard$;

DO $setup$
DECLARE
  v_users uuid[];
BEGIN
  IF EXISTS (SELECT 1 FROM public.user_roles WHERE role='owner') THEN
    RAISE EXCEPTION 'Run only on fresh isolated staging without a seeded owner';
  END IF;
  SELECT array_agg(id ORDER BY id) INTO v_users
  FROM (SELECT id FROM public.profiles ORDER BY id LIMIT 3) AS p;
  IF COALESCE(array_length(v_users, 1),0) < 3 THEN
    RAISE EXCEPTION 'Need three staged users with profile records';
  END IF;
  PERFORM set_config('engi_test.owner', v_users[1]::text, true);
  PERFORM set_config('engi_test.admin', v_users[2]::text, true);
  PERFORM set_config('engi_test.student', v_users[3]::text, true);
  INSERT INTO public.user_roles(user_id,role) VALUES
    (v_users[1], 'owner'), (v_users[2], 'admin');
  INSERT INTO public.admin_permissions(user_id,permission_code)
    VALUES(v_users[2], 'marketplace.review');
END;
$setup$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', current_setting('engi_test.student'), true);
DO $student$
BEGIN
  IF public.engi_is_owner() OR
     public.engi_has_permission('marketplace.review') OR
     public.engi_has_permission('marketplace.approve') OR
     public.engi_has_permission('projects.reject') THEN
    RAISE EXCEPTION 'Student unexpectedly has elevated permissions';
  END IF;
  IF EXISTS (SELECT 1 FROM public.user_roles) THEN
    RAISE EXCEPTION 'Student can view privileged role assignments';
  END IF;
  BEGIN
    PERFORM public.engi_set_admin(
      current_setting('engi_test.student')::uuid, true);
    RAISE EXCEPTION 'Student self-promotion succeeded';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM public.engi_moderate_marketplace_listing(
      gen_random_uuid(), 'approved', NULL);
    RAISE EXCEPTION 'Unprivileged listing moderation succeeded';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM public.engi_moderate_project(
      gen_random_uuid(), 'rejected', 'Rejected for testing');
    RAISE EXCEPTION 'Unprivileged project moderation succeeded';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END;
$student$;

SELECT set_config('request.jwt.claim.sub', current_setting('engi_test.admin'), true);
DO $reviewer$
BEGIN
  IF public.engi_is_owner()
     OR NOT public.engi_has_permission('marketplace.review')
     OR public.engi_has_permission('marketplace.approve')
     OR public.engi_has_permission('marketplace.reject')
     OR public.engi_has_permission('projects.review') THEN
    RAISE EXCEPTION 'Admin permission separation failed';
  END IF;
  BEGIN
    PERFORM public.engi_set_admin_permission(
      current_setting('engi_test.admin')::uuid,
      'marketplace.approve',true);
    RAISE EXCEPTION 'Admin granted their own permissions';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END;
$reviewer$;

SELECT set_config('request.jwt.claim.sub', current_setting('engi_test.owner'), true);
DO $owner$
BEGIN
  IF NOT public.engi_is_owner()
     OR NOT public.engi_has_permission('marketplace.approve')
     OR NOT public.engi_has_permission('projects.reject') THEN
    RAISE EXCEPTION 'Owner does not have unrestricted moderation permissions';
  END IF;
  PERFORM public.engi_set_admin_permission(
    current_setting('engi_test.admin')::uuid, 'marketplace.approve', true);
END;
$owner$;

SELECT set_config('request.jwt.claim.sub', current_setting('engi_test.admin'), true);
DO $admin_approve$
BEGIN
  IF NOT public.engi_has_permission('marketplace.review')
     OR NOT public.engi_has_permission('marketplace.approve')
     OR public.engi_has_permission('marketplace.reject') THEN
    RAISE EXCEPTION 'Delegated approve-only access failed';
  END IF;
END;
$admin_approve$;

SELECT set_config('request.jwt.claim.sub', current_setting('engi_test.owner'), true);
SELECT public.engi_set_admin(
  current_setting('engi_test.admin')::uuid, false);

SELECT set_config('request.jwt.claim.sub', current_setting('engi_test.admin'), true);
DO $revoked$
BEGIN
  IF public.engi_has_permission('marketplace.review')
     OR public.engi_has_permission('marketplace.approve') THEN
    RAISE EXCEPTION 'Revoked admin retains permissions';
  END IF;
END;
$revoked$;

RESET ROLE;
DO $audit$
BEGIN
  IF (SELECT COUNT(*) FROM public.admin_audit_log
      WHERE target_id=current_setting('engi_test.admin')::uuid
        AND action='permission_granted') <> 1 THEN
    RAISE EXCEPTION 'Missing owner permission audit';
  END IF;
  IF (SELECT COUNT(*) FROM public.admin_audit_log
      WHERE target_id=current_setting('engi_test.admin')::uuid
        AND action='admin_removed') <> 1 THEN
    RAISE EXCEPTION 'Missing admin revocation audit';
  END IF;
  IF EXISTS (SELECT 1 FROM public.admin_permissions
      WHERE user_id=current_setting('engi_test.admin')::uuid) THEN
    RAISE EXCEPTION 'Revoked admin permissions not cascaded';
  END IF;
  RAISE NOTICE 'Owner, delegated admin, student, revocation and audit assertions passed';
END;
$audit$;

ROLLBACK;

-- Still required: signed-in API tests for pending-row visibility,
-- moderation decision transitions, rejection reasons and duplicate decisions.
