# EngiBridge — technical decision log

Keep decisions small and durable. For new decisions record date, status,
context, choice, tradeoff and relevant evidence/commit. Superseded decisions
stay visible with a reference to their replacement.

| Decision | Status | Rationale and boundaries |
| --- | --- | --- |
| D-01 Flutter + NestJS + PostgreSQL/Prisma | Existing | Single repository for the current frontend/backend. Supabase is retired from the active app; see [migration notes](retire-supabase.md). No unnecessary stack rewrite. |
| D-02 Server-owned authentication and authorization | Existing | JWT and role/account controls on the server, not UI visibility alone. Retain existing verification/ownership/moderation checks. |
| D-03 Shared UI and localization | Existing | Preserve central theme, widgets, English/Arabic RTL and light/dark. Use current code over older mockups. |
| D-04 AI previews hidden by default | Existing, 2026-12-30 | The four screens do not execute AI at baseline; keep them for development behind `ENABLE_AI_TOOLS_PREVIEW` and expose only functional features. See [UX cleanup](ux-cleanup.md). |
| D-05 Feature-branch workflow | Adopted for future tasks | Use `feature/engineering-projects` as current integration branch until owner chooses another. Prefer scoped branches, tests and reviewed PRs; direct documentation/fix updates only if agreed. Do not force-push or overwrite work. |
| D-06 Advisor then Planner | Proposed | Prioritize idea selection and execution planning with real platform data over four disconnected generic chats. |
| D-07 Provider-independent AI interface | Proposed | Choose provider/model later with the owner after checking cost, structured output, language, privacy and capability. Backend-only credentials; tests use a mock, not a paid API. |
| D-08 Grounded, read-only AI tools | Proposed | The provider may suggest; the server verifies public data, IDs and calculations. Users confirm any subsequent app actions. No direct AI DB access, writes or fabricated pricing. |

The [roadmap](ROADMAP.md) separates baseline facts from next steps.
