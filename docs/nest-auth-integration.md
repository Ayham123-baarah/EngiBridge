# NestJS Login / Signup integration

The Flutter authentication gate and profile now use **NestJS/PostgreSQL**, not
Supabase Auth. The backend owns passwords, roles, and the JWT signing key.

## Local development (Windows)

1. Keep PostgreSQL running and start the backend from `backend/`:
   ```powershell
   npm.cmd run start:dev
   ```
2. Open a second terminal at the project root:
   ```powershell
   flutter pub get
   flutter run -d chrome --web-port 8080 --dart-define=API_BASE_URL=http://localhost:3000
   ```

Use the same `--web-port` on subsequent runs to preserve the browser origin\nand its secure session storage. The browser and the NestJS API should both run on the same computer.
For an Android emulator use `http://10.0.2.2:3000` instead of localhost.
For a physical phone configure a reachable API URL and HTTPS for production.

## API contract

- `POST /auth/register` accepts `{name,email,password}`, creates a USER account.
- `POST /auth/login` accepts `{email,password}`, returns `accessToken` and `user`.
- `GET /auth/me` requires `Authorization: Bearer <JWT>`, returns the safe current user.
- `PATCH /auth/me` requires JWT and `{name}`; updates only the logged-in user's name.

JWTs expire after one hour. Flutter persists only the token using
`flutter_secure_storage`, validates the token against `GET /auth/me` at
startup, and clears it on logout or when restoration fails.

## Local test checklist

1. Register a new account and verify immediate login.
2. Sign out, sign in with that account again.
3. Try a wrong password (should reject).
4. Try registering an existing email (should show conflict).
5. Restart Flutter; session should restore only with a valid token.
6. Edit the profile name and restart; it should persist.
7. Sign out; reopening the app must show the login screen.

Run `flutter analyze`, `flutter test`, `npm.cmd run build` and
`npm.cmd test` before merging. Flutter/Node tests need to run in the
project environment; connector changes alone do not prove builds pass.

## Migration note

Legacy projects, Marketplace, and administration were previously backed by
Supabase tables and RLS tied to Supabase user IDs. **Do not mix a NestJS
session with a persisted Supabase identity.** Those sections are temporarily
shown as migration placeholders until they have equivalent NestJS APIs.
The home dashboard and AI Tools navigation remain accessible.

This integration does **not** yet implement email verification, password
reset email delivery, third-party login or refresh tokens. These require
additional backend endpoints and, for email features, a mail provider.
