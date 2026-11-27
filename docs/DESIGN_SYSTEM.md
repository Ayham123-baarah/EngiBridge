# EngiBridge design system

## Approved visual direction (November 27, 2026)

Student-selected warm cream `#EBDAB5`, dark brown `#5A2414`, turquoise
`#26A8A1`. Use the 60/30/10 rule as a visual guideline, not an exact area
calculation. Supporting cream surfaces, darker teal text, and dark foreground
on turquoise keep small text readable. No new fonts or external image assets
are introduced in this phase.

## Phase 1: shared foundation
- Central tokens, Material 3 light and dark themes.
- Smaller corner radii, flat cards and consistent fields.
- Brown desktop sidebar and mobile navigation, turquoise selected states.
- Keep system light/dark preference and the existing navigation and account logic.
- Preserve the historical `navy` alias until all existing consumers are reviewed.

## Follow-up
The Home screen still contains hard-coded styling and will be redesigned
separately. Authentication, Marketplace, Projects, AI Tools and administration
layouts will be reviewed individually. Do not present unfinished features as
implemented. The approved mockup is visual inspiration, not a functional spec.

## Review before merge
Run flutter pub get, flutter analyze and flutter test. Open the application
with the existing NestJS backend. Inspect login, navigation, catalog and account
controls on desktop and mobile widths in light and dark appearances.
No database, backend, authentication or dependency changes in this phase.
