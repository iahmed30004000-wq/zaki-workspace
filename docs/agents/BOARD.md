# BOARD — who works on what

**One row = one agent = one worktree = one branch = one PR.** Nobody edits a file that is owned by another row.
`AGENTS.md` is the rules file and applies to every row; nothing here overrides it. The pattern is the one of
`zaki-ai-OSM` (`docs/agents/` there); the work stays in this repository.

## How a row works

1. Take the first row whose **depends-on** is `merged` (or `—`) and whose status is `todo`. Its branch is `agents/<id>-<slug>`,
   cut from an up-to-date `main`, in a worktree of its own.
2. The PR is titled `[ID] …` and starts with the **Definition of Done** (what must work · the tests · the edge cases that
   matter · the blockers), as `AGENTS.md` asks. A behaviour change ships a test that fails before it and passes after it.
3. Touch **only** the files in «owns». A file you need that is under a **lock** or owned by another row → do not edit it;
   write the one-line change you need in the PR under «noticed, not fixed» and carry on.
4. A row starts by checking that what it fixes is still true on `main`. If it is not, the row is closed with one line saying
   so and no PR.
5. **The merge queue is ONE PR at a time.** A PR is merged only when: CI is green on its last commit · a reviewer agent
   (read-only, a different agent from the builder) has read it and its blocking findings are answered · it holds the
   latest `main`. Red after 2 fixes → the PR stays open, says why, and the row stops.
6. After a merge the row's worktree is removed. After each merged batch one «Deploy:» line goes into `docs/agents/DEPLOY.md`.
7. **Status is read from GitHub** (the PR with the `[ID]` prefix: open = in review, merged = merged). This file is refreshed
   by the orchestrator in batches; a row does not edit it.

⚠️ Merging does not deploy by itself: production is the image of `main`, and pointing Coolify at it is the owner's switch
(`AGENTS.md`, «Deployment»). 🔧 The owner deploys from the «Deploy:» lines of `DEPLOY.md`.

⚠️ Rows that touch money logic, a destructive migration, a published contract, or customer data to a model are never started
by an agent. 🔧 They wait for the owner's own word (`AGENTS.md`, «Fixed blockers»).

## Locks (one owner at a time — the owner is the row named here)

| Shared file | Held by | Why |
|---|---|---|
| `prisma/schema.prisma` + `prisma/migrations/**` | nobody in wave 1 | additive only; one migration row at a time, each in its own timestamp folder |
| `src/server/validation.ts` | J1 (its `profileSchema` only) | one file of shared zod shapes |
| `src/lib/i18n/dict.ts` | nobody in wave 1 | a row adds its strings to an existing fragment it owns, so the list of fragments does not change |
| `src/app/desktop.css`, `src/app/globals.css` | nobody in wave 1 | one sheet each; the freeze tests read them whole |
| `docs/agents/**` | the orchestrator | so the board and the deploy log never conflict |

## Wave 0 — the patch that came before the board

| ID | Title | Owns | Depends on | Status |
|---|---|---|---|---|
| P0 | The info panel's music and GIF tabs (patch `d29c4f4`), plus the review's fix: a GIF that plays by itself is drawn in the computer's media grid | `src/server/chat/media.ts`, `src/lib/chat/v2/info/**`, `src/components/chat/v2/info/info-tabs.tsx`, its tests | — | merged (#395, `e04bee25`) |

## Wave 1 — independent of each other

| ID | Title | Owns | Depends on | Status | Lock |
|---|---|---|---|---|---|
| J1 | `PATCH /api/me` can clear a job title: an empty one is read as «unchanged» today, so a title once written can never be removed (noticed in #361) | `profileSchema` in `src/server/validation.ts`, `updateProfile` in `src/server/services/users.ts`, a test of its own in `tests/` or `tests/db/` | — | todo | validation (its schema only) |
| K1 | The password rule's error keys `password.min8` / `password.letter` / `password.digit` have no Arabic sentence, so every screen but the first sign-in shows a general error instead of the rule (noticed in #361) | the three keys in ONE existing fragment `src/lib/i18n/ar.accounts.json` (its own lines only), a test of its own in `tests/` | — | todo | no |

## Later — not started in wave 1, and why

| ID | Title | Owns | Depends on | Status | Why it waits |
|---|---|---|---|---|---|
| A1 | Android: the add and vote buttons of «الأفكار» show to someone who may not add ideas; the server refuses (noticed in #360) | the ideas screen under `android/app/src/main/java/io/zakiai/workspace/feature/**` (the row names the file first) | — | todo | ⚠️ no Android toolchain on the orchestrator's machine: CI is the only compiler. 🔧 Started alone, after wave 1, so a red build blocks nobody |
| F1 | `tests/db/members-ui-api.test.ts` («ADMIN creating MEMBER») failed once in a full `test:db` run and passes alone (noticed in #361): find the shared state | that test file and the harness lines it needs | — | todo | ⚠️ needs a local PostgreSQL to reproduce. 🔧 Started when the orchestrator's machine has one (`docker compose up db -d`) |

## Ramp

Wave 1 has **2** rows. That is the honest count: this repository has no open issue and no handover file, so the rows are the
«noticed, not fixed» lines of the merged PRs that are still true on `main` today, and only the ones an agent can prove with a
test. The number of agents never exceeds the number of independent rows (and never 5 on this machine). A wave that merges
with no conflict and no red `main` → the next rows start. New rows come from: an issue the owner opens, a «noticed, not
fixed» line of a merged PR, or a row the owner dictates; each is added here by the orchestrator before anybody starts it.

Not rows, on purpose (they are the owner's decisions, listed in `docs/restructure/OWNER-TODO.md` and `COVERAGE.md`): which
old screens to remove, the pending names of the navigation (D-N1, D-N4), the «chips and panels» drawing he has not picked.
