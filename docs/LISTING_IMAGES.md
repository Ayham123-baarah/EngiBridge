# Listing images (backend work in progress)

- Existing JSON POST /marketplace stays compatible. Authenticated multipart POST /marketplace/with-images takes one JSON string field details and 1–5 ordered files named images. First is the cover.
- Max 5 MiB per file, 16 megapixels; decode JPEG/PNG/WebP still images, resize to max 1600px and re-encode WebP without EXIF. Store generated filenames in PostgreSQL, files under backend/var/listing-images or LISTING_MEDIA_DIR. Back up both separately.
- New listings are pending. Public image routes require APPROVED; private routes require the seller or an active moderator. Existing records have empty image arrays.
- Failed database insertion triggers cleanup. Crash recovery, quotas and upload rate limits are still needed before production.
- Backend dependency lock was generated and audited by CI. Do not merge or migrate the normal database before full frontend and backend validation.
- Flutter selection uses file_selector on supported platforms, with up to five photos, local preview, removal and cover ordering. Upload is multipart with JWT; no-photo submissions retain the old JSON endpoint. Public cover/gallery and protected seller/moderator thumbnails use separate routes. Native device testing and dependency lock verification are pending.

The first CI run detected a high-severity advisory in sharp <=0.35.5-rc.1. Pin sharp 0.35.5 as recommended by the audit; do not bypass audits. Integration tests cover upload validation and pre/post-approval access. E2E explicitly requires an isolated local test database.

Home now combines catalog components and approved student listings by creation date, using the same listing-prefixed IDs as Marketplace details. Returning from Administration triggers a catalog reload in the active Home or Marketplace screen, preserving the navigation and filter state. Other clients still fetch fresh data on navigation or manual refresh; no real-time push is implemented.

## Listing taxonomy
New listings require a real catalog category; the selected subcategory must belong to it and is required if that category has subcategories. Existing listings retain null category links until explicitly edited. Both submission formats validate taxonomy on the server. Catalog deletion is restricted while listings reference it. Flutter fetches actual catalog choices, resets subcategory on parent change, sends IDs with the listing, and includes them in Home, product details, search and Marketplace category filters. Native/manual checks and automated verification of this change are pending.
