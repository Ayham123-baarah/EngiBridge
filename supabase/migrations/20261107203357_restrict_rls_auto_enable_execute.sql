-- EngiBridge security: restrict EXECUTE on an internal event-trigger function.
-- Applied in Supabase as 20261107203357 / restrict_rls_auto_enable_execute.
--
-- Preflight (verified on the live Supabase project before authoring this file):
--   public.rls_auto_enable() RETURNS event_trigger
--   SECURITY DEFINER, owner: postgres
--   event trigger: ensure_rls (ddl_command_end, enabled)
--   function EXECUTE was effectively available to anon and authenticated
--   through PostgreSQL's default PUBLIC execute grant.
--
-- This migration does not drop or replace the function, alter its owner,
-- or disable/change the event trigger. It only restricts function EXECUTE.
-- The event-trigger owner can continue invoking its own function.

REVOKE EXECUTE ON FUNCTION public.rls_auto_enable()
FROM PUBLIC, anon, authenticated;

-- Post-deployment verification (run as a read-only query):
--
-- SELECT
--   has_function_privilege('anon',
--     'public.rls_auto_enable()', 'EXECUTE') AS anon_can_execute,
--   has_function_privilege('authenticated',
--     'public.rls_auto_enable()', 'EXECUTE') AS authenticated_can_execute,
--   et.evtname,
--   et.evtenabled
-- FROM pg_event_trigger et
-- WHERE et.evtname = 'ensure_rls'
--   AND et.evtfoid = 'public.rls_auto_enable()'::regprocedure;
--
-- Expected: false, false, ensure_rls, O.
--
-- Rollback (only if intentionally restoring the former broad grant):
-- GRANT EXECUTE ON FUNCTION public.rls_auto_enable() TO PUBLIC;
--
-- Deployment tracking:
-- Applied to the live Supabase database after user approval.
-- Verified anon and authenticated EXECUTE privileges are false and
-- ensure_rls remains enabled. The security advisor warnings disappeared.
-- Merge this file as documentation; do not re-apply to production.
