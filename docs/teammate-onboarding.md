# EngiBridge teammate onboarding

Use the reviewed shared baseline after PR #20 is approved. Do not use a historical branch as a starting point. Until then, coordinate with the repository owner.

## First setup (Windows PowerShell)
1. Accept the private GitHub repository invitation using your own account. Install Git, Node.js 24, PostgreSQL 17 and Flutter 3.47.9 (as pinned in CI).
2. Clone the repository and check out the approved shared branch. Run `flutter doctor -v`.
3. Create your own local PostgreSQL role, development database (e.g. engibridge_dev), and a separate disposable database named engibridge_test_db. Use your own credentials; do not copy or upload another developer's .env, accounts or backups.
4. In backend, copy .env.example to .env, fill in the local database URL and shadow database URL, generate a random JWT secret using `node -e "console.log(require('node:crypto').randomBytes(32).toString('hex'))"` and keep the result local.
5. Follow backend/README.md: npm.cmd ci, Prisma migrate deploy and generate with --config ./prisma7.config.ts, npm.cmd test, npm.cmd run build, npm.cmd run start:dev.
6. For synthetic catalog data, preview `node scripts/seed-demo-catalog.mjs` then use --apply only on your own allowed empty database. Do not copy supplier media or real user data without permission.
7. From repository root run flutter pub get, flutter analyze, flutter test, then `flutter run -d chrome --web-port 8081 --dart-define=API_BASE_URL=http://localhost:3000`.
8. Android emulator uses API_BASE_URL=http://10.0.2.2:3000. Windows may require Developer Mode. If the project and Pub cache are on separate drives, use a session-local PUB_CACHE on the project drive; see the repository owner for the tested Kotlin workaround if needed. Android emulator stability is still being investigated.

## Workflow
- Create a separate feature branch from the approved baseline for each task. Use your own GitHub account and genuine commits.
- Open a pull request with a description, test results and screenshots where useful. Ask the other student to review. Do not merge if checks fail.
- Keep real credentials, database dumps, image backups and local .env files outside Git. Rotate any credential confirmed exposed historically; never paste its value into issues or logs.
- Keep an agreed weekly task list and supervisor meeting notes. Supervisor access should be arranged explicitly.
- Run E2E tests only against your disposable database, never the normal development database.
- Current baseline includes authentication, catalog, roles, and marketplace. Email verification, projects, chat, AI services and deployment remain work in progress. No production deployment or cloud deletion is implied.
