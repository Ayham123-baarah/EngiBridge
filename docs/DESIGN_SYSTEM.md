# EngiBridge Design System — Foundation (proposal)

This is a first-pass reusable visual foundation, **not** the final approved
brand or page layout. Work continues feature-by-feature after owner review.

## Visual direction
- Contemporary engineering/SaaS interface
- Primary: deep accessible blue `#2457E6`
- Secondary accent: teal `#16B5A8`
- Light canvas: `#F6F8FC`; clear cards, calm borders
- Dark-mode palette using system brightness
- Compact but generous spacing; clean Material 3 structure

## Reusable values
- `lib/design_system/design_tokens.dart`: colors, `4/8/16/24/32/48` spacing,
  corner radii, desktop breakpoint
- `lib/design_system/engi_theme.dart`: global Material 3 themes for light/dark;
  consistent inputs, buttons, app bars, cards, snack bars
- `lib/design_system/widgets/engi_auth_header.dart`: branded auth intro that
  contains **no** authentication logic

## First preview
The original design pass introduced the branded header and spacing primitives without changing authentication logic. The current application uses NestJS authentication; see [the integration guide](nest-auth-integration.md).

Other screens inherit the shared app theme. Their **layouts are still prototypes**.

## Validation checklist (required before merge)
1. `flutter pub get`
2. `flutter analyze`
3. `flutter run -d chrome`
4. Check Sign In and Create Account on both phone-width and desktop-width Chrome.
5. Check the existing Components catalog, navigation, and logout.
6. Check light and dark system appearance.
7. Confirm catalog photos and text remain readable; report any overflow.

## Follow-up design work
- Agree on logo/brand direction and typeface *without introducing unlicensed assets*.
- Build common page shell/navigation (sidebar desktop / bottom navigation mobile).
- Build reusable catalog cards, filter controls, states (loading/empty/error).
- Continue refining Marketplace, followed by Projects and AI Tools.
- Add widget tests and screenshot comparisons as part of future changes.

## Engineering constraints
- Keep design-only changes independent of database and authentication changes.
- Keep business logic separate from presentation components.
- This branch must not be merged without a local Flutter run and review.
