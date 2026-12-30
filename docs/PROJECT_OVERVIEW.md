# EngiBridge — project overview

Status baseline: 2026-12-30, based on integration commit
`fc85159e4ec63daa58193ad8d1bd101b6bf472a0` on
`feature/engineering-projects`. This describes code present, not a guarantee
of production readiness or deployed behavior.

## Purpose

EngiBridge connects engineering students and other engineering users so they
can discover and trade components, showcase engineering projects, collaborate,
and eventually obtain AI-assisted project guidance. It is a Computer
Engineering graduation project at An-Najah National University. The current
product scope is not restricted to a single university; admission and identity
rules must be confirmed from the current authentication implementation.

## Product areas

| Area | Current implementation | Next verification |
| --- | --- | --- |
| Authentication & identity | NestJS JWT, signup/login, email verification, password recovery, account/profile preferences | End-to-end email delivery and session lifecycle on demo environment |
| Home | Real catalog/listing discovery, approved projects, entry points | Responsive visual review |
| Marketplace | Catalog, student listings, moderation, favorites, seller profile/photos, orders and availability | Full buyer/seller workflow, moderation, order edge cases |
| Engineering Projects | Create/edit, project types, team invitations, photos/resources/components, moderation, save/reactions/discussion | Individual/group publication and approval walkthrough |
| Community | Posts, comments/replies, reactions, follows, reports/blocks, attachments and activity | RTL, moderation, refresh and permission review |
| Messaging & activity | Conversations, WebSocket realtime service, notifications | Multi-account realtime and read/unread flows |
| Administration | USER/ADMIN/OWNER access separation, catalog/user/listing/project/order management and audit events | Actual role/permission and audit trail walkthrough |
| AI Tools | Four descriptive preview screens only; hidden by default | Implement Advisor and Planner first |

The marketplace is not an online payment or shipping service. The existing
order flow and external supplier links are distinct from a payment gateway;
do not claim payment handling, stock guarantees for external suppliers, or
shipping unless supported by the code and verified.

## User-facing quality goals

- Each user can discover relevant real data, perform actions with a clear
  outcome, and recover from errors without losing unnecessary work.
- Features are usable in Arabic (RTL) and English, light and dark themes,
  desktop browser and supported narrow/mobile layouts.
- Regular users can never bypass moderation, edit another user's data,
  or access privileged operations through a hidden/handcrafted request.
- A polished graduation demonstration proves the complete story with actual
  results, not simulated buttons or invented records.

See [architecture](ARCHITECTURE.md), [roadmap](ROADMAP.md),
[testing](TESTING.md) and [AI plan](AI_ARCHITECTURE.md).
