# EngiBridge AI architecture and verification

The Project Advisor connects the bilingual Flutter form to the authenticated
NestJS endpoint and read-only PostgreSQL retrieval. The existing AI Tools
preview flag controls navigation. Planner, compatibility and identification
are still previews. The server keeps AI disabled by default.

## Running and verifying the Advisor

Use an existing development database, a verified test account, and a valid
local backend configuration. Keep the Gemini key exclusively in the server
environment. With dependencies already installed, run the offline checks from
the repository root. These use mock providers, Prisma fixtures and mock HTTP.

```powershell
Set-Location backend
npm.cmd test -- src/ai --pool=threads --maxWorkers=1
npm.cmd test -- --pool=threads --maxWorkers=1
npm.cmd run lint
npm.cmd run build
Set-Location ..
flutter test --no-pub --concurrency=3
flutter analyze --no-pub
flutter build web --no-pub --dart-define=ENABLE_AI_TOOLS_PREVIEW=true
```

For an authorized live check only, use a new PowerShell session for the backend.
These overrides last for that process and its children. Close the shell after
testing. No migration or seed command is required.

```powershell
Set-Location backend
$env:AI_ENABLED = 'true'
$env:AI_MODEL = 'gemini-helium'
$env:GEMINI_THINKING_LEVEL = 'LOW'
$env:AI_MAX_OUTPUT_TOKENS = '4096'
$env:AI_TIMEOUT_MS = '120000'
npm.cmd run start:dev
```

In a separate terminal at the repository root, run the web client.

```powershell
flutter run -d chrome --no-pub --dart-define=ENABLE_AI_TOOLS_PREVIEW=true --dart-define=API_BASE_URL=http://localhost:3000
```

Sign in, open **AI Tools → AI Project Advisor**, and enter synthetic preferences.
Each submission can consume one real generation. Use the example below, or
try **هندسة الحاسوب** and **المياه، حساسات** with the Arabic answer language.
Check three distinct ideas, duration, language, and whether any reference opens
the correct public record. Return via AI Tools to revisit the results. Editing
preferences preserves inputs and never submits automatically. Switch the app
locale to check RTL labels separately from the answer language.

The client allows 135 seconds for the Advisor HTTP response and keeps the
ordinary 15-second request setting. This gives the 120-second provider budget
room for retrieval, verification and transport. A slow database or lower
proxy timeout can still interrupt the request. Neither client nor provider
automatically retries. Ensure a deployment proxy allows the same interval.

## Grounding and trust boundaries

1. The existing JWT guard supplies the verified account. The DTO rejects extra
   keys, including user IDs and prompt options. AI configuration and quota
   checks precede retrieval. Attempts, even failed searches, consume a local
   quota slot. Limits reset on restart and are separate per server process.
2. Read interests, skills, then major. Normalize NFKC, lowercase, remove common
   Arabic marks, normalize alef and final ya variants and strip common definite
   articles. Ignore generic terms and keep up to eight distinct concepts of
   2–32 characters. A small bilingual vocabulary maps terms such as حساسات and
   sensor to one concept with up to six aliases.
3. In parallel, query up to 24 records per table ordered by ID. Search names,
   categories, descriptions and processor using case-insensitive substring
   filters, and specifications or technologies by exact array membership with
   common case variants. Catalog data is public. Projects must be approved,
   published and unarchived. Listings must be approved, available and have a
   positive quantity. Owners and sellers must be active and email-verified.
   These predicates are shared with public browsing.
4. Score each distinct concept once at its strongest whole-token match.
   Sum **8 for name, 5 for technical fields, 3 for category, 1 for description,
   0 for no match**. Technical scoring considers the first 12 values of up to
   100 characters, category text up to 200, description up to 600. Drop zero
   scores. Sort descending by score, then ascending by kind and ID. Deduplicate
   by kind and ID. Assign request-local P, C or M aliases, skipping entries
   that would exceed 12 records or 3,000 UTF-16 units of serialized context.
5. Gemini receives the server instructions, validated student fields (including
   optional free text), and an array of alias, kind, screened name, optional
   category and matching concept labels. The native schema limits three ideas,
   each with up to three aliases from the current selection. With no context,
   the original schema omits citations. No database IDs, descriptions, raw
   technical arrays, contact fields, stock, prices, account identity or session
   tokens are added to the prompt. Free text is untrusted. Avoid entering
   personal information. Label screening rejects detectable contacts, links
   and instruction patterns and bounds names to 120 characters.
6. Validate generated JSON independently. Malformed aliases fail validation.
   Deduplicate valid aliases, ignore unissued ones and query only mapped IDs.
   Reapply visibility and name checks after generation. Drop renamed, deleted
   or inaccessible records. Only backend reads supply IDs, names, two-decimal
   NIS strings and listing quantities. Catalog prices can be null. Catalog
   presence does not establish supplier inventory. Retrieval or verification
   errors return HTTP 503 with `AI_RETRIEVAL_UNAVAILABLE`.
7. `VERIFIED_REFERENCES` means at least one idea has a rechecked reference.
   `CONTEXT_ONLY` means there was context but no verified citations survived.
   `NO_MATCHES` means no context was sent. Only the first sets `grounded`
   to true. Each idea lists its own references. Verification establishes record
   identity and visibility at check time. Relevance, engineering feasibility,
   affordability and future availability remain uncertain.

### Deterministic comparison

The paired test in [advisor.spec.ts](../backend/src/ai/advisor.spec.ts) holds
student preferences and the three generated ideas constant. Its baseline has
no references. With a catalog match, the first idea gains one real fixture ID,
the invented C2 is omitted and the zero price stays distinct from unknown.
These examples are synthetic test data. They measure contract behavior only.

```json
{"major":"Computer Engineering","interests":["Water conservation","Sensors"],"experienceLevel":"BEGINNER","skills":["Python"],"budgetNis":150,"durationWeeks":6,"teamSize":2,"constraints":"Use a small lab bench.","language":"en"}
```

Grounded fixture response

```json
{
  "language":"en","grounded":true,"groundingStatus":"VERIFIED_REFERENCES",
  "ideas":[
    {"title":"Leak alarm","summary":"Detect water under a pipe.","fit":"Two students can split sensing and alarm logic.","difficulty":"BEGINNER","requiredSkills":["Digital inputs"],"estimatedWeeks":3,"componentTypes":["Water sensor","Buzzer"],"challenges":["Sensor placement"],"risks":["False alarms"],"sources":[{"kind":"CATALOG","id":"part-21","name":"Water sensor","priceNis":"0.00"}]},
    {"title":"Irrigation simulator","summary":"Compare watering schedules in a simulation.","fit":"Uses Python without buying hardware.","difficulty":"BEGINNER","requiredSkills":["Python"],"estimatedWeeks":4,"componentTypes":[],"challenges":["Modeling evaporation"],"risks":["Unrealistic assumptions"],"sources":[]},
    {"title":"Tank gauge","summary":"Estimate remaining water from tank depth.","fit":"A small container fits the lab bench.","difficulty":"INTERMEDIATE","requiredSkills":["Calibration"],"estimatedWeeks":5,"componentTypes":["Distance sensor"],"challenges":["Filtering noise"],"risks":["Reflections"],"sources":[]}
  ]
}
```

The matching ungrounded response uses the same three idea objects. This
executable example shows the complete difference without repeating the text.

```ts
const ungrounded = {
  language: 'en',
  grounded: false,
  groundingStatus: 'NO_MATCHES',
  ideas: groundedFixture.ideas.map(idea => ({ ...idea, sources: [] })),
}
```

[Retrieval fixtures](../backend/src/ai/advisor-retrieval.service.spec.ts) check
English and Arabic ranking, visibility changes and attacks in stored content.
[Flutter tests](../test/advisor_test.dart) exercise authenticated mock HTTP,
the two deadlines, RTL input, rendering and errors. No live RAG quality,
latency or cost measurements have been collected. The bounded ID-first sample
can miss stronger matches. Common terms can still cause database scans. Prisma
reads selected scalar values before the scoring cutoffs. Exact array matching
and the limited vocabulary can miss spelling variants and phrases. Screening
cannot detect every malicious or identifying phrase.

## Historical AI-02A development checkpoint before retrieval

`POST /ai/advisor` requires a verified, active account. The JWT guard supplies
the account ID for rate limiting. The endpoint accepts student preferences
in the [request DTO](../backend/src/ai/dto/advisor-request.dto.ts). It rejects
client-supplied identity, prompts, schemas and generation settings.

Each accepted generation makes one provider call with no automatic retry.
The Advisor supplies a [JSON schema](../backend/src/ai/advisor-schema.ts)
and independently validates the response. Success returns the requested
language, `grounded: false` and exactly three ideas. Each idea has 0–6 generic
component types and 1–3 entries each for skills, challenges and risks.
That version did not retrieve project, catalog or marketplace records.
Text screening and script checks cannot establish accuracy, affordability
or fluency. Durations are estimates.

AI is disabled by default. The server defaults to a 45-second provider
timeout, 1,024 output tokens and no explicit thinking level. See
[`.env.example`](../backend/.env.example) for configuration and process-local
quotas, which reset on restart. Invalid configuration leaves AI unavailable.

### Verification with the native schema

The backend suite passed 441 tests, including 178 AI tests. Automated tests
use fake providers or mocked HTTP. Live checks used the real endpoint and
JWT guard with isolated credentials, a mocked account lookup and synthetic
student preferences. Only the test processes enabled `gemini-helium` with
`LOW` thinking, 4,096 output tokens and a 120-second timeout.

| Request | Gemini / Advisor HTTP | Endpoint latency | Observed result |
|---|---|---:|---|
| English | 200 / 200 | 63.260 s | Three validated ideas, five component types each, no database matches. 936 input and 771 output tokens. |
| Arabic, first attempt | 503 / 503 | 6.885 s | Provider unavailable. |
| Arabic, separate checkpoint attempt | 503 / 503 | 6.379 s | Provider unavailable. No generated answer or usage reported. |

**Live Arabic verification remains pending.** Arabic fixtures pass, but neither
live call returned content to evaluate. The successful English request exceeded
the default timeout. A prior 1,024-token run without an explicit thinking level
ended with `MAX_TOKENS` and no answer. These observations do not establish
production latency or reliability under the defaults.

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

## Advisor architecture and future Planner extension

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

The Flutter form and result cards use `lib/services/advisor_repository.dart`,
`lib/models/advisor_result.dart` and the existing `AuthSession`. NestJS owns
provider configuration, prompt construction and validation in `backend/src/ai/`.

## AI-01 foundation and deployment guidance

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

## Remaining Advisor verification

Verify both languages through Flutter against an authorized development
database and provider. Evaluate usefulness with human reviewers before making
claims about recommendation quality.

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
