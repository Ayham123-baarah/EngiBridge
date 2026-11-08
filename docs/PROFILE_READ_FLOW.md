# Reading the signed-in profile (Flutter)

This branch does **not** change the database. The `public.profiles` table,
RLS policies and signup trigger were deployed earlier in migration
`20261108142429_marketplace_user_profiles.sql`.

## Data flow

1. Supabase Auth owns the current session and user ID.
2. `ProfileRepository.getCurrentProfile()` gets the signed-in user ID from
   `Supabase.instance.client.auth.currentUser`.
3. Flutter queries `public.profiles` for `id, display_name`, filtered by
   `id = currentUser.id`.
4. **RLS on PostgreSQL independently** restricts access to that same ID.
   The client filter alone is not a security measure.
5. `UserProfile.fromJson` validates the response fields.
6. `MainShell` displays the name in the desktop sidebar. A failed load
   shows an explicit unavailable state and retry control, without using Auth
   metadata as a second/possibly stale source of truth.

## Why a repository?

Keeping the Supabase query in `lib/services/profile_repository.dart`
makes the UI easier to maintain. It also makes it straightforward to reuse
profile reads in a future dedicated profile page or edit flow.

## How to test

Run these locally after switching to the PR branch:

```powershell
flutter pub get
flutter analyze
flutter test test/models/user_profile_test.dart
flutter run -d chrome
```

Sign in with each previously created account on a desktop-sized browser.
Check that its display name appears in the sidebar. Then verify navigation
and logout still function. Try the app in a narrow window to ensure mobile
navigation is unchanged.

A **separate future change** will implement updating `display_name` from
Flutter. Until then, the sidebar only reads it.

## Limits

- This change is not merged until local Flutter checks pass.
- No passwords/emails are queried from the profiles table.
- No profile data is written.
- No catalog, Storage, Supabase Auth configuration, or RLS change.
