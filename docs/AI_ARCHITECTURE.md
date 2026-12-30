# EngiBridge AI — implementation proposal (not yet implemented)

Status: 2026-12-30. The current frontend has four descriptive preview screens
under `lib/screens/`: `ai_project_advisor_screen.dart`,
`project_planner_screen.dart`, `compatibility_checker_screen.dart`,
`component_identifier_screen.dart`. Their directory/navigation is
`ai_tools_screen.dart`; `lib/config/feature_flags.dart` keeps AI previews
off unless explicitly enabled with `--dart-define=ENABLE_AI_TOOLS_PREVIEW=true`.
There is no AI backend in `AppModule` yet. No vendor, model, cost commitment,
API key or database migration has been chosen.

## Product goal and scope

- **Advisor:** guide a student from interests, skills, time, budget (NIS),
  team size and constraints to a small set of feasible engineering ideas.
- **Planner:** turn a selected or manually entered idea into milestones,
  quantities, component requirements and a transparent bill of materials (BOM).
  These are connected steps, not duplicate chatbots.
- **Compatibility (later):** rule-based comparison of known voltage, current,
  signal levels, protocols and other documented specs. Missing specs mean
  unknown, not compatible. AI explains results, not electrical certification.
- **Identifier (later):** identify user-supplied component images with
  uncertainty and possible alternatives, then retrieve genuine catalog matches.

## Proposed architecture

```text
Flutter AI form/results -> AI repository -> authenticated NestJS AI controller
                                               |
                                   validation / limits / auth
                                               |
                              Advisor / Planner orchestration
                                 |                         |
                    read-only domain queries        AI provider adapter
                     published projects,             bounded prompt and
                     approved listings/catalog       structured response
                                 |                         |
                                  -> validated result <----
                                               |
                                canonical IDs, NIS amounts,
                                match status and source labels
```

Initial file layout (proposal, adapt to current conventions):
`backend/src/ai/` (module, controller, service, DTOs, provider adapter, public
data retrieval/matching and tests), `lib/services/ai_repository.dart` and
typed AI response models; replace existing preview content incrementally.
Reuse `AuthSession` and NestJS guards. Do not expose a provider credential
or unrestricted prompt/data interface in Flutter.

## Phase AI-01: foundational service

- Agree provider/model and a capped demo budget; verify current official
  API documentation and privacy/data-retention terms at that time.
  Keep the application provider-specific implementation behind a narrow
  internal interface. Use a fake provider for automated tests only.
- Validate structured request/response contracts and explicit language.
  Limit input length, response size, concurrency, per-user rate/usage,
  provider timeouts and retry attempts. Avoid duplicate submissions.
- Server config uses environment variables with safe examples, no actual
  credentials in Git. If provider not configured, return an explicit
  unavailable state; never present a canned response as real AI.
- Log minimal operational metadata (duration, errors, usage where available),
  not secrets or full prompts/student data. Use explicit consent before
  transmitting optional photos or personal profile fields.
- Enable only tools verified working; keep unfinished tools hidden or
  clearly disabled in development builds. An interface is complete only
  when it has real behavior and tests.

## Phase AI-02: Advisor

Proposed endpoint `POST /ai/advisor`: validated interests, skill/major,
timeframe, optional budget/team context and language. Fetch a bounded set of
public approved projects through existing visibility logic. Ask for a small
structured list of ideas with title, rationale, difficulty, prerequisites,
estimated effort, risks and required component types. Attach related projects
only after the server verifies canonical IDs. Results are suggestions,
not claims of originality, guaranteed completion or availability.

Acceptance: useful Arabic/English results for representative student inputs;
no inaccessible project references; handles no matches, invalid input,
provider failure and retry; selecting one idea can carry it into Planner.

## Phase AI-03: Planner and data grounding

Proposed endpoint `POST /ai/planner`: idea and constraints; return milestones,
tasks, component types and quantities. Match required parts to actual
`CatalogComponent` and visible `MarketplaceListing` records using real
search/taxonomy/specs. Start with bounded deterministic retrieval and improve
ranking using evaluation; vector search is not a prerequisite.

- Match by canonical database IDs; display the actual product name, current
  listed price, quantity, condition and destination where known/applicable.
  Never infer stock for an external catalog supplier.
- Distinguish exact/possible/no match; let the student confirm substitutions.
- Recalculate BOM subtotal server-side from priceNis and quantities, not
  from model arithmetic. Explicitly exclude unavailable or unknown-priced
  components; label estimates and partial totals. Availability/price can change.
- Use verified data and existing navigation to view product/project details.
  Do not automatically create orders, publish projects, contact sellers or
  mutate any user record. Any draft creation should be an explicit later
  action through existing APIs and permissions.

## Trust and evaluation

Treat model output, user inputs, listing text, project descriptions and image
metadata as untrusted. Do not turn retrieved text into instructions; strictly
validate allowed schema, lengths, IDs and links. Retrieve only what the
caller is allowed to see; do not send private messages, unpublished
projects, auth tokens, contact details or unnecessary identifiers.

Create repeatable evaluation fixtures covering bilingual ideas, realistic
budgets, ambiguous component names, missing data, fabricated references,
malicious instructions in retrieved text and provider outages. Measure
usefulness, grounded-reference validity, completeness, response latency
and cost; reject invalid data rather than rendering it blindly.
Use the [test plan](TESTING.md) and document only observed results.
