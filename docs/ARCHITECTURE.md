# EngiBridge — architecture and navigation map

Current source baseline: integration commit `fc85159`, 2026-12-30.
Use this map to locate implementation; inspect the relevant source for exact
contracts rather than copying historical snippets.

## Stack and request flow

Flutter 3.47.9 / Dart 3.13.7, NestJS 12 (TypeScript ESM, Node.js 24),
Prisma 7 and PostgreSQL 17. The Flutter client calls the API through HTTP;
messaging also has a WebSocket realtime path. PostgreSQL contains the
application records; some images/files are stored separately by the backend.
Supabase is retired from the active app. Local setup is in
[README](../README.md) and [backend README](../backend/README.md).

```text
Flutter screens / shared widgets / localized theme
        |
repositories & AuthSession  ---- messaging realtime service
        |                                  |
        +------ HTTP / JWT ---------------+
                        |
NestJS controllers -> validation / guards -> domain services
                        |
                   PrismaService
                        |
                 PostgreSQL + backend-managed media
```

## Flutter source map

| Location | Responsibility |
| --- | --- |
| `lib/main.dart` | App initialization, preferences/theme, auth and verification gates |
| `lib/main_shell.dart` | Workspace navigation, feature panels, search and state refresh wiring |
| `lib/screens/` | Feature screens, editor/detail flows and interactions |
| `lib/models/` | Domain models and typed data contracts |
| `lib/services/auth_session.dart` | Session restoration, authenticated API requests and session lifecycle |
| `lib/services/` | Feature data access, realtime, favorites, preferences and refresh helpers |
| `lib/design_system/` and `lib/widgets/` | Theme, tokens, reusable layout and reusable feature widgets |
| `lib/l10n/engi_localization.dart` | Existing English/Arabic localized UI strings |
| `lib/config/feature_flags.dart` | Compile-time AI preview flag; default off |
| `test/` | Unit and widget tests |

Use the existing navigation and service seams; do not introduce an unrelated
state-management framework simply for one feature.

## NestJS source map

`backend/src/app.module.ts` registers the active modules. Current route
families (verify decorators for individual endpoints):

| Domain | Module directory | Route families |
| --- | --- | --- |
| Auth & identity | `auth/`, `users/` | `/auth`, `/profiles`, `/users` |
| Catalog | `catalog/` | `/catalog`, `/media` |
| Marketplace & favorites | `marketplace/` | `/marketplace`, `/marketplace/orders`, `/favorites` |
| Projects | `projects/` | `/projects`, `/administration/projects` |
| Community & activity | `community/` | `/community`, `/notifications` |
| Messaging | `messaging/` | `/messaging/conversations` plus realtime |
| Administration | `admin/` | `/administration` |
| Storage and infrastructure | `prisma/`, `mail/` | Shared services, not a separate frontend |

There is no implemented AI backend module at this baseline.
Follow [backend guidelines](../backend/AGENTS.md) and existing DTO/service
patterns. Protected endpoints must validate server-side authentication and
authorization, including account status and email verification where required.

## Database and data boundaries

`backend/prisma/schema.prisma` and `backend/prisma/migrations/` are the sources
of truth. Important model groups:

- Identity: `User`, `ProfilePhoto`, `AuthVerification`, role/account enums.
- Catalog: `CatalogCategory`, `CatalogSubcategory`, `CatalogComponent`.
- Marketplace: `MarketplaceListing`, `MarketplaceOrder`, catalog/listing
  favorites, status and availability enums.
- Projects: `Project`, `ProjectCategory`, `ProjectMember`, `ProjectMedia`,
  `ProjectResource`, `ProjectComponent`, reactions and comments.
- Social: community posts/comments/reactions, follows, blocks, reports,
  attachments, conversations/messages and chat reports.
- Administration/activity: `AdminAuditEvent`, `PlatformNotification`,
  `ActivityReceipt`.

Only the appropriate public/approved data may be shown to other users. Reuse
existing approved visibility queries rather than independently constructing
unfiltered views. Prices are stored in fields such as `priceNis`; missing
values are unknown, not zero. Use database transactions for multi-record
updates requiring consistency. Do not use live user data for tests.

The AI extension should follow the existing module and repository boundaries
([proposal](AI_ARCHITECTURE.md)), with no direct model access to PostgreSQL
or privileged mutations.
