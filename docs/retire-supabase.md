# Legacy migration and local recovery

The active application uses NestJS, PostgreSQL and Prisma. Supabase was retired from the active application; historical revisions remain in Git. The former cloud project has not been deleted.

## Verified local migration and recovery (2026-11-26)

- 2 users, 11 catalog categories, 37 subcategories, 51 components, 3 marketplace listings and 2 applied migrations were verified in a restored PostgreSQL backup.
- 50 local WEBP images were extracted from a separate media backup. The original local catalog images had been verified as served successfully by the API. The restore checks verified record counts and image count, not byte-for-byte equality of every database record.
- Legacy catalog data and images were migrated to PostgreSQL and backend filesystem storage. Two legacy listings were imported using verified seller mapping. Legacy authentication passwords and sessions were not imported; other users must register afresh.
- Projects and AI features remain under development. They are not missing migrated records.

## Recovery and ownership

- Keep database dumps, media backups, local seed data and environment configuration outside Git. A database dump does not contain local image files.
- Recover into a separate disposable PostgreSQL database first and verify expected records. Restore media to a separate directory before replacing any live files.
- The API serves hash-named WEBP images from `/media/catalog/:filename`. Keep `backend/var/catalog-images/` or the configured `CATALOG_MEDIA_DIR` backed up separately.
- Use synthetic seed data for independent developer setup; review supplier data and media rights before redistribution.
- The generic local catalog importer remains available for recovery. Do not run historical cloud migration scripts as part of normal setup.
- Historical migration instructions and retired scripts are preserved in Git, including revision `a9e9e54211b553c0cf243af3ee62591706dbe6aa`. Do not restore old supplier exports to the active tree.
- Do not delete the former cloud project without an explicit decision, verified backups and a review of remaining accounts and data ownership.
