# EngiBridge

Engineering projects, electronic components and a student-to-student hardware
Marketplace. Computer Engineering graduation project.

## Current application stack

| Layer | Technology |
|---|---|
| Frontend | Flutter / Dart (Web and Android) |
| Backend | NestJS 12 / TypeScript |
| Database | PostgreSQL 17 |
| ORM | Prisma 7 |
| Authentication | Argon2id passwords, server-verified JWT |
| Authorization | USER / ADMIN / OWNER, suspended account protection |

**The active application runs on NestJS and PostgreSQL without Supabase dependencies.**

The legacy catalog data and 50 catalog images have been migrated to local PostgreSQL and backend filesystem storage, respectively.

One-time cloud migration scripts and supplier research exports are not distributed in the active tree. Historical revisions remain accessible through Git history.

The legacy cloud project and migration backups should be retained until recovery and final retirement checks are completed.

## Quick start on Windows

Install Node.js 24, PostgreSQL 17, Git and the Flutter SDK version used in [CI](.github/workflows/owner_rbac_flutter_checks.yml). Clone the repository, then open `backend/`:

```powershell
npm.cmd ci
```

Set up PostgreSQL, create `backend/.env` using `backend/.env.example`,
and use your own secure credentials / random JWT secret (64 hex characters).

```powershell
npx.cmd prisma migrate deploy --config ./prisma7.config.ts
npx.cmd prisma generate --config ./prisma7.config.ts
npm.cmd test
npm.cmd run build
npm.cmd run start:dev
```

The Backend runs on `http://localhost:3000`.

Open another terminal in the project root:

```powershell
flutter pub get
flutter run -d chrome --web-port 8081 --dart-define=API_BASE_URL=http://localhost:3000
```

Flutter must run with the NestJS server online. The first account signs up
with USER role. For secure first-owner promotion see
[the owner setup guide](docs/admin-catalog-migration.md). The account
management screen is visible to ADMIN/OWNER after re-login.

## Features
- Sign up, log in, secure logout and password change
- Persisted, validated JWT session and user profile display-name editing
- OWNER-only promotions USER ⇄ ADMIN
- ADMIN/OWNER account suspension, safe constraints and audit-friendly actions
- Public category and component browsing
- ADMIN/OWNER catalog editing
- Student Marketplace listings, own submissions, and moderation queue
- Engineering Projects: portfolio publishing, moderation, members, resources and interactions
- Community: posts, comments, reactions, follows, reporting and activity
- Messaging, notifications and marketplace orders
- AI feature previews (hidden by default until implemented)

## Validation and migration

See [admin and catalog migration guide](docs/admin-catalog-migration.md) for
safe migration, test cases and local database commands. The manually dispatched GitHub Actions checks run
Flutter analyzer/tests, NestJS tests/build and PostgreSQL integration checks.

## Development reference

Start with [AGENTS.md](AGENTS.md) for contributor/agent instructions. These
documents describe the current baseline, planned work and quality expectations:

- [Project overview](docs/PROJECT_OVERVIEW.md) and [architecture](docs/ARCHITECTURE.md)
- [Roadmap](docs/ROADMAP.md) and [technical decisions](docs/DECISIONS.md)
- [Testing and verification](docs/TESTING.md) and [design system](docs/DESIGN_SYSTEM.md)
- [AI architecture proposal](docs/AI_ARCHITECTURE.md) (not yet implemented)
- [ChatGPT / Codex workspace setup](docs/CHATGPT_WORKSPACE.md)

Use current code, migrations and tests as the source of truth; older detailed
feature notes may describe historical stages. Keep the reference current as
implementation lands.

## Work with a teammate

Work in separate Git branches, submit Pull Requests, review, and merge only
after checks pass. Never commit `backend/.env`, database exports or backups.

Each developer needs a separate local PostgreSQL database or a deliberately
shared database server with safe access. Cloning the Git repository does not
copy a running PostgreSQL database. For an independent developer catalog, use the [synthetic seed instructions](backend/README.md#catalog-and-accounts). Real supplier exports and media require a separate approved transfer.

## Legacy migration and recovery

See [local migration guide](docs/retire-supabase.md). PostgreSQL database backups **do not** include the local image files. Do not run legacy migration scripts as part of normal setup.
