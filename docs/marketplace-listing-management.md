# Marketplace listing management (backend foundation)

The moderation status remains PENDING / APPROVED / REJECTED. Availability is independently AVAILABLE / SOLD / ARCHIVED. Existing listings default to AVAILABLE, revision 0. Archive preserves the database record and media for future conversation references; archived items are hidden from public feeds, seller lists, moderation queues and image routes. Sold items stay in the seller list but not public feeds. No payment or checkout is introduced.

Authenticated seller endpoints:
- PATCH /marketplace/:id — full listing details (same fields as create), revision, optional retainImageFiles (array of existing image filenames; omit to keep all).
- PATCH /marketplace/:id/with-images — multipart details JSON with the same fields, plus new images; total retained + new <= 5.
- PATCH /marketplace/:id/sold — { revision }, only published available listings.
- PATCH /marketplace/:id/archive — { revision }, soft removal.
- GET /marketplace/mine — includes description, condition, dates, availability and revision.

Every mutation uses the seller identity from JWT and a revision compare-and-swap; edits reset moderation to PENDING. The admin review endpoint now requires the revision supplied by the pending queue. Reload and retry on HTTP 409. Images use immutable names; failed competing updates clean only their new files. Existing no-photo listings remain supported.

This commit is backend-first: the admin review client is updated for the revision contract, but seller edit/archive/sold buttons and Flutter model/repository integration are a separate follow-up. Until then, the old seller screen does not distinguish SOLD. Apply migration, generate Prisma client, run backend tests/build and database e2e tests before integrating. Do not deploy independently of the matching admin client.
