# EngiBridge: NestJS account administration and catalog

## Current source of truth
- Login, Signup, Logout, profiles, roles: **NestJS / local PostgreSQL**.
- Active Components/Marketplace product browser and administration: **NestJS / local PostgreSQL**.
- Local verification on November 26, 2026 recorded 11 categories, 37 subcategories, 51 components, 50 locally served images and 3 marketplace listings. Two legacy listings were imported through verified seller mapping. See [migration status](retire-supabase.md).
- Old Flutter screens remain available in Git history. Projects are under development; legacy auth credentials were not imported. Cloud retirement remains pending recovery verification.

## Apply database migration (Windows, in backend/)
1. Back up your local PostgreSQL database first.
2. Run `npx.cmd prisma migrate deploy --config ./prisma7.config.ts`.
3. Run `npx.cmd prisma generate --config ./prisma7.config.ts`.
4. Run `npm.cmd test`, `npm.cmd run build`, and `npm.cmd run test:e2e` against a disposable test database (the e2e tests create and modify users).
5. Start the server with `npm.cmd run start:dev`.

The Prisma migrations preserve existing User rows. The integration tests MUST run only against a separate disposable test database, not your development database. A new empty catalog schema is
created; do **not** expect Supabase products to appear automatically.

## Assign the first OWNER
Register the intended account through Sign Up first, build the backend (`npm.cmd run build`), then **from the backend
directory on the trusted development machine**, in PowerShell:

```powershell
$env:OWNER_EMAIL = "YOUR_EXISTING_ACCOUNT_EMAIL"
node scripts/bootstrap-owner.mjs
Remove-Item Env:OWNER_EMAIL
```

The script works only if no OWNER exists; it never accepts an arbitrary JWT or
creates an owner over HTTP. Other admins cannot promote themselves or users to
OWNER. Restart/re-login (or refresh) to display the admin dashboard.

## Roles
| Actor | View users | Promote USER/ADMIN | Suspend accounts | Manage components |
|---|---|---|---|---|
| USER | no | no | no | no |
| ADMIN | yes | no | USER accounts only | yes |
| OWNER | yes | USER ⇄ ADMIN only | all non-OWNER accounts | yes |

Server validates roles on every protected request against PostgreSQL, not JWT
claims. Suspending an account blocks future login and API requests even with
an unexpired JWT. Self-suspension and all in-API OWNER changes are blocked.

## Catalog API
- GET /catalog/categories, /catalog/subcategories, /components (public)
- POST /catalog/categories, /subcategories (ADMIN/OWNER)
- POST /catalog/components (ADMIN/OWNER)
- PATCH /catalog/components/:id (ADMIN/OWNER)
- DELETE /catalog/components/:id (ADMIN/OWNER)

Product data is stored in CatalogComponent with optional category, subcategory,
supplier URL, image URL, price in NIS, description and featured flag.

## Historical data migration rule
If recovery from the legacy source is required, export a verified backup of
engi_catalog_categories, engi_catalog_subcategories and engi_catalog_components;
review source counts and IDs, then import into PostgreSQL. Do not delete old
Supabase rows unless counts, field integrity, images and URL references are
verified and an independent backup is retained. No automatic cross-database
copy is attempted without real source data.

## Regression testing
- Login/Signup/Logout and F5 session persistence.
- OWNER dashboard visible only to OWNER/ADMIN.
- USER cannot access GET /users (403).
- ADMIN cannot change roles; OWNER can promote USER → ADMIN and back.
- Neither role can assign OWNER through HTTP.
- ADMIN can suspend USER; suspended account login and JWT reject.
- OWNER account cannot be suspended or self-demoted via HTTP.
- Public catalog reads without login.
- Add, edit, delete a catalog component; category/subcategory linkage validated.
- Old Supabase database has not been altered.

## Historical catalog import (not normal developer setup)
The original exports are no longer included in the active checkout. Keep authorized copies privately or consult the recovery guide. New developers should use the synthetic seed described in the backend README.

Export each of these public tables as JSON arrays and save them locally under
`backend/import-data/` (the folder is gitignored):
- `engi_catalog_categories.json`
- `engi_catalog_subcategories.json`
- `engi_catalog_components.json`

Then from `backend/` run:
```powershell
node scripts/import-legacy-catalog.mjs ./import-data
node scripts/import-legacy-catalog.mjs ./import-data --apply
```
The first command checks source IDs, relations and counts without writing.
The second requires an EMPTY target catalog, inserts in a transaction,
and verifies row counts. Existing data is never overwritten, and exports
must not contain secrets.

## Marketplace sales
- `GET /marketplace/approved` is public and shows only approved listings.
- `GET /marketplace/mine` and `POST /marketplace` require a NestJS JWT.
- `GET /marketplace/pending` and `PATCH /marketplace/:id/review` require ADMIN/OWNER.
- Submissions begin PENDING. Only moderators can approve or reject.
- Seller identity comes from verified JWT, not submitted form fields.
- Two legacy listings were imported through verified local OWNER mapping. Do not automatically import seller accounts or credentials.

## Server-side sessions and password change
- POST `/auth/logout` requires JWT and increments the token version in PostgreSQL,
  invalidating all issued access tokens for that user.
- PATCH `/auth/password` requires JWT, the current password and a valid new
  password, then revokes all prior sessions.
- Flutter Sign Out attempts to revoke the session and always clears local storage.
  If the API is unreachable, only the local token is cleared; an intercepted JWT
  may remain valid until its one-hour expiration.
- Login must be performed again after the migration because pre-migration JWTs
  don't contain tokenVersion.

## Owner/admin workflow and testing
- No user can assign OWNER in Sign Up or via HTTP API.
- Initial OWNER is granted only with the trusted local setup script.
- Existing OWNER can assign ADMIN to ordinary USER accounts, and demote them.
- ADMIN cannot modify OWNER or other ADMIN accounts.
- `npm.cmd run test:e2e` is destructive to the *test database* it targets;
  run only with isolated test DB credentials, as GitHub Actions does.
