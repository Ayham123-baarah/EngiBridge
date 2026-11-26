# Reading and editing the signed-in profile (Flutter)

## Data flow

1. NestJS issues a JWT after successful registration or login. Flutter manages the session through AuthSession.
2. AuthApi validates the stored token through GET /auth/me. The backend resolves the user and checks account status and token version against PostgreSQL.
3. ProfileRepository.getCurrentProfile() reads the authenticated session user and maps its ID and name to UserProfile.
4. ProfileRepository.updateDisplayName() normalizes the input and delegates to AuthSession.updateDisplayName(), which calls PATCH /auth/me.
5. The server derives the affected user from the authenticated JWT, not a client-supplied user ID.

The profile repository isolates UI code from session and API details. Do not query PostgreSQL directly from Flutter or expose password hashes.

## Validation

Start the NestJS API and Flutter as described in the [project README](../README.md). Sign in, verify the profile name, edit it, restart the app, and confirm it persists. Sign out and verify the old session is no longer accepted by the API. Test desktop and mobile-width navigation. Run flutter analyze and flutter test before merging.

Historical profile migrations remain available in Git history.
