# EngiBridge — development roadmap

Updated 2026-12-30. Priority proposal based on current source and the project
owner's direction. A feature listed as implemented still needs its acceptance
checks; completion of implementation is not evidence of live readiness.

## Baseline

- [x] Application foundation: Flutter + NestJS + Prisma/PostgreSQL.
- [x] Auth/profile, catalog, listings/order flows, projects, community,
  messages/notifications and administration have implementation.
- [x] First UX cleanup: hide nonfunctional AI previews, remove redundant
  controls and legacy placeholder pages ([details](ux-cleanup.md)).
- [x] The cleanup baseline passed 278 Flutter tests and Dart analysis locally.
- [x] Repository development foundation: reusable development instructions,
  architecture, testing, decision log and AI proposal.
- [ ] Complete live desktop/mobile walkthrough with realistic demo data; do
  not infer deployment readiness from local widget tests.

## Next milestones

| ID | Priority | Outcome | Acceptance criteria |
| --- | --- | --- | --- |
| AI-01 | Now | Foundation for a provider-backed AI module | Provider/config choice documented; auth, input limits, budget protection, disabled and error behavior; mocked backend tests |
| AI-02 | Next | Project Advisor | User requirements generate useful, structured ideas; real approved related projects where available, no invented links; English/Arabic; loading/retry and provider failure tests |
| AI-03 | Next | Project Planner | Existing or custom idea produces steps and BOM; actual catalog/listing matches and price subtotals from application data, labeled unknowns; no automatic purchase or publication |
| UX-02 | Parallel quality work | Live UX polish | Desktop and narrow layout walkthrough, English/Arabic, light/dark, no dead or duplicate actions, complete regular user/seller/admin path |
| AI-04 | Later | Compatibility Checker | Deterministic rule checks for known specs; missing/uncertain specs identified, no blanket safety guarantee |
| AI-05 | Later | Component Identifier | User-supplied image, uncertainty and alternatives, verified catalog matches; input type/size and privacy checks |
| QA-01 | Before demo | Integrated regression and release readiness | Frontend/backend checks, role boundaries, recovery paths, asset backup and clean demo setup |
| DEMO-01 | Before defense | Graduation demonstration and documentation | Repeatable demo scenarios, architecture and contribution explanation, evidence of test results and honest limitations |

## Delivery discipline

Keep each milestone as a small issue or branch with a measurable outcome.
Use the [AI proposal](AI_ARCHITECTURE.md) for AI sequencing and
[testing guide](TESTING.md) for quality gates. Update this roadmap as changes
land; record a commit or test evidence rather than marking tasks done from an
intention. Defer unrelated redesigns unless explicitly prioritized.
