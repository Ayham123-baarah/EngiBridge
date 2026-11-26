# Retire the legacy Supabase project safely

## Migration status — November 26, 2026

The following checks were completed successfully in the local development environment:

- Supabase Flutter dependencies removed.
- PostgreSQL catalog: 11 categories, 37 subcategories, and 51 components.
- Catalog images: 50 local images served successfully with HTTP 200.
- No remaining Supabase image URLs in the catalog database.
- Flutter static analysis: no issues found.
- Flutter tests: 20 passed.
- Backend unit tests: 31 passed.
- Backend build: successful.
- Prisma migrations: successfully applied to an isolated test database.
- Backend end-to-end tests: 2 passed.
- Legacy Flutter screens and Supabase migration/test files removed from the active repository tree.

The historical migration instructions below are retained for reference. They are not required for normal application startup.

Final cloud project deletion remains pending backup recovery verification.

The active Flutter application uses NestJS/PostgreSQL for registration, login,
account administration, the electronic component catalog, and student listings.
No active Flutter Supabase SDK is installed.

## Source inventory (read-only, checked November 2026)
- `engi_catalog_categories`: 10 rows; imported locally, giving 11 with the local test category.
- `engi_catalog_subcategories`: 36 rows; imported locally, giving 37.
- `engi_catalog_components`: 50 rows; imported locally, giving 51 with the local test component.
- `marketplace_listings`: 2 legacy PENDING listings from one verified seller email
  that matches the local OWNER account. Original UUIDs and approval state are preserved.
- `profiles` / legacy auth: 3 each. Supabase password hashes/sessions are NOT imported.
  Existing NestJS users use their own credentials. Other legacy users must register afresh.
- `storage.objects`: 50 WEBP images in bucket `component-images` (~632 KB total).
  Before migration all 50 catalog image URLs pointed at legacy storage; local verification on November 26 confirmed that none remain in the local catalog.
- No persisted engineering-project tables were found in the public schema.
  The current Projects page is a placeholder, not a functioning Supabase integration.
- Old screens have been removed from the active tree and are available through Git history.

## Historical migration procedure (do not run during normal setup)

The original supplier exports, research cache and one-time listing/image migration scripts are no longer distributed in the active tree. If recovery is necessary, inspect [the pre-cleanup revision](https://github.com/Ayham123-baarah/EngiBridge/tree/a9e9e54211b553c0cf243af3ee62591706dbe6aa) in a separate worktree. Do not restore third-party assets to the shared branch without verifying redistribution rights. The commands below refer to that historical revision. Before updating an existing checkout, retain a private local copy of any historical exports you still need.

From `backend/`:

1. Ensure all code is up to date and compile it: `git pull --ff-only`,
   `npm.cmd run build`.
2. Back up PostgreSQL using the local `pg_dump` utility; retain the backup
   **outside Git**. A database backup does NOT include filesystem images.
3. Keep the old Supabase instance unchanged during the migration.
4. The catalog import must already have been completed. Validate local counts:
   11 categories, 37 subcategories and 51 components.

## Import the two legacy listings

Only a trusted local operator may map legacy listings to a NestJS user.
A read-only query verified that the one legacy seller's email matches the local
OWNER account. Do not import their Supabase auth password or create credentials.

In PowerShell, inside `backend/`:

```powershell
$env:LEGACY_SELLER_EMAIL = Read-Host "Enter the verified existing OWNER email"
node scripts/import-legacy-listings.mjs
node scripts/import-legacy-listings.mjs --apply
Remove-Item Env:LEGACY_SELLER_EMAIL
```

The script refuses incorrect OWNER mapping, invalid source rows and ID collisions.
It is re-runnable and does not overwrite existing listings. Both imported listings
remain PENDING for moderation. It does not touch Supabase.

## Move images into NestJS local storage

In `backend/.env`, you may set:

```dotenv
CATALOG_MEDIA_DIR="./var/catalog-images"
MEDIA_PUBLIC_BASE_URL="http://localhost:3000"
```

For production use your public **HTTPS API origin** instead of localhost.
Images are stored as hash-named WEBP files; the API serves them from
`GET /media/catalog/:filename`. The folder is gitignored.

```powershell
node scripts/migrate-catalog-images.mjs
node scripts/migrate-catalog-images.mjs --apply
```

Downloads require temporary network access to the legacy public storage host,
verify HTTP and file signatures, and stop on an unexpected URL or conflict.
PostgreSQL image links are updated in a transaction only after all 50 files
are verified locally. An incomplete download can be retried.
Refresh the Flutter catalog and confirm image loading from the NestJS host.

**Back up the entire `backend/var/catalog-images/` directory separately.**
When moving servers, transfer the media files, set `CATALOG_MEDIA_DIR`,
and rewrite the API base URL if the domain changes. The HTTP route alone does
not provide durable hosting or automated object backup.

## Final acceptance criteria (before Supabase can be retired)

- All catalog records remain present and all 50 images load from the new media route.
- `GET /catalog/components` returns zero image URLs on `*.supabase.co`.
- Two legacy listings exist in `/marketplace/mine` for the OWNER, initially PENDING.
- Existing local approved Marketplace listing is still available.
- Registration, login, profiles, admin review and category management work offline
  from Supabase.
- The image directory and PostgreSQL dumps are backed up independently and verified.
- Decide what to do with the two other unused legacy auth accounts; credentials
  cannot be safely migrated. They may sign up via NestJS.
- Project creation and AI tools are separate unfinished features, **not**
  missing Supabase records; do not claim they are implemented.
- Do not delete Supabase until the above checks and a recovery exercise pass.

The old Supabase project and its 50 Storage objects remain untouched by these scripts.
