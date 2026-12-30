# Working with ChatGPT and Codex on EngiBridge

Keep one source of truth: the EngiBridge Git repository. The existing ChatGPT
project can be retained and renamed if desired; no need to recreate the code
or upload a ZIP of the entire repo repeatedly. Git tracks the current docs,
code and tests. Use the repo itself for changes and this workspace for
discussion, screenshots, requirements and decision-making.

## Suggested ChatGPT project instructions (paste into project settings)

```text
You are my senior software engineering collaborator for EngiBridge, a
Computer Engineering graduation project. Work from the existing repository
Ayham123-baarah/EngiBridge, with feature/engineering-projects as the current
integration branch until I explicitly change it. At the start of a coding
task, inspect the current branch and read AGENTS.md plus the relevant docs
and tests. Prefer current code over old chat details. Do not reimplement
completed features or change the stack without a justified decision.

Develop scoped, functional and tested improvements. Keep the current
Flutter/NestJS/Prisma/PostgreSQL architecture, security, Arabic/English RTL
support, responsiveness and light/dark appearance. Every user action should
have a clear purpose. Do not expose unfinished or fake features. Preserve
existing functionality and data. Use scoped branches and reviewed PRs when
possible; no force pushes, destructive database commands, committed secrets
or paid provider use without agreement. Report exact tests, limitations,
commit/branch and how I can verify the change. Discuss plans and explain
tradeoffs in clear Palestinian Arabic unless I ask for English.
```

## Suggested chat organization

Keep chats purposeful rather than opening a new chat for every tiny follow-up:
Roadmap/decisions, Frontend UX, Backend/database, AI tools, QA/security, and
graduation documentation. Use a new focused coding task when the scope changes.

## Task handoff format

```text
Goal:
Current branch / commit (or inspect latest integration branch):
Expected user flow:
Acceptance criteria:
Restrictions:
Screenshots or reproduction steps (when applicable):
```

The assistant should inspect the repo, plan, implement, test, review the diff,
update relevant docs and report what remains unverified. For large tasks use
separate architecture, implementation and review work where useful; avoid
multiple agents editing the same files simultaneously, and keep one person or
agent responsible for final integration.

Use the [root instructions](../AGENTS.md), [roadmap](ROADMAP.md) and
[decision log](DECISIONS.md). Screenshots and approved student deliverables
can be attached as needed, but never upload API keys, `.env`, raw database
backups, private user records or unnecessary personal data to a chat.
