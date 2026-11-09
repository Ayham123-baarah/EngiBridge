-- STAGING ONLY. Run after applying the RBAC migration to an isolated DB.
-- This script must NEVER be run on the production project.
-- Requirements: >=4 distinct existing auth users with public.profiles rows,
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
  FROM (SELECT id FROM public.profiles ORDER BY id LIMIT 4) AS p;
  IF COALESCE(array_length(v_users, 1),0) < 4 THEN
    RAISE EXCEPTION 'Need four staged users with profile records';
  END IF;
  PERFORM set_config('engi_test.owner', v_users[1]::text, true);
  PERFORM set_config('engi_test.admin', v_users[2]::text, true);
  PERFORM set_config('engi_test.student', v_users[3]::text, true);
  PERFORM set_config('engi_test.bystander', v_users[4]::text, true);
  INSERT INTO public.user_roles(user_id,role) VALUES
    (v_users[1], 'owner'), (v_users[2], 'admin');
  INSERT INTO public.admin_permissions(user_id,permission_code)
    VALUES(v_users[2], 'marketplace.review');
END;
$setup$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', current_setting('engi_test.student'), true);
DO $student$
DECLARE
  v_listing uuid;
  v_project uuid;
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
  INSERT INTO public.marketplace_listings(
    seller_id,title,description,price_ils,quantity_available,item_condition)
  VALUES(auth.uid(),'RBAC Test Listing Approved',
         'Temporary test listing: must be rolled back completely',25,1,'used')
  RETURNING id INTO v_listing;
  PERFORM set_config('engi_test.approve_listing',v_listing::text,true);
  INSERT INTO public.marketplace_listings(
    seller_id,title,description,price_ils,quantity_available,item_condition)
  VALUES(auth.uid(),'RBAC Test Listing Rejected',
         'Temporary test listing: must never be visible to strangers',30,1,'used')
  RETURNING id INTO v_listing;
  PERFORM set_config('engi_test.reject_listing',v_listing::text,true);
  INSERT INTO public.project_submissions(
    author_id,title,description,technologies)
  VALUES(auth.uid(),'RBAC Test Approved Project',
         'A temporary project used in rollback-only permission verification',
         'Flutter, Supabase')
  RETURNING id INTO v_project;
  PERFORM set_config('engi_test.approve_project',v_project::text,true);
  INSERT INTO public.project_submissions(
    author_id,title,description,technologies)
  VALUES(auth.uid(),'RBAC Test Rejected Project',
         'A second temporary project used to test moderation and privacy',
         'Flutter, Dart')
  RETURNING id INTO v_project;
  PERFORM set_config('engi_test.reject_project',v_project::text,true);
END;
$student$;

SELECT set_config('request.jwt.claim.sub', current_setting('engi_test.bystander'), true);
DO $bystander_pending$
BEGIN
  IF EXISTS (SELECT 1 FROM public.marketplace_listings
      WHERE id IN (current_setting('engi_test.approve_listing')::uuid,
                   current_setting('engi_test.reject_listing')::uuid)) THEN
    RAISE EXCEPTION 'A normal bystander can read pending listings';
  END IF;
  IF EXISTS (SELECT 1 FROM public.project_submissions
       WHERE id IN (current_setting('engi_test.approve_project')::uuid,
                    current_setting('engi_test.reject_project')::uuid)) THEN
    RAISE EXCEPTION 'A normal bystander can read pending projects';
  END IF;
END;
$bystander_pending$;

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
  IF NOT EXISTS (SELECT 1 FROM public.marketplace_listings
       WHERE id=current_setting('engi_test.approve_listing')::uuid) THEN
    RAISE EXCEPTION 'Assigned reviewer cannot read pending listing';
  END IF;
  BEGIN
    PERFORM public.engi_moderate_marketplace_listing(
      current_setting('engi_test.approve_listing')::uuid, 'approved',NULL);
    RAISE EXCEPTION 'Review-only admin approved a listing';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  IF EXISTS (SELECT 1 FROM public.project_submissions
       WHERE id=current_setting('engi_test.approve_project')::uuid) THEN
    RAISE EXCEPTION 'Marketplace-only reviewer can read pending projects';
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
  PERFORM public.engi_set_admin_permission(
    current_setting('engi_test.admin')::uuid, 'projects.approve', true);
END;
$owner$;

SELECT set_config('request.jwt.claim.sub', current_setting('engi_test.admin'), true);
DO $admin_approve$
BEGIN
  IF NOT public.engi_has_permission('marketplace.review')
     OR NOT public.engi_has_permission('marketplace.approve')
     OR NOT public.engi_has_permission('projects.approve')
     OR public.engi_has_permission('projects.reject')
     OR public.engi_has_permission('marketplace.reject') THEN
    RAISE EXCEPTION 'Delegated approve-only access failed';
  END IF;
  PERFORM public.engi_moderate_marketplace_listing(
    current_setting('engi_test.approve_listing')::uuid,'approved',NULL);
  PERFORM public.engi_moderate_project(
    current_setting('engi_test.approve_project')::uuid,'approved',NULL);
  IF NOT EXISTS (SELECT 1 FROM public.marketplace_listings
      WHERE id=current_setting('engi_test.approve_listing')::uuid
        AND status='approved') THEN
    RAISE EXCEPTION 'Admin approval did not persist in transaction';
  END IF;
  BEGIN
    PERFORM public.engi_moderate_marketplace_listing(
      current_setting('engi_test.reject_listing')::uuid,
      'rejected', 'Test rejection');
    RAISE EXCEPTION 'Approve-only admin rejected an item';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END;
$admin_approve$;

SELECT set_config('request.jwt.claim.sub', current_setting('engi_test.owner'), true);
SELECT public.engi_set_admin_permission(
  current_setting('engi_test.admin')::uuid,'marketplace.approve',false);
SELECT public.engi_set_admin_permission(
  current_setting('engi_test.admin')::uuid,'marketplace.reject',true);
SELECT public.engi_set_admin_permission(
  current_setting('engi_test.admin')::uuid,'projects.approve',false);
SELECT public.engi_set_admin_permission(
  current_setting('engi_test.admin')::uuid,'projects.reject',true);

SELECT set_config('request.jwt.claim.sub', current_setting('engi_test.admin'), true);
DO $admin_reject$
BEGIN
  IF NOT public.engi_has_permission('marketplace.reject')
     OR public.engi_has_permission('marketplace.approve') THEN
    RAISE EXCEPTION 'Reject-only delegation failed';
  END IF;
  BEGIN
    PERFORM public.engi_moderate_marketplace_listing(
      current_setting('engi_test.reject_listing')::uuid,
      'rejected','bad');
    RAISE EXCEPTION 'Short rejection note was accepted';
  EXCEPTION WHEN invalid_parameter_value THEN NULL;
  END;
  PERFORM public.engi_moderate_marketplace_listing(
    current_setting('engi_test.reject_listing')::uuid,
    'rejected','Not enough technical specifications');
  PERFORM public.engi_moderate_project(
    current_setting('engi_test.reject_project')::uuid,
    'rejected','Missing project documentation');
  BEGIN
    PERFORM public.engi_moderate_marketplace_listing(
      current_setting('engi_test.reject_listing')::uuid,
      'rejected','Repeated decision');
    RAISE EXCEPTION 'Duplicate review was accepted';
  EXCEPTION WHEN invalid_parameter_value THEN NULL;
  END;
END;
$admin_reject$;

SELECT set_config('request.jwt.claim.sub', current_setting('engi_test.student'), true);
DO $seller_visibility$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.project_submissions
      WHERE id=current_setting('engi_test.reject_project')::uuid
        AND status='rejected'
        AND rejection_reason='Missing project documentation') THEN
    RAISE EXCEPTION 'Author cannot see rejected project and reason';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.marketplace_listings
      WHERE id=current_setting('engi_test.reject_listing')::uuid
        AND status='rejected'
        AND rejection_reason='Not enough technical specifications') THEN
    RAISE EXCEPTION 'Seller cannot see rejected listing and reason';
  END IF;
END;
$seller_visibility$;

SELECT set_config('request.jwt.claim.sub', current_setting('engi_test.bystander'), true);
DO $bystander_reviewed$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.marketplace_listings
      WHERE id=current_setting('engi_test.approve_listing')::uuid
        AND status='approved') THEN
    RAISE EXCEPTION 'Approved listing not public to signed-in bystander';
  END IF;
  IF EXISTS (SELECT 1 FROM public.marketplace_listings
      WHERE id=current_setting('engi_test.reject_listing')::uuid) THEN
    RAISE EXCEPTION 'Rejected listing is visible to unrelated user';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.project_submissions
      WHERE id=current_setting('engi_test.approve_project')::uuid
        AND status='approved') THEN
    RAISE EXCEPTION 'Approved project not visible to unrelated user';
  END IF;
  IF EXISTS (SELECT 1 FROM public.project_submissions
      WHERE id=current_setting('engi_test.reject_project')::uuid) THEN
    RAISE EXCEPTION 'Rejected project visible to unrelated user';
  END IF;
END;
$bystander_reviewed$;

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
        AND action='permission_granted') <> 4 THEN
    RAISE EXCEPTION 'Missing owner permission audit';
  END IF;
  IF (SELECT COUNT(*) FROM public.admin_audit_log
      WHERE target_id=current_setting('engi_test.admin')::uuid
        AND action='permission_revoked') <> 2 THEN
    RAISE EXCEPTION 'Missing permission revocation audit';
  END IF;
  IF (SELECT COUNT(*) FROM public.marketplace_moderation_events
      WHERE moderator_id=current_setting('engi_test.admin')::uuid
        AND listing_id IN (current_setting('engi_test.approve_listing')::uuid,
                           current_setting('engi_test.reject_listing')::uuid)) <> 2 THEN
    RAISE EXCEPTION 'Missing moderation decision audit events';
  END IF;
  IF (SELECT COUNT(*) FROM public.project_moderation_events
      WHERE moderator_id=current_setting('engi_test.admin')::uuid
        AND project_id IN (current_setting('engi_test.approve_project')::uuid,
                           current_setting('engi_test.reject_project')::uuid)) <> 2 THEN
    RAISE EXCEPTION 'Missing project moderation audit events';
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

-- Still required: real JWT/PostgREST end-to-end tests and independent
-- additional real-session coverage; GUC simulation is not a JWT test.
