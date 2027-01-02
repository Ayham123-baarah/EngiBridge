# EngiBridge AI architecture and verification

The Advisor suggests three ideas. The Planner turns one idea or a student's
own brief into a schedule and component estimate. Both use authenticated NestJS
endpoints and read-only PostgreSQL queries. The existing AI Tools preview flag
controls navigation. Compatibility and identification remain unfinished.
Server AI stays disabled by default.

## Running and verifying the Advisor and Planner

Use an existing development database, a verified test account, and a valid
local backend configuration. Keep the Gemini key exclusively in the server
environment. With dependencies already installed, run the offline checks from
the repository root. These use mock providers, Prisma fixtures and mock HTTP.

```powershell
Set-Location backend
# In a fresh test shell, skip dotenv and generate an ephemeral test signing value.
$env:DOTENV_CONFIG_PATH = '__offline_no_env__'
$env:JWT_SECRET = [guid]::NewGuid().ToString('N') + [guid]::NewGuid().ToString('N')
npm.cmd test -- src/ai --pool=threads --maxWorkers=1
npm.cmd test -- --pool=threads --maxWorkers=1
npm.cmd run lint
npm.cmd run build
Set-Location ..
flutter test --no-pub test/advisor_test.dart test/planner_test.dart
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

Both AI routes use 135-second client timeouts for sending and reading.
Ordinary requests retain their 15-second setting. This gives the 120-second provider budget
room for retrieval, verification and transport. A slow database or lower
proxy timeout can still interrupt the request. Neither client nor provider
automatically retries. Ensure a deployment proxy allows the same interval.

## Advisor grounding and shared retrieval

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

## Shared architecture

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

Flutter uses the Advisor and Planner repositories, typed result models
and the existing `AuthSession`. NestJS owns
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

## Project Planner

### Request and response flow

1. Open **AI Tools → Project Planner** or select **Plan this project** on
   any Advisor result. [The shared form](../lib/screens/ai_project_form.dart)
   takes a title (120 characters), description (1,200), major, experience,
   1–52 weeks, 1–10 people, answer language, optional skills, NIS budget
   and constraints. Advisor prefill copies the chosen title, summary and
   original preferences, including the available weeks. It leaves interests,
   citations, account data and the other recommendations behind.
2. [PlannerRepository](../lib/services/planner_repository.dart) sends an
   authenticated `POST /ai/planner`. The JWT guard checks the account and
   session. [The DTO](../backend/src/ai/dto/planner-request.dto.ts) shares
   Advisor validation and rejects unknown keys. The response is private and
   uncached. The existing AI service checks enablement, provider, shared
   quotas and concurrency before starting retrieval.
3. [PlannerService](../backend/src/ai/planner.service.ts) uses the same
   bilingual search and public filters described above. The title and
   description take the place of interests, followed by skills and major.
   At most 12 screened records enter the prompt as untrusted data under
   request-local aliases. Gemini gets the brief, server instructions and
   native JSON schema in one generation call. No automatic retries.
4. [Server validation](../backend/src/ai/planner-response.ts) checks exact
   fields, types, lengths, duplicate parts, language cues and common unsafe
   or commercial claims. Each milestone represents an implementation phase.
   Its inclusive range starts immediately after the preceding phase. The
   schedule runs from week 1 to the requested end, with at most eight phases.
   This makes the displayed duration a planning window. A one-week brief
   gets one phase. There is one role and responsibility per member. A
   software plan has an empty BOM, hardware requires an essential part and
   mixed work needs both software and hardware. Parts have quantities 1–100.
5. Reject unissued aliases. Recheck up to three cited records against current
   visibility and label rules. Drop records that disappeared, changed names
   or became private. In parallel, search public products for the validated
   BOM. Empty searches are valid. A database failure yields a sanitized
   `AI_RETRIEVAL_UNAVAILABLE` error. No invented references fill the gaps.
6. [Flutter checks the response](../lib/models/planner_result.dart) and
   displays expandable sections, including testing and risk mitigation.
   Existing shell callbacks open catalog items, marketplace listings and
   projects. Use the shell's AI Tools navigation to return from the catalog.
   **Back to project ideas** returns to the original Advisor results.
   **Edit planning inputs** restores the form and requires an explicit new
   submission. State lives in memory. Leaving the tool, reloading or signing
   out can discard it. Leaving a loading screen does not cancel server work.

### How the component estimate works

[The pricing code](../backend/src/ai/planner-cost.ts) runs two bounded reads
for up to eight requirements, even if the original context contained no
parts. It reads at most 64 rows per table ordered by ID. Catalog entries
are public. Marketplace rows must pass the same approved, available, positive
stock and active verified seller checks as browsing. Only public name, price,
record kind, destination ID and applicable quantity are returned.

- **Exact** means equal names after Unicode NFKC, case and whitespace
  normalization. It establishes record identity only. Check ratings,
  interfaces, dimensions and suitability before selecting any part.
- **Possible** requires all retained search concepts to match whole tokens
  in the product name, including bilingual aliases. Substring hits alone
  are insufficient. **None** means no qualifying record in the sample.
- Pick one record per requirement. Prefer exact, then sufficient listed
  quantity, then a known price. Stable ties favor catalog then ID order.
  This does not optimize for the cheapest item. Catalog stock is unknown.
  No inventory is reserved. Prices and availability can change.
- Compute each priced exact line using Prisma Decimal unit price multiplied
  by quantity. Insufficient listings, unpriced records, possible matches
  and missing parts have null subtotals. Optional lines can show a price
  but never enter the required subtotal. With no known essential lines the
  subtotal is null. A genuine zero price counts. Amounts use two-decimal
  NIS strings.
- Subtract the known subtotal from a supplied budget, even when partial.
  Only a fully priced essential list with a budget gets a fit decision.
  For example, three sensors at 0.10 NIS use 0.30 of a 10.15 NIS budget.
  If a required buzzer is missing, the balance after known costs is 9.85
  NIS, and affordability remains unknown. Labor, shipping, optional parts
  and other project expenses fall outside this calculation.

### Manual Planner verification

Use the two local commands above only in an authorized development setup.
Try the following synthetic request through the form.

```json
{
  "title": "Water leak alert for a lab bench",
  "description": "Use a water sensor to detect a leak in a tray, log the time and signal with a buzzer. Demonstrate with a simulated input first.",
  "major": "Computer Engineering",
  "experienceLevel": "BEGINNER",
  "skills": ["Python", "Arduino", "Digital inputs"],
  "durationWeeks": 6,
  "teamSize": 2,
  "budgetNis": 150.50,
  "constraints": "Use a low-voltage educational kit. Keep electronics dry. No mains wiring. Include a repeatable alarm test.",
  "language": "en"
}
```

Check all six weeks exactly once, two responsibilities, concrete acceptance
criteria, risks and a hardware list. Compare matched prices, quantities and
names against opened records. Check the essential subtotal by hand and
confirm missing parts leave a partial estimate. Results depend on local
records. Try the same brief with Arabic answers and the Arabic interface.
Also test a solo software-only simulation, then enter via Advisor and return
without regenerating ideas. Check light and dark themes and a compact viewport.

### Limits and verification

The search caps and small vocabulary can miss valid products. Technical
requirements are shown for human review. No automatic electrical check,
supplier inventory confirmation, order placement or project publication
occurs. Screening can reject useful technical wording or miss unsafe prose,
names or incorrect advice. Review suggestions with a supervisor. The larger
plan may exceed the default provider token or time limit. The diagnostic
settings above do not guarantee a successful response.

### Automated verification on the Planner working tree

| Offline check | Result |
|---|---|
| Backend AI suite including [Planner tests](../backend/src/ai/planner.spec.ts) | 253 passed |
| Full backend unit suite | 516 passed across 40 files |
| Backend build and lint | Passed. 15 lint warnings in unchanged files outside AI |
| [Planner](../test/planner_test.dart) and [Advisor](../test/advisor_test.dart) Flutter tests | 22 passed |
| Full Flutter suite and analyzer | 302 passed. No analyzer issues |
| Flutter web build with AI Tools enabled | Passed. Existing secure storage WebAssembly and Cupertino font warnings |
| Git whitespace checks | Passed for tracked changes and new files |

The focused counts are subsets of the full suites. Tests used mock providers,
isolated Prisma fixtures and mock HTTP. Flutter tests exercise the three source
callbacks. Verify the destination pages with real development records during
manual testing. No live Planner generation or live database search was run.
Provider schema acceptance, response quality in both languages, latency,
actual token use and local product coverage still need a live check.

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
