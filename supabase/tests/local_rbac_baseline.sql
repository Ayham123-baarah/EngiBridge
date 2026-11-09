-- LOCAL TEST FIXTURE ONLY: not a deployable migration.
-- Creates a minimal, isolated mock of the pre-RBAC EngiBridge schema.
-- The Marketplace table/permissions/policies below are copied from PR #8.
-- No live account data, credentials, or production connections are used.
CREATE ROLE anon NOLOGIN;
CREATE ROLE authenticated NOLOGIN;
CREATE SCHEMA auth;
CREATE FUNCTION auth.uid()
RETURNS uuid LANGUAGE sql STABLE
AS $auth_uid$
  SELECT NULLIF(current_setting('request.jwt.claim.sub', true),'')::uuid;
$auth_uid$;
GRANT USAGE ON SCHEMA auth TO authenticated,anon;
GRANT EXECUTE ON FUNCTION auth.uid() TO authenticated,anon;

CREATE TABLE public.profiles (
 id uuid PRIMARY KEY,
 display_name text NOT NULL DEFAULT 'Engineer',
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.profiles FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.profiles TO authenticated;
GRANT UPDATE(display_name) ON public.profiles TO authenticated;
CREATE POLICY "Users can read own profile"
ON public.profiles FOR SELECT TO authenticated
USING ((SELECT auth.uid()) = id);
CREATE POLICY "Users can update own display name"
ON public.profiles FOR UPDATE TO authenticated
USING ((SELECT auth.uid()) = id)
WITH CHECK ((SELECT auth.uid()) = id);

-- Independent, synthetic accounts for integration tests.
INSERT INTO public.profiles(id, display_name) VALUES
 ('00000000-0000-4000-8000-000000000001','Local Test Owner'),
 ('00000000-0000-4000-8000-000000000002','Local Test Moderator'),
 ('00000000-0000-4000-8000-000000000003','Local Test Student'),
 ('00000000-0000-4000-8000-000000000004','Local Test Stranger');

-- Exact Marketplace listing SQL tracked in PR #8.
-- EngiBridge Marketplace: listing foundation.
-- Applied to Supabase as migration 20261108163950 / marketplace_listings_foundation.
-- This is the tracked source for the applied migration; do not replay on live.
--
-- The marketplace is independent from the curated engineering catalog.
-- Every signed-in user may sell or buy; seller_id points to profiles.id.
-- Prices are in ILS (shekels) ONLY; there is no currency column.
-- Images go in Supabase Storage and a future listing_images relation.
-- Conversations/messages and admin approvals are separate phases.
--
-- Security at this stage:
-- * All new listings have status = pending by default.
-- * Authenticated users may INSERT only listing content and their own id.
-- * status, id, timestamps cannot be supplied by the client on INSERT.
-- * Authenticated users may SELECT approved listings and their own listings.
-- * No client UPDATE or DELETE permission in this first migration.
--   Future edit/sold flows must preserve admin approval guarantees.

CREATE TABLE public.marketplace_listings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),

  seller_id uuid NOT NULL
    REFERENCES public.profiles (id) ON DELETE CASCADE,

  title text NOT NULL
    CONSTRAINT marketplace_title_valid CHECK (
      title = btrim(title)
      AND char_length(title) BETWEEN 5 AND 120
    ),

  description text NOT NULL
    CONSTRAINT marketplace_description_valid CHECK (
      description = btrim(description)
      AND char_length(description) BETWEEN 10 AND 5000
    ),

  price_ils numeric(12, 2) NOT NULL
    CONSTRAINT marketplace_price_positive CHECK (price_ils > 0),

  -- This is *available* inventory, not the original number of items.
  -- 0 is reserved for sold-out listings.
  quantity_available integer NOT NULL DEFAULT 1,

  item_condition text NOT NULL
    CONSTRAINT marketplace_condition_allowed CHECK (
      item_condition IN ('new', 'used')
    ),

  status text NOT NULL DEFAULT 'pending'
    CONSTRAINT marketplace_status_allowed CHECK (
      status IN ('pending', 'approved', 'rejected', 'sold')
    ),

  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT marketplace_quantity_matches_status CHECK (
    (status = 'sold' AND quantity_available = 0)
    OR
    (status <> 'sold' AND quantity_available BETWEEN 1 AND 10000)
  )
);

-- Users must not be able to bypass approval by editing status,
-- setting timestamps, or changing another user's seller_id.
ALTER TABLE public.marketplace_listings ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.marketplace_listings FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.marketplace_listings TO authenticated;
GRANT INSERT (
  seller_id,
  title,
  description,
  price_ils,
  quantity_available,
  item_condition
) ON TABLE public.marketplace_listings TO authenticated;

CREATE POLICY "Approved listings visible; owners see own submissions"
ON public.marketplace_listings
FOR SELECT TO authenticated
USING (
  status = 'approved'
  OR (SELECT auth.uid()) = seller_id
);

CREATE POLICY "Authenticated owners can submit pending listings"
ON public.marketplace_listings
FOR INSERT TO authenticated
WITH CHECK (
  (SELECT auth.uid()) = seller_id
  AND status = 'pending'
);

CREATE INDEX marketplace_listings_status_created_idx
ON public.marketplace_listings (status, created_at DESC);

CREATE INDEX marketplace_listings_seller_created_idx
ON public.marketplace_listings (seller_id, created_at DESC);

-- Keep database-controlled modification time. No user may set updated_at.
CREATE FUNCTION public.engi_marketplace_listings_update_timestamp()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.engi_marketplace_listings_update_timestamp()
FROM PUBLIC, anon, authenticated;

CREATE TRIGGER engi_marketplace_listing_updated_at
BEFORE UPDATE ON public.marketplace_listings
FOR EACH ROW
EXECUTE FUNCTION public.engi_marketplace_listings_update_timestamp();

-- Next phases (not part of this migration):
-- 1. Admin authorization and a secure approval/rejection workflow.
-- 2. Owner edits automatically returning approved listings to pending.
-- 3. Sold-state/inventory transactions.
-- 4. Private Supabase Storage + listing image paths with owner/RLS rules.
-- 5. Listing-scoped conversations and realtime messages with participant RLS.
-- 6. Optional WhatsApp contact preferences.

