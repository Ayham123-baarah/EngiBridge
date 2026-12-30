# Initial interaction audit and cleanup

Reviewed the frontend navigation, shared cards and action callbacks for Home,
Marketplace (browse, details, seller editor, listings and orders), Hardware
Projects (browse, detail and owner workspace), public/private profiles,
Community, chat, notifications, authentication and administration. This is a
source-level interaction audit, not a redesign or a live production walkthrough.

## Changes

- **AI:** The tool screens are descriptive prototypes with no execution, so the
  default build no longer advertises them in the primary navigation, Home,
  banner carousel or sign-in background. Their code is preserved for the next
  development phase. Developers can opt in with
  `--dart-define=ENABLE_AI_TOOLS_PREVIEW=true`.
- **Marketplace:** Product cards now open full details directly, not an
  intermediate Quick view dialog. Seller links and favorites remain independent.
  Listing preview is accessible through its card/Details; the owner action menu
  is for editing, stock, sold and removal. Refresh is a single labelled icon.
  The listing form has one Add photos action rather than multiple empty slots
  with identical callbacks. The sales and orders views have no unrelated Sell
  button.
- **Projects:** A management-menu Preview remains for draft/rejected projects
  (whose card opens editing); on other projects, Details already previews the
  project. Empty embedded project searches do not show a useless clear button.
  Discussion has one retry after a failure.
- **Account:** The account drop-down has one My profile destination. The private
  overview no longer repeats the section menu or listings shortcut. Security
  and the global menu still offer sign-out. Portfolio statistics are
  informational; Projects and Listings tabs switch the content. WhatsApp only
  appears when the existing seller-contact endpoint reports a valid shared
  number, with explicit confirmation and a second check before leaving the app.
- **Community:** The comment count is informational and Comment controls the
  discussion. Profile Posts opens the full feed; a second View all posts
  button is unnecessary. The unused community projects callback was removed.
- **Notifications:** Read informational notifications with no navigation target
  no longer have a misleading chevron or tap handler; unread notifications
  remain actionable for marking as read.
- **Administration:** Action destinations already provided by metrics or the
  review queue were removed from dashboard quick actions. Add component remains
  directly available. Total orders replaces a duplicate pending-listings metric.
- Removed the unused legacy Add Project / Add Component placeholder pages and
  Quick view widget. Synchronized the dependency lock with the existing
  localization dependency.

## Deliberately retained

A button with a different result is not a duplicate: report/block, follow,
like/save, message versus WhatsApp, buy versus contact, approval/rejection,
archive versus sold, and project team management all stay. Global account
shortcuts and feature-specific tabs serve navigation from different contexts,
so their existing destinations stay available. No backend or database changes.

Before the next redesign, walkthrough with realistic demo data on desktop and
mobile, including regular user, seller and admin roles, to confirm these
decisions and surface any additional redundant or confusing interactions.
