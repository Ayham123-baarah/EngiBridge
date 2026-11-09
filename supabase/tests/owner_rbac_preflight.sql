-- SAFE PRE-DEPLOYMENT CHECK: read-only. May run against the existing
-- EngiBridge database before RBAC deployment; does not modify any rows.
-- A passing result verifies prerequisites, NOT migration or RLS behavior.
DO $preflight$
DECLARE
  v_missing text;
BEGIN
  SELECT string_agg(format('%s.%s (%s)', required.table_name,
                           required.column_name, required.data_type), ', ')
    INTO v_missing
  FROM (
    VALUES
      ('profiles', 'id', 'uuid'),
      ('profiles', 'display_name', 'text'),
      ('marketplace_listings', 'id', 'uuid'),
      ('marketplace_listings', 'seller_id', 'uuid'),
      ('marketplace_listings', 'title', 'text'),
      ('marketplace_listings', 'description', 'text'),
      ('marketplace_listings', 'price_ils', 'numeric'),
      ('marketplace_listings', 'quantity_available', 'integer'),
      ('marketplace_listings', 'item_condition', 'text'),
      ('marketplace_listings', 'status', 'text'),
      ('marketplace_listings', 'created_at', 'timestamp with time zone')
  ) AS required(table_name, column_name, data_type)
  LEFT JOIN information_schema.columns AS actual
    ON actual.table_schema = 'public'
   AND actual.table_name = required.table_name
   AND actual.column_name = required.column_name
   AND actual.data_type = required.data_type
  WHERE actual.column_name IS NULL;

  IF v_missing IS NOT NULL THEN
    RAISE EXCEPTION 'RBAC prerequisites missing or mismatched: %', v_missing;
  END IF;

  IF EXISTS (
    SELECT 1
    FROM (VALUES ('profiles'), ('marketplace_listings')) AS required(table_name)
    JOIN pg_class c ON c.relname = required.table_name
    JOIN pg_namespace n ON n.oid = c.relnamespace AND n.nspname = 'public'
    WHERE c.relrowsecurity IS FALSE
  ) THEN
    RAISE EXCEPTION 'An existing public application table has RLS disabled';
  END IF;

  IF to_regclass('public.user_roles') IS NOT NULL
     OR to_regclass('public.project_submissions') IS NOT NULL THEN
    RAISE EXCEPTION 'RBAC objects already exist; reconcile migrations first';
  END IF;

  IF to_regprocedure('auth.uid()') IS NULL THEN
    RAISE EXCEPTION 'Supabase auth.uid() is unavailable';
  END IF;

  IF NOT has_column_privilege('authenticated',
       'public.marketplace_listings', 'id', 'SELECT')
    OR NOT has_column_privilege('authenticated',
       'public.marketplace_listings', 'title', 'SELECT')
    OR NOT has_column_privilege('authenticated',
       'public.marketplace_listings', 'description', 'SELECT')
    OR NOT has_column_privilege('authenticated',
       'public.marketplace_listings', 'status', 'SELECT')
    OR NOT has_column_privilege('authenticated',
       'public.marketplace_listings', 'created_at', 'SELECT')
    OR NOT has_column_privilege('authenticated',
       'public.marketplace_listings', 'seller_id', 'INSERT')
    OR NOT has_column_privilege('authenticated',
       'public.profiles', 'id', 'SELECT')
    OR NOT has_column_privilege('authenticated',
       'public.profiles', 'display_name', 'SELECT')
  THEN
    RAISE EXCEPTION 'Missing prerequisites for current Marketplace/profile workflows';
  END IF;

  IF has_column_privilege('authenticated',
       'public.marketplace_listings', 'status', 'INSERT')
    OR has_column_privilege('authenticated',
       'public.marketplace_listings', 'status', 'UPDATE')
  THEN
    RAISE EXCEPTION 'The existing Marketplace allows client status writes';
  END IF;

  RAISE NOTICE 'RBAC preflight passed: baseline schema, RLS and privileges compatible';
END;
$preflight$;
