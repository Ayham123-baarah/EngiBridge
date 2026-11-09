-- STAGING ONLY: Run AFTER the app-owner RBAC migration.
-- Read-only catalog checks; no account changes, content updates, or deployments.
-- These checks are NOT a substitute for signed-in RLS integration tests.
DO $tests$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='public' AND c.relname='user_roles' AND c.relrowsecurity
  ) THEN
    RAISE EXCEPTION 'user_roles RLS disabled or table missing';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='public' AND c.relname='admin_permissions' AND c.relrowsecurity
  ) THEN
    RAISE EXCEPTION 'admin_permissions RLS disabled or table missing';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='public' AND c.relname='project_submissions' AND c.relrowsecurity
  ) THEN
    RAISE EXCEPTION 'project_submissions RLS disabled or table missing';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='public' AND c.relname='marketplace_moderation_events' AND c.relrowsecurity
  ) THEN
    RAISE EXCEPTION 'marketplace_moderation_events RLS disabled';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_index i
    JOIN pg_class t ON t.oid=i.indrelid
    JOIN pg_namespace n ON n.oid=t.relnamespace
    WHERE n.nspname='public' AND t.relname='user_roles'
      AND i.indisunique AND i.indpred IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'Missing single-owner partial unique index';
  END IF;
  IF has_table_privilege('authenticated','public.user_roles','INSERT')
    OR has_table_privilege('authenticated','public.user_roles','UPDATE')
    OR has_table_privilege('authenticated','public.user_roles','DELETE')
    OR has_table_privilege('authenticated','public.admin_permissions','INSERT')
    OR has_table_privilege('authenticated','public.admin_permissions','UPDATE')
    OR has_table_privilege('authenticated','public.admin_permissions','DELETE')
    OR has_table_privilege('authenticated','public.admin_audit_log','INSERT')
  THEN
    RAISE EXCEPTION 'Authenticated can directly change protected RBAC tables';
  END IF;
  IF has_table_privilege('authenticated','public.marketplace_listings','UPDATE')
    OR has_table_privilege('authenticated','public.project_submissions','UPDATE')
    OR has_column_privilege('authenticated','public.project_submissions','status','INSERT')
    OR has_column_privilege('authenticated','public.marketplace_listings','status','INSERT')
  THEN
    RAISE EXCEPTION 'Client can directly set moderation status';
  END IF;
  IF NOT has_column_privilege('authenticated',
    'public.marketplace_listings','rejection_reason','SELECT')
  THEN
    RAISE EXCEPTION 'Seller cannot read listing rejection reason';
  END IF;
  IF has_function_privilege('anon','public.engi_set_admin(uuid,boolean)','EXECUTE')
    OR has_function_privilege('anon','public.engi_set_admin_permission(uuid,text,boolean)','EXECUTE')
    OR has_function_privilege('anon','public.engi_moderate_marketplace_listing(uuid,text,text)','EXECUTE')
    OR has_function_privilege('anon','public.engi_moderate_project(uuid,text,text)','EXECUTE')
  THEN
    RAISE EXCEPTION 'Anonymous can execute privileged RPCs';
  END IF;
  IF NOT has_function_privilege('authenticated',
    'public.engi_set_admin(uuid,boolean)','EXECUTE')
    OR NOT has_function_privilege('authenticated',
      'public.engi_set_admin_permission(uuid,text,boolean)','EXECUTE')
  THEN
    RAISE EXCEPTION 'Owner RPCs not exposed for authenticated users';
  END IF;
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname IN (
      'engi_is_owner','engi_has_permission','engi_set_admin',
      'engi_set_admin_permission','engi_moderate_marketplace_listing',
      'engi_moderate_project'
    ) AND NOT p.prosecdef
  ) THEN
    RAISE EXCEPTION 'An RBAC helper is not SECURITY DEFINER';
  END IF;
  RAISE NOTICE 'RBAC catalog permission checks passed (not RLS behavior tests)';
END;
$tests$;

-- REQUIRED SEPARATE INTEGRATION TESTS (in staging only):
-- Authenticate as normal student, owner, and multiple least-privileged admins.
-- Verify inability to self-promote, to edit rows/permissions, or to call
-- owner-only RPCs. Grant review only, approve only, reject only, and all combos.
-- Submit Marketplace & project items as distinct users.
-- Verify pending and rejected submissions are invisible to unrelated users.
-- Verify approve-only may approve but cannot reject (and vice versa).
-- Verify unauthorized approval/rejection fails with 42501.
-- Verify second review of an already-reviewed item fails.
-- Verify every approved/rejected decision creates a moderator audit event.
-- Verify admin revocation immediately removes server-side permission.
-- Verify the verified owner has exactly one user_roles row.
