-- EngiBridge Marketplace foundation: private user profiles.
-- Applied to Supabase as 20261108142429 / marketplace_user_profiles.
-- The migration is reviewed against auth.users and existing catalog tables.
--
-- Purpose:
--   * One profile per auth account (same UUID).
--   * Existing users receive a profile through a one-time backfill.
--   * New auth signups receive a profile automatically via trigger.
--   * Authenticated users can read their own profile and edit their own
--     display_name only. Client-side INSERT/DELETE and id changes are forbidden.
--   * No passwords, email, seller status or admin status are stored here.
--
-- NOTE: Auth identity and passwords remain owned by Supabase Auth.

CREATE TABLE public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users (id) ON DELETE CASCADE,
  display_name text NOT NULL DEFAULT 'Engineer',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT profiles_display_name_length CHECK (
    display_name = btrim(display_name)
    AND char_length(display_name) BETWEEN 2 AND 80
  )
);

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.profiles FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.profiles TO authenticated;
GRANT UPDATE (display_name) ON TABLE public.profiles TO authenticated;

CREATE POLICY "Users can read own profile"
ON public.profiles
FOR SELECT
TO authenticated
USING ((SELECT auth.uid()) = id);

CREATE POLICY "Users can update own display name"
ON public.profiles
FOR UPDATE
TO authenticated
USING ((SELECT auth.uid()) = id)
WITH CHECK ((SELECT auth.uid()) = id);

-- Updated timestamps are maintained by PostgreSQL, not the Flutter client.
CREATE FUNCTION public.engi_profiles_update_timestamp()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.engi_profiles_update_timestamp()
FROM PUBLIC, anon, authenticated;

CREATE TRIGGER engi_profiles_updated_at
BEFORE UPDATE ON public.profiles
FOR EACH ROW
EXECUTE FUNCTION public.engi_profiles_update_timestamp();

-- This function is invoked by a database trigger, not by clients.
-- SECURITY DEFINER is needed to insert into profiles when an auth
-- user is created; use an empty search_path and schema-qualified references.
CREATE FUNCTION public.engi_profiles_on_auth_signup()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  safe_name text;
BEGIN
  safe_name := pg_catalog.btrim(
    coalesce(NEW.raw_user_meta_data ->> 'display_name', '')
  );

  INSERT INTO public.profiles (id, display_name)
  VALUES (
    NEW.id,
    CASE
      WHEN pg_catalog.char_length(safe_name) BETWEEN 2 AND 80
        THEN safe_name
      ELSE 'Engineer'
    END
  )
  ON CONFLICT (id) DO NOTHING;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.engi_profiles_on_auth_signup()
FROM PUBLIC, anon, authenticated;

CREATE TRIGGER engi_auth_user_profile_created
AFTER INSERT ON auth.users
FOR EACH ROW
EXECUTE FUNCTION public.engi_profiles_on_auth_signup();

-- Existing accounts predate the trigger. Backfill without changing Auth.
INSERT INTO public.profiles (id, display_name)
SELECT
  u.id,
  CASE
    WHEN pg_catalog.char_length(
      pg_catalog.btrim(coalesce(u.raw_user_meta_data ->> 'display_name', ''))
    ) BETWEEN 2 AND 80
      THEN pg_catalog.btrim(u.raw_user_meta_data ->> 'display_name')
    ELSE 'Engineer'
  END
FROM auth.users AS u
ON CONFLICT (id) DO NOTHING;

-- Post-deployment read-only verification:
-- SELECT (SELECT count(*) FROM auth.users) AS auth_accounts,
--        (SELECT count(*) FROM public.profiles) AS profiles;
-- SELECT policyname, cmd, roles, qual, with_check FROM pg_policies
--   WHERE schemaname = 'public' AND tablename = 'profiles';
-- SELECT tgname, tgenabled FROM pg_trigger
--   WHERE tgrelid = 'auth.users'::regclass AND NOT tgisinternal;
--
-- The schema is additive. Rollback involving DROP TABLE is destructive:
-- it can remove later-edited display names and requires explicit approval.
