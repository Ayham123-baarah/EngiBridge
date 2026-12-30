# EngiBridge design system

## Current development standard (2026-12-30)

Use `lib/design_system/design_tokens.dart`, `engi_theme.dart` and existing
shared widgets as the current source of truth. The historical phases below
record earlier UI decisions; not every old feature/status description is
still current. See [project overview](PROJECT_OVERVIEW.md) and [UX cleanup](ux-cleanup.md).

- Preserve centralized theme, shared spacing/radius/layout tokens, existing
  page scroll and navigation patterns; do not introduce one-off brand colors.
- Support Arabic RTL, English, light/dark and narrow/desktop widths using
  existing localization and theme-aware roles. Bundled fonts are Lora
  (EngiSerif), Manrope and IBM Plex Sans Arabic; use the existing font/theme conventions.
- Give each action an understandable, distinct result; omit decorative
  numbering, filler copy and redundant or inactive controls. Hide unfinished
  AI previews in normal builds. Retain meaningful loading/empty/error states.
- Verify actual UI in browser, including long translated text and keyboard
  interaction. Do not conflate widget tests with a live visual walkthrough.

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
- Light mode is the default for the current visual review. Dark theme remains defined; existing navigation and account logic are preserved.
- Preserve the historical `navy` alias until all existing consumers are reviewed.

## Brand mark
- Approved bridge line mark and EngiBridge wordmark for desktop navigation and authentication.
- Compact bridge with EB monogram for mobile navigation. Flutter draws the bridge directly; no new assets or dependencies.
- Prefer a classic serif wordmark and readable sans-serif body; actual font fallback depends on platform until a licensed bundled typeface is selected.

## Desktop navigation
- Compact 220 logical pixel sidebar, without the workspace label.
- Home, Marketplace, Projects, AI Tools in that order; existing page IDs are unchanged.
- Administration remains restricted to ADMIN/OWNER. Profile editing, password changes, retry and sign out remain available in the account popup.
- Subtle bridge illustration above the account section; omitted at short heights.

## Header and hero
- Desktop header searches actual marketplace data through the existing catalog filter and shows the signed-in user's real name.
- The wide hero uses a two-column layout; at narrow widths it stacks vertically.
- Lora (OFL 1.1) is the selected serif direction; the local asset setup must be completed before the font is available on all platforms.

## Follow-up
Home uses the approved palette and shows up to three real catalog records ordered by createdAt, with a refresh control. No sample listings or projects are invented. Home product cards reserve two title lines for consistent image alignment and use a larger, uncropped image area. The Latest project section currently shows an honest unavailable state and links to the existing Projects page; connect it to the newest published project when the project module is implemented. The existing catalog card layout is more compact. Authentication header is simplified. The Home hero has a wide workbench illustration slot, with a real catalog image fallback until the local brand asset is added. The illustration is AI-generated, decorative, and not a catalog product photograph. Authentication, Marketplace, Projects, AI Tools and administration
layouts will be reviewed individually. Do not present unfinished features as
implemented. The approved mockup is visual inspiration, not a functional spec.

## Review before merge
Run flutter pub get, flutter analyze and flutter test. Open the application
with the existing NestJS backend. Inspect login, navigation, catalog and account
controls on desktop and mobile widths in light and dark appearances.
No database, backend, authentication or dependency changes in this phase.

## Home AI tools
The Home AI panel uses a brown introduction with a line-drawn processor and a cream list of four tools. It stacks vertically on narrow screens and explicitly labels the tools under development. Each row opens its corresponding existing preview screen; no AI backend functionality is added by this design change.

## Mobile Home refinement
Home uses horizontal product rows below 600 logical pixels of content width. Mobile Home has a search field connected to the existing marketplace search; account actions are grouped in a popup and administration remains role-gated. Desktop layout is unchanged.

## Marketplace redesign
The marketplace owns its single search field; the shell desktop search remains on other pages and routes here. Categories and student listings combine with search, sorting uses actual creation dates and numeric prices (unknown values last). The public approved listing API exposes createdAt only, with no schema migration. The existing submission and moderation flow is retained. Product photography for student listings and contact remain unimplemented. The listing form and details use the shared theme.

Marketplace visual revision: one global navigation rail only. Browsing controls use a horizontal source selector and real category/subcategory dropdowns; the catalog spans the available content width. Marketplace-only ivory product surfaces and mobile horizontal cards preserve the approved Home layout.

## Modern marketplace storefront
The approved modern concept is implemented as an overview and a separate full catalog view. It uses actual category thumbnails, featured/newest products and supplier counts. The existing workbench asset is reused initially. No shipping, rating, inventory, cart or verified-supplier claims are fabricated. Home and the database are unchanged.

Marketplace overview refinement: the decorative hero was removed at the user's request. Category browsing starts immediately below the search and listing actions. The Home hero asset remains in use on Home.

Marketplace refinement: compact title and real profile greeting, larger category photos (six per wide row), aligned cream product cards with full-width Details actions, and clickable supplier tiles. The banner remains removed, and no catalog records or supplier data are deleted. The Home product card layout is unchanged.

Marketplace compact pass: shorter category tiles with a consistent white image well, warm ivory surfaces, a single wide-screen product heading/filter row, and aligned price/Details footers. Narrow screens stack the controls. The greeting is right-aligned and uses the first name. No taxonomy or database changes.

Marketplace alternative layout: categories form a single warm panel without separate outer cards; desktop/tablet previews use vertically composed product cards, while narrow screens retain horizontal rows. Supplier tiles fill the available row based on actual supplier count. No banner, mock data or Home changes.

## Product details
The product detail view uses the existing brand palette with a dedicated photo panel, price and seller summary, and a separate description. The layout stacks on narrow screens. Supplier URLs must be valid HTTPS links with a host and no embedded credentials; student listings show their actual condition and quantity. Missing photos, descriptions and contact functionality are stated explicitly. No new backend fields or purchase functionality are introduced.

Product detail refinement: equal-height desktop photo and summary panels, compact supplier action and up to three related catalog components. Suggestions prioritize the same subcategory and then newest items in the same category, excluding the open item and uncategorized student listings. Selecting a related card opens its details in place with a fresh scroll position. Empty suggestions are omitted.

## Seller screens
The sell action opens a dedicated responsive form directly rather than a modal over the listings page. A live preview reflects the current form fields; the same API validation and admin review workflow are preserved. My listings displays actual review status, counts and rejection feedback, with status filtering. No photo upload, direct contact, or edit/delete capability is implied or introduced.
