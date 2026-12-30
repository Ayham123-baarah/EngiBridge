# EngiBridge contributor guide

EngiBridge is a Computer Engineering graduation project. Use the current
source, migrations and tests for implementation details.

## Before starting

- Check the branch and working tree; preserve other contributors' changes.
- Read the [project overview](docs/PROJECT_OVERVIEW.md), relevant
  [architecture](docs/ARCHITECTURE.md) and [roadmap](docs/ROADMAP.md).
- Agree on the expected outcome and acceptance criteria. Keep changes
  focused and avoid unnecessary changes to the existing stack.

## Development conventions

- Reuse the Flutter design system, theme, localization and repositories.
  Preserve responsive layouts, Arabic RTL and English, light and dark
  appearance, and meaningful loading, empty and error states.
- Keep NestJS controllers, services, DTO validation and Prisma access
  consistent with the existing code. Enforce authorization and ownership
  on the server.
- Use reviewed Prisma migrations for schema changes, and a disposable
  database for integration tests. Preserve actual application data.
- Never commit credentials, personal user data or database backups.
- Ensure each UI action has a clear purpose. Do not advertise incomplete
  features as functional.

## Review and merge

Use a scoped branch and reviewed pull request where appropriate. Add
regression coverage, run relevant [checks](docs/TESTING.md), inspect
changes and update affected documentation. For UI changes, check actual
screens as well as automated tests. Report any checks that could not be
run; do not force-push over other contributors' work.
