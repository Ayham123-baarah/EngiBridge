# Listing images (backend work in progress)

- Existing JSON POST /marketplace stays compatible. Authenticated multipart POST /marketplace/with-images takes one JSON string field details and 1–5 ordered files named images. First is the cover.
- Max 5 MiB per file, 16 megapixels; decode JPEG/PNG/WebP still images, resize to max 1600px and re-encode WebP without EXIF. Store generated filenames in PostgreSQL, files under backend/var/listing-images or LISTING_MEDIA_DIR. Back up both separately.
- New listings are pending. Public image routes require APPROVED; private routes require the seller or an active moderator. Existing records have empty image arrays.
- Failed database insertion triggers cleanup. Crash recovery, quotas and upload rate limits are still needed before production.
- Dependency lock resolution is temporary on this feature branch. Do not merge or apply the migration to normal data before passing tests and committing the lock.
- Flutter selection, preview, public gallery and private image display still need implementation.

The first CI run detected a high-severity advisory in sharp <=0.35.5-rc.1. Pin sharp 0.35.5 as recommended by the audit; do not bypass audits. Integration tests cover upload validation and pre/post-approval access. E2E explicitly requires an isolated local test database.
