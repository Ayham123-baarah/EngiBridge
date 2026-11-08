-- EngiBridge Marketplace: PROPOSAL ONLY, NOT DEPLOYED.
-- Requires live migration 20261108163950_marketplace_listings_foundation.
-- Do not apply until owner reviews and explicitly approves.
-- Do not seed an admin by display_name or editable user metadata.
-- First admin assignment must use a verified auth.users UUID in a
-- separate operator-only transaction AFTER the owner chooses the account.
--
-- The admin registry has NO client INSERT/UPDATE/DELETE grants.
-- Only a SECURITY DEFINER RPC with a server-verified admin lookup can
-- approve/reject pending listings; normal users cannot set status.

-- Step 1: protected admin registry. No client-facing table policies.
CREATE TABLE public.marketplace_admins (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  granted_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.marketplace_admins ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.marketplace_admins FROM PUBLIC, anon, authenticated;

-- Step 2: safe, read-only role check using the signed JWT's user ID.
CREATE FUNCTION public.engi_is_marketplace_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.marketplace_admins AS a
    WHERE a.user_id = (SELECT auth.uid())
  );
$$;

REVOKE ALL ON FUNCTION public.engi_is_marketplace_admin()
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.engi_is_marketplace_admin()
  TO authenticated;

-- Step 3: admins can review all submissions including pending/rejected;
-- existing SELECT policy for sellers and approved-listing viewers remains.
CREATE POLICY "Admins can inspect all marketplace listings"
ON public.marketplace_listings
FOR SELECT TO authenticated
USING ((SELECT public.engi_is_marketplace_admin()));

-- Moderators need seller display names for listings under review,
-- NOT every account's profile, and NOT auth.users email or secrets.
CREATE POLICY "Marketplace admins can inspect listing seller profiles"
ON public.profiles
FOR SELECT TO authenticated
USING (
  (SELECT public.engi_is_marketplace_admin())
  AND EXISTS (
    SELECT 1
    FROM public.marketplace_listings l
    WHERE l.seller_id = public.profiles.id
  )
);

-- Step 4: immutable-to-clients moderation outcome on each listing.
-- Existing INSERT column grants omit these new columns; existing users
-- also have NO UPDATE grant on marketplace_listings.
ALTER TABLE public.marketplace_listings
  ADD COLUMN moderation_note text,
  ADD COLUMN moderated_at timestamptz,
  ADD COLUMN moderated_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL;

-- Step 5: review history for accountability (read-only to admins).
CREATE TABLE public.marketplace_moderation_events (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  listing_id uuid NOT NULL
    REFERENCES public.marketplace_listings(id) ON DELETE CASCADE,
  moderator_id uuid
    REFERENCES public.profiles(id) ON DELETE SET NULL,
  from_status text NOT NULL,
  to_status text NOT NULL CHECK (to_status IN ('approved', 'rejected')),
  review_note text,
  reviewed_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX marketplace_moderation_events_listing_idx
ON public.marketplace_moderation_events (listing_id, reviewed_at DESC);

ALTER TABLE public.marketplace_moderation_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.marketplace_moderation_events
  FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.marketplace_moderation_events
  TO authenticated;

CREATE POLICY "Admins can read marketplace moderation history"
ON public.marketplace_moderation_events
FOR SELECT TO authenticated
USING ((SELECT public.engi_is_marketplace_admin()));

-- Step 6: secure approval/rejection transaction.
-- No client role has UPDATE privilege on marketplace_listings; this
-- function checks the role again and writes the outcome + audit event.
CREATE FUNCTION public.engi_moderate_marketplace_listing(
  p_listing_id uuid,
  p_decision text,
  p_review_note text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_moderator uuid := auth.uid();
  v_prior_status text;
  v_note text := NULLIF(btrim(COALESCE(p_review_note, '')), '');
BEGIN
  IF v_moderator IS NULL OR NOT public.engi_is_marketplace_admin() THEN
    RAISE EXCEPTION 'Not authorized to moderate listings'
      USING ERRCODE = '42501';
  END IF;

  IF p_decision IS NULL OR p_decision NOT IN ('approved', 'rejected') THEN
    RAISE EXCEPTION 'Decision must be approved or rejected'
      USING ERRCODE = '22023';
  END IF;

  IF v_note IS NOT NULL AND char_length(v_note) > 1000 THEN
    RAISE EXCEPTION 'Review note cannot exceed 1000 characters'
      USING ERRCODE = '22023';
  END IF;

  IF p_decision = 'rejected' AND
     (v_note IS NULL OR char_length(v_note) < 5) THEN
    RAISE EXCEPTION 'A rejection reason of at least 5 characters is required'
      USING ERRCODE = '22023';
  END IF;

  SELECT status INTO v_prior_status
  FROM public.marketplace_listings
  WHERE id = p_listing_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Listing not found'
      USING ERRCODE = 'P0002';
  END IF;

  IF v_prior_status <> 'pending' THEN
    RAISE EXCEPTION 'Only pending listings may be moderated'
      USING ERRCODE = '22023';
  END IF;

  UPDATE public.marketplace_listings
  SET status = p_decision,
      moderation_note = v_note,
      moderated_by = v_moderator,
      moderated_at = now()
  WHERE id = p_listing_id;

  INSERT INTO public.marketplace_moderation_events (
    listing_id, moderator_id, from_status, to_status, review_note
  ) VALUES (
    p_listing_id, v_moderator, v_prior_status, p_decision, v_note
  );
END;
$$;

REVOKE ALL ON FUNCTION public.engi_moderate_marketplace_listing(
  uuid, text, text
) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.engi_moderate_marketplace_listing(
  uuid, text, text
) TO authenticated;

-- IMPORTANT: No user is elevated to admin by this schema migration.
-- An operator must later assign the verified user UUID separately.
-- Admin page/Flutter UI and tests follow after safe deployment.
