# EngiBridge Backend

NestJS API backed by PostgreSQL 17 and Prisma 7. See the [project README](../README.md) for Flutter setup.

## Local setup (Windows PowerShell)

Use Node.js 24 and local PostgreSQL. Create a development database and role. Copy `.env.example` to `.env` and replace placeholders with your own credentials and JWT secret. Never commit `.env`.

```powershell
npm.cmd ci
npx.cmd prisma generate --config ./prisma7.config.ts
npx.cmd prisma migrate deploy --config ./prisma7.config.ts
npm.cmd run build
npm.cmd run start:dev
```

The default API origin is http://localhost:3000. For an Android emulator use Flutter's `--dart-define=API_BASE_URL=http://10.0.2.2:3000`; physical devices need a reachable API origin. New local image references can use `/media/catalog/<hash>.webp`. Flutter resolves these paths and previous localhost image URLs against the configured API origin. Existing PostgreSQL records are unchanged. Native-device networking still needs a real device/emulator check. Catalog media is stored separately in the local directory configured by `CATALOG_MEDIA_DIR`.

## Tests

```powershell
npm.cmd test
npm.cmd run build
```

Use a separate disposable PostgreSQL database for `npm.cmd run test:e2e`. Set `DATABASE_URL` to that database and apply migrations before running E2E tests. Never run them against your normal development database.

## Catalog and accounts

A fresh database contains schema only. For a standalone demonstration without supplier data, create a dedicated local database named `engibridge_dev` or `engibridge_demo`, configure `DATABASE_URL` for it, apply migrations and build as above. Run `node scripts/seed-demo-catalog.mjs` to preview, then `node scripts/seed-demo-catalog.mjs --apply` to insert 4 categories, 4 subcategories and 8 synthetic components. The script refuses production, other database names and non-empty catalogs; it does not create users or listings. Demo images are intentionally absent. See the [admin guide](../docs/admin-catalog-migration.md) for owner setup. Supplier data and images require separate review before distribution. Do not run historical migration scripts during normal installation.

Keep PostgreSQL backups and media backups separately, outside Git. See the [migration and recovery notes](../docs/retire-supabase.md).

## Marketplace order lifecycle

- Pending orders are cancelled and stock is restored when a participant is suspended or deleted. Accepted orders must be resolved before account deletion; a suspension leaves accepted orders available for review.
- Completed, rejected and cancelled records survive account or listing deletion. Deleted counterparties appear as Former account.
- Admin and owner accounts can review all orders in Administration → Orders. Active orders unchanged for 72 hours or associated with a suspended account are flagged for review. There is no automatic time-based cancellation.
- Administrative cancellation requires a reason and confirmation that payment and handover have not taken place. It is audited, notifies participants and restores stock once. Completed orders cannot be cancelled. Staff cannot use the administrative cancellation route for their own transactions.
- Regression coverage is in `test/account-deletion.e2e-spec.ts`. Run integration tests only with the explicitly configured disposable PostgreSQL database, never with development or demonstration data. The existing manually triggered EngiBridge checks workflow prepares a disposable database automatically.
