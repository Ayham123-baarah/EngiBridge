# EngiBridge — repository development instructions

EngiBridge is a Computer Engineering graduation project: a marketplace,
engineering project portfolio, community and planned AI tools. This file is the
entry point for coding agents and contributors; apply the existing
[backend instructions](backend/AGENTS.md) when working under `backend/`.

## Start every task with current evidence

- Inspect the active branch, working tree, relevant code and tests before
  changing anything. Fetch the intended remote branch when possible; never
  overwrite uncommitted work or force-push.
- Read [project scope](docs/PROJECT_OVERVIEW.md),
  [architecture](docs/ARCHITECTURE.md) and [roadmap](docs/ROADMAP.md) as needed.
  Use [decisions](docs/DECISIONS.md) for cross-cutting constraints and
  [testing](docs/TESTING.md) for verification. Read only the relevant detailed
  documents; older feature documents record historical design decisions, not
  necessarily current behavior. Code, migrations and tests establish reality.
- For AI tasks, also read [AI architecture](docs/AI_ARCHITECTURE.md).
  Proposed behavior is not implemented behavior.
- Clarify important ambiguities (scope, data deletion, credentials, paid
  provider selection, breaking contracts) before irreversible actions.
  Do not create dummy features or advertise unfinished functionality.

## Implementation standards

- Keep changes focused, consistent with existing architecture, and backwards
  compatible unless a migration is explicitly planned. Avoid parallel
  implementations of the same feature, unrelated redesigns and dependency
  additions without a clear reason.
- Flutter: reuse the shared design system, theme and localization; keep
  presentation in screens/widgets, data access in repositories/services,
  and typed response models where appropriate. Preserve Arabic RTL, English,
  light/dark modes, responsive layouts and real loading/empty/error states.
  See [design system](docs/DESIGN_SYSTEM.md).
- NestJS: retain modular controllers/services, DTO validation and Prisma
  access patterns. Use the server-enforced auth, authorization, ownership,
  moderation and account-status checks; the UI is never the security boundary.
  Follow `backend/AGENTS.md` for framework conventions.
- PostgreSQL: make schema changes with reviewed Prisma migrations, not
  manual edits to shared databases. Preserve data; never run reset, seed or
  destructive commands against real development/demo/production databases.
- No committed secrets, API keys, personal user data, real database backups,
  or private supplier/media exports. Use environment variables and safe
  example placeholders. Never send unrestricted app data to an AI provider.
- Every button must have a clear, useful action. Remove duplicate/no-op
  controls without removing distinct capabilities or accessibility.

## Workflow and completion

1. Agree on a small outcome and acceptance criteria; use one feature or fix
   branch per coherent change (base: current agreed integration branch).
2. Implement with regression tests, including denied/invalid inputs and
   loading/error/empty states where relevant.
3. Run the checks in [testing](docs/TESTING.md) appropriate to the change.
   For cross-stack features, run both frontend and backend checks. State
   exactly what could not be exercised; do not claim CI or live tests passed
   if they were not run.
4. Review the diff for security, regressions, redundant UI, unintended
   changes and broken links. For user-facing changes, review real screens.
5. Update the relevant documentation/roadmap and commit with a clear
   message. Prefer a PR into the integration branch; use a direct
   fast-forward update only when explicitly agreed for a scoped task.
6. Report the result, verification, remaining caveats and exact branch/commit.
   Avoid force pushes, surprise production deploys or expensive operations.

Do not turn every small fix into a broad architectural rewrite. Finish the
requested outcome and leave a reliable path for the next contributor.
