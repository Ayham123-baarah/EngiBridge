-- EngiBridge: restrict catalog reads to signed-in users.
-- Supabase applied migration version: 20261107201508
-- Supabase applied migration name: catalog_authenticated_read
--
-- Context:
-- Supabase RLS is enabled for the catalog tables, but their SELECT policies
-- currently include both anon and authenticated. Flutter's AuthGate protects
-- navigation only; it does not protect direct database API requests.
--
-- This migration changes only policy roles. It does NOT delete data,
-- alter component records, change images, or change storage access.
-- Existing authenticated users retain catalog SELECT access.
--
-- IMPORTANT: component-images is a PUBLIC storage bucket. Its image URLs
-- remain publicly accessible; protecting those requires a separate decision.

ALTER POLICY "Read Engi catalog categories"
  ON public.engi_catalog_categories
  TO authenticated;

ALTER POLICY "Read Engi catalog subcategories"
  ON public.engi_catalog_subcategories
  TO authenticated;

ALTER POLICY "Read Engi catalog components"
  ON public.engi_catalog_components
  TO authenticated;

-- Verification (read-only):
-- SELECT tablename, policyname, cmd, roles
-- FROM pg_policies
-- WHERE schemaname = 'public'
--   AND tablename IN (
--     'engi_catalog_categories',
--     'engi_catalog_subcategories',
--     'engi_catalog_components'
--   )
-- ORDER BY tablename;

-- Rollback, ONLY if consciously reverting the login requirement:
-- ALTER POLICY "Read Engi catalog categories"
--   ON public.engi_catalog_categories TO anon, authenticated;
-- ALTER POLICY "Read Engi catalog subcategories"
--   ON public.engi_catalog_subcategories TO anon, authenticated;
-- ALTER POLICY "Read Engi catalog components"
--   ON public.engi_catalog_components TO anon, authenticated;
