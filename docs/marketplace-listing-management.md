# Marketplace listing management (backend foundation)

The moderation status remains PENDING / APPROVED / REJECTED. Availability is independently AVAILABLE / SOLD / ARCHIVED. Existing listings default to AVAILABLE, revision 0. Archive preserves the database record and media for future conversation references; archived items are hidden from public feeds, seller lists, moderation queues and image routes. Sold items stay in the seller list but not public feeds. No payment or checkout is introduced.

Authenticated seller endpoints:
- PATCH /marketplace/:id — full listing details (same fields as create), revision, optional retainImageFiles (array of existing image filenames; omit to keep all).
- PATCH /marketplace/:id/with-images — multipart details JSON with the same fields, plus new images; total retained + new <= 5.
- PATCH /marketplace/:id/sold — { revision }, only published available listings.
- PATCH /marketplace/:id/archive — { revision }, soft removal.
- GET /marketplace/mine — includes description, condition, dates, availability and revision.

Every mutation uses the seller identity from JWT and a revision compare-and-swap; edits reset moderation to PENDING. The admin review endpoint now requires the revision supplied by the pending queue. Reload and retry on HTTP 409. Images use immutable names; failed competing updates clean only their new files. Existing no-photo listings remain supported.

The Flutter seller screen now uses the same form for create and edit, displays sold listings separately, and confirms sale/removal. Existing photos can be retained, removed or reordered; new uploads follow retained photos (a new cover requires removing retained photos). Photos remain optional to support existing no-photo listings. Apply migration, generate Prisma client, and run backend and Flutter tests before integrating. Do not deploy independently of the matching admin client.

Current seller photo policy (supersedes the earlier optional-photo policy): 1–5 still images for create/edit, up to 25 MiB per file and 64 MP per image. JPEG, PNG, WebP, AVIF, TIFF and still GIF are decoded and normalized to metadata-free WebP (max 1600 px per side). HEIC/HEIF and BMP are converted on the client when its platform codec supports them; HEIC on the server requires a compatible Sharp/libvips decoder and is not guaranteed by the bundled binaries. Unsupported, malformed, animated, and oversized files are still rejected; the server reports the failing upload index. Existing listings are untouched. No migration or new dependency required.

Seller specifications use separate optional name/value rows. Empty rows are ignored, partial rows are rejected, existing stored strings are split at their first colon, and the API still receives the same Name: Value strings (max 30, 250 characters each). No migration required.
