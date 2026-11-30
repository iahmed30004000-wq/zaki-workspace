# BOARD — who works on what

**One row = one agent = one cloud session = one branch = one PR.** Nobody edits a file that is owned by another row.
`AGENTS.md` is the rules file and applies to every row; nothing here overrides it. The pattern is the one of
`zaki-ai-OSM` (`docs/agents/` there); the work stays in this repository.

## How a row works

1. Take the first row whose **depends-on** is `merged` (or `—`) and whose status is `todo`. Its branch is `agents/<id>-<slug>`,
   cut from an up-to-date `main`, in a cloud session of its own. Nothing is built on the owner's machine (his decision,
   2026-11-30): that machine only keeps this board, the merge queue and the deploy log.
2. The PR is titled `[ID] …` and starts with the **Definition of Done** (what must work · the tests · the edge cases that
   matter · the blockers), as `AGENTS.md` asks. A behaviour change ships a test that fails before it and passes after it.
3. Touch **only** the files in «owns». A file you need that is under a **lock** or owned by another row → do not edit it;
   write the one-line change you need in the PR under «noticed, not fixed» and carry on.
4. A row starts by checking that what it fixes is still true on `main`. If it is not, the row is closed with one line saying
   so and no PR.
5. **The merge queue is ONE PR at a time.** Merging is the owner's decision (`AGENTS.md`); his standing word for the rows of
   this board (2026-11-30) is: one PR at a time, green CI only, a reviewer agent on every PR. So a PR is merged only when:
   CI is green on its last commit · a reviewer agent (read-only, a different agent from the builder) has read it and its
   blocking findings are answered · it holds the latest `main`. Red after 2 fixes → the PR stays open, says why, and the row
   stops. A row outside this board, or one of the kinds in the second ⚠️ below, still waits for his own word.
6. After a merge the row's session is closed. After each merged batch one «Deploy:» line goes into `docs/agents/DEPLOY.md`.
7. **Status is read from GitHub** (the PR with the `[ID]` prefix: open = in review, merged = merged). This file is refreshed
   by the orchestrator in batches; a row does not edit it.

⚠️ A merge is not a deploy. Seen on 2026-11-30: Coolify builds this app from Git (`main`, HEAD) and only on a manual
«Redeploy» — #395 was not live until that was pressed — and the webhook secrets of `image.yml` are not set. A merge that
touches `android/**` publishes the phone app's release «android-latest» by itself (`android.yml`).
🔧 A deploy is a «Redeploy» in Coolify on the owner's word, then the checks and a line in `DEPLOY.md`.

⚠️ Rows that touch money logic, a destructive migration, a published contract, or customer data to a model are never started
by an agent. 🔧 They wait for the owner's own word (`AGENTS.md`, the fixed blockers).

## Locks (one owner at a time — the owner is the row named here)

| Shared file | Held by | Why |
|---|---|---|
| `prisma/schema.prisma` + `prisma/migrations/**` | nobody in wave 1 | additive only; one migration row at a time, each in its own timestamp folder |
| `src/server/validation.ts` | J1 (`profileSchema` and a profile-only job-title shape beside it; never `jobTitleShape`, which `registerSchema` shares) | one file of shared zod shapes |
| `src/lib/i18n/dict.ts` | nobody in wave 1 | a row adds its strings to an existing fragment it owns, so the list of fragments does not change |
| `src/app/desktop.css`, `src/app/globals.css` | nobody in wave 1 | one sheet each; the freeze tests read them whole |
| `docs/agents/**` | the orchestrator | so the board and the deploy log never conflict |

## Wave 0 — the patch that came before the board

| ID | Title | Owns | Depends on | Status |
|---|---|---|---|---|
| P0 | The info panel's music and GIF tabs (commit `e515ada5`, the owner's patch applied as it came), plus the review's fix `adf6c6ae`: a GIF that plays by itself is drawn in the computer's media grid | `src/server/chat/media.ts`, `src/app/api/chat/conversations/[id]/media/route.ts`, `src/lib/chat/v2/info/**`, `src/components/chat/v2/info/info-tabs.tsx`, its lines in `src/app/desktop.css` and in `ar.chat-features.json` / `ar.chat-info.json` / `ar.tg-sheets.json`, its tests | — | merged (#395, `e04bee25`) |

## Wave 1 — independent of each other

Not started. Both rows were checked against `main` on 2026-11-30 and are still true — the two faults are still there, so
neither is done. Each waits for its cloud session.

| ID | Title | Owns | Depends on | Status | Lock |
|---|---|---|---|---|---|
| J1 | `PATCH /api/me` can clear a job title. Today an empty one is read as «unchanged» (`jobTitleShape` turns `""` into `undefined`, `updateProfile` skips it), so a person can never remove their own title — only somebody above them can, from People. An absent `jobTitle` must stay «unchanged». No client change: the site and the phone already send an empty string | `profileSchema` plus a profile-only job-title shape beside it in `src/server/validation.ts`; `ProfilePatch` and `updateProfile` in `src/server/services/users.ts`; a test of its own in `tests/` or `tests/db/` | — | todo | validation (as the Locks table says) |
| K1 | The password rule's error keys `password.min8` / `password.letter` / `password.digit` have no Arabic sentence, so the person's own password change («إعداداتي» → «حسابي», `passwordErrorText` in `src/components/profile-form.tsx`) shows a general error instead of the rule | the three keys in `src/lib/i18n/ar.onboarding.json` (beside `password.wrong_current`; its own lines only), a test of its own in `tests/` | — | todo | no |

## Later — not started in wave 1, and why

| ID | Title | Owns | Depends on | Status | Why it waits |
|---|---|---|---|---|---|
| K2 | The registration screen still shows a general error for a weak password: its route answers `validation.failed` with no message key, so the form never reads the details | `src/app/api/auth/register/route.ts` (its validation answer only), a test of its own; `tests/register-hardening.test.ts` pins the form and stays as it is | K1 | todo | needs K1's three sentences first |
| A1 | Android: the add button and the vote box of «الأفكار» show to someone who may not add ideas; the server refuses. The phone has no «may edit» flag today | `android/app/src/main/java/io/zakiai/workspace/feature/desk/DeskScreens.kt` and `DeskViewModels.kt`, `core/net/N6Dtos.kt` (`IdeasAnswer`), and one OPTIONAL field added to the answer of `GET /api/ideas` (`src/app/api/ideas/route.ts`) | — | todo | ⚠️ CI is the only compiler a row can count on, and a merge that touches `android/**` publishes the release «android-latest» by itself. 🔧 Started alone, after wave 1, and merged only on the owner's own word |
| F1 | `tests/db/members-ui-api.test.ts`: the assertion «ADMIN creating MEMBER» of the test «rank creatable…» failed once in a full `test:db` run and passes alone: find the shared state | that test file and the harness lines it needs | — | todo | ⚠️ needs a PostgreSQL to reproduce. 🔧 Started in a session that has one (`docker compose up db -d`) |

Noticed while writing the rows, not a row yet: `jobTitle.min2`, `jobTitle.max60` and `bio.max500` have no Arabic sentence
either, and the profile form shows only the general error for them.

## Ramp

Wave 1 has **2** rows. That is the honest count: this repository has no open issue and no handover file, so the rows are the
«noticed, not fixed» lines of the merged PRs (#360, #361) that a reviewer agent confirmed against `main` on 2026-11-30, and
only the ones an agent can prove with a test. The number of agents never exceeds the number of independent rows. A wave that merges with no conflict and no red `main` → the next rows start. New rows come from: an issue
the owner opens, a «noticed, not fixed» line of a merged PR, or a row the owner dictates; each is added here by the
orchestrator before anybody starts it.

Not rows, on purpose (they are the owner's decisions, listed in `docs/restructure/OWNER-TODO.md` and `COVERAGE.md`): which
old screens to remove, the pending names of the navigation (D-N1, D-N4), the «chips and panels» drawing he has not picked.
