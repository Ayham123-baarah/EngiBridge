# EngiBridge — verification and regression guide

The repository already contains Flutter unit/widget tests and NestJS Vitest
unit/E2E tests. Keep verification proportional to the task; a UI-only change
does not require unsafe access to a production database.

## Reproducible local checks

Use the versions pinned in [CI](../.github/workflows/owner_rbac_flutter_checks.yml).
Start from the current source and record the actual revision.

Frontend, repository root:

```powershell
flutter pub get
flutter analyze
flutter test
```

Use `flutter test test/path_to_test.dart` for the focused development loop,
then run the broader suite before merging a user-facing or shared change.
For a release or web-specific change, also run a relevant build and check
the application in a real browser.

Backend, `backend/`:

```powershell
npm.cmd ci
npx.cmd prisma generate --config ./prisma7.config.ts
npm.cmd test
npm.cmd run build
```

Only on a freshly configured, separate disposable PostgreSQL database:
apply migrations using `npx.cmd prisma migrate deploy --config ./prisma7.config.ts`
and run `npm.cmd run test:e2e`. Never aim E2E tests, migration experiments,
database reset or seed scripts at normal development/demo/production data.
See [backend setup](../backend/README.md) for environment details.
Check dependency audits for changed packages; investigate findings instead of
using blind force upgrades.

The GitHub workflow **EngiBridge checks** currently uses manual
`workflow_dispatch` to conserve minutes. It does not run on every push.
Where needed, explicitly run it for the intended branch and inspect results
before declaring full checks successful. Do not edit dispatch/CI policy
without agreement.

## Acceptance matrix

| Surface | What to check |
| --- | --- |
| Auth/profile | Valid/invalid login, verification and recovery, session expiration, denied access, edit/save, logout |
| Marketplace | Browse, filter, details, favorites, create/edit/remove listing, approve/reject, owner/seller/buyer order states; permissions and inventory invariants |
| Projects | Browse approved, owner drafts, individual/team invitations, edit/publish/moderate, resources, reactions/comments and empty/error states |
| Community/messages | Posts/replies, reactions, report/block, unread/realtime behavior across accounts and permission boundaries |
| Administration | USER denied, ADMIN/OWNER distinctions, invalid transitions, audit and ownership rules |
| UI | Real browser at desktop/tablet/narrow width (include 320/375 px where practical); light/dark; Arabic RTL and English; overflow, keyboard focus, accessible labels and duplicate actions |
| AI (once implemented) | Mock provider in automated tests; bounded input, structured output validation, authorization, unavailable/rate-limited/timeout response, grounded matches, incomplete BOMs, privacy and prompt-injection handling |

Use real backend + dedicated demo accounts for cross-role/live flows.
Do not use tests that pass only because missing functionality is hidden.

## Evidence and sign-off

Record branch/commit, command and actual outcome; if a suite was blocked,
include why. Maintain relevant tests for bugs fixed. Separate automated
checks from real-browser and integration verification. The 2026-12-30 UX
cleanup baseline (`fc85159`) had 278 Flutter tests pass and reported no Dart
analysis issues; that does not certify later code or production data.
