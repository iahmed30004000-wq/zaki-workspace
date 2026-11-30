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
| `src/server/validation.ts` | nobody (J1 gave it back when #398 merged) | one file of shared zod shapes |
| `src/lib/i18n/dict.ts` | nobody in wave 1 | a row adds its strings to an existing fragment it owns, so the list of fragments does not change |
| `src/app/desktop.css`, `src/app/globals.css` | nobody in wave 1 | one sheet each; the freeze tests read them whole |
| `docs/agents/**` | the orchestrator | so the board and the deploy log never conflict |

## Wave 0 — the patch that came before the board

| ID | Title | Owns | Depends on | Status |
|---|---|---|---|---|
| P0 | The info panel's music and GIF tabs (commit `e515ada5`, the owner's patch applied as it came), plus the review's fix `adf6c6ae`: a GIF that plays by itself is drawn in the computer's media grid | `src/server/chat/media.ts`, `src/app/api/chat/conversations/[id]/media/route.ts`, `src/lib/chat/v2/info/**`, `src/components/chat/v2/info/info-tabs.tsx`, its lines in `src/app/desktop.css` and in `ar.chat-features.json` / `ar.chat-info.json` / `ar.tg-sheets.json`, its tests | — | merged (#395, `e04bee25`) |

## Wave 1 — independent of each other

Both rows are merged (2026-11-30), one PR at a time, each on a green CI and after a read-only reviewer agent that was not
its builder; neither reviewer had a blocking finding. Neither is deployed yet: see `DEPLOY.md`, batch 1.

| ID | Title | Owns | Depends on | Status | Lock |
|---|---|---|---|---|---|
| J1 | `PATCH /api/me` can clear a job title. Today an empty one is read as «unchanged» (`jobTitleShape` turns `""` into `undefined`, `updateProfile` skips it), so a person can never remove their own title — only somebody above them can, from People. An absent `jobTitle` must stay «unchanged». No client change: the site and the phone already send an empty string | `profileSchema` plus a profile-only job-title shape beside it in `src/server/validation.ts`; `ProfilePatch` and `updateProfile` in `src/server/services/users.ts`; a test of its own in `tests/` or `tests/db/` | — | merged (#398, `60765dad`) | validation, given back at the merge |
| K1 | The password rule's error keys `password.min8` / `password.letter` / `password.digit` have no Arabic sentence, so the person's own password change («إعداداتي» → «حسابي», `passwordErrorText` in `src/components/profile-form.tsx`) shows a general error instead of the rule | the three keys in `src/lib/i18n/ar.onboarding.json` (beside `password.wrong_current`; its own lines only), a test of its own in `tests/` | — | merged (#397, `d4e3c041`) | no |

## Wave 2 — a row the owner dictated (2026-11-30)

A row that touches a published contract waits for the owner's own word (the second ⚠️ above). This one had it: his request of
2026-11-30 for the media buyer's door.

| ID | Title | Owns | Depends on | Status |
|---|---|---|---|---|
| W2 | A person's task on the media buyer IS its Workspace card: `/api/v1` reads the cards of the token's space that are open to the whole space (finished ones included), moves a card as the person who moved it (the app's own move route), hands over the card's log and its changes, and the people numbers of «لوحة المالك» (the board's own route). Three system-only scopes for «الميديا باير»; section 12 of `docs/contracts/workspace-door.v1.md`; the other repository's side is `docs/restructure/ordered-prompts/zaki-mediabuyer-W2.md` | `src/app/api/v1/**` (the five new routes), `src/server/services/api-door-work.ts`, `src/server/door/work-acting.ts`, their lines in `api-door.ts` / `tokens.ts` / `payload.ts` / `systems.ts` / `api-tokens.ts` / `door/messages.ts`, the warning line of `src/components/system-tokens-card.tsx`, the two i18n fragments of the tokens, comments in `acting-as.ts` and `auth.ts`, the contract and the ordered prompt, the generated `docs/CODEMAP.md`, `tests/db/api-door-work.test.ts` and the pins it moved | — | merged (#400, `a0391122`) |

## Later — not started in wave 1, and why

| ID | Title | Owns | Depends on | Status | Why it waits |
|---|---|---|---|---|---|
| K2 | The registration screen still shows a general error for a weak password: its route answers `validation.failed` with no message key, so the form never reads the details | `src/app/api/auth/register/route.ts` (its validation answer only), a test of its own; `tests/register-hardening.test.ts` pins the form and stays as it is | K1 (merged) | todo | nothing: K1's three sentences are on `main`, so this is the next row an agent may take |
| A1 | Android: the add button and the vote box of «الأفكار» show to someone who may not add ideas; the server refuses. The phone has no «may edit» flag today | `android/app/src/main/java/io/zakiai/workspace/feature/desk/DeskScreens.kt` and `DeskViewModels.kt`, `core/net/N6Dtos.kt` (`IdeasAnswer`), and one OPTIONAL field added to the answer of `GET /api/ideas` (`src/app/api/ideas/route.ts`) | — | todo | ⚠️ CI is the only compiler a row can count on, and a merge that touches `android/**` publishes the release «android-latest» by itself. 🔧 Started alone, after wave 1, and merged only on the owner's own word |
| F1 | `tests/db/members-ui-api.test.ts`: the assertion «ADMIN creating MEMBER» of the test «rank creatable…» failed once in a full `test:db` run and passes alone: find the shared state | that test file and the harness lines it needs | — | todo | ⚠️ needs a PostgreSQL to reproduce. 🔧 Started in a session that has one (`docker compose up db -d`) |

Noticed, not a row yet (from writing the rows, and from the «noticed, not fixed» lines and the reviewers of #397 and #398):

- `jobTitle.min2`, `jobTitle.max60` and `bio.max500` have no Arabic sentence, and the profile form shows only the general
  error for them.
- ⚠️ The new-password field of the profile form carries `minLength={8}`: a browser stops a too-short password with its own
  bubble, in the browser's language, before any request, so K1's «8 خانات» sentence is reached only by a client without that
  attribute (the letter and digit sentences are reached normally). 🔧 A row owning `src/components/profile-form.tsx` shows
  the Arabic sentence for that case too.
- ⚠️ The site and the phone send the whole profile form from the values they loaded. Since J1, a person whose form was open
  with an empty title while somebody above gave them one removes it on their next save (before, the empty field was ignored;
  a stale non-empty title and the bio were always overwritten this way). 🔧 A row that makes both clients send only the
  fields that changed.
- ⚠️ The People screen accepts a job title of 1 to 80 characters, the profile 2 to 60: a person given a 1-character or a
  61+ title cannot save their profile until they change or empty the field. 🔧 A row that gives both one rule.
- The profile form trusts `maxLength={60}` on the job-title field, and nothing tells the person that one character is too
  short before they save.

- From #400 (W2) and its two reviewers:
  - ⚠️ The existing «الميديا باير» token keeps the two scopes it was born with. 🔧 The owner makes a new one on «توكنات الأنظمة»
    after the deploy and revokes the old one; the media buyer's own session then follows its ordered prompt.
  - ⚠️ The title of a card reaches the media buyer, and a card made from a chat message is titled with the message's first
    line (its description never leaves). 🔧 Written in the contract and on the tokens page; a card that must not be read is
    made «المعنيين بس» or kept in another space.
  - ⚠️ `GET /api/v1/people/stats` is the company's table, with staff names: a person's cards in every space count, a card of
    a private space included (as one more in its holder's open count; nothing else of it is told). 🔧 It is what makes the
    numbers equal «لوحة المالك»; a token that must not learn them is not given that scope. Written in the contract and on
    the tokens page.
  - No index serves `TaskActivity` by `createdAt` alone; the changes feed reads through the cards of one space. An additive
    index is a migration row of its own when the feed grows.
  - `/api/integrations/api-tokens` still accepts `mcp.*` and `chat.structure` by hand from anybody holding
    `integrations.manage` (it was so before W2; the three new scopes are refused there).
  - The comment on `ApiToken.permissions` in `prisma/schema.prisma` still lists four names (a comment; the file is locked).

## Decisions log

The owner's word for wave 1 (2026-11-30): do the two rows without asking him anything, take the decisions, write them here.

| Date | Row | Decision | Why |
|---|---|---|---|
| 2026-11-30 | wave 1 | Unlike rules 1 and 6 above (one row = one cloud session of its own), one cloud session built both rows, each on its own branch and PR (`agents/k1-password-rule-arabic`, `agents/j1-clear-job-title`), and edited this board and `DEPLOY.md` as the orchestrator | the owner's instruction for this wave; the rows share no file, and each PR still got a reviewer agent that was not its builder |
| 2026-11-30 | wave 1 | Order of the merge queue: K1 (#397) first, then J1 (#398) after it took the new `main` and its CI ran again | K1 was green and reviewed first; a PR is merged only while it holds the latest `main` |
| 2026-11-30 | K1 | The three sentences repeat the onboarding's `onboarding.err_min8` / `_letter` / `_digit` word for word, and the test pins that | the same rule must read the same in both places; they are also the phone's sentences |
| 2026-11-30 | J1 | An empty or spaces-only job title on `PATCH /api/me` removes it (NULL); an absent one is «unchanged»; `null` is still refused (422) as before | both clients send an empty string; a second spelling of «remove» is a wider contract than the row asked for |
| 2026-11-30 | J1 | The profile got a shape of its own (`ownJobTitleShape`); `jobTitleShape` and `registerSchema` are untouched, and a test pins that registration still reads an empty title as «nothing given» | the lock on `validation.ts` said so |
| 2026-11-30 | J1 | The comment on `ProfilePatch.jobTitle` sits on the field's own line | `docs/CODEMAP.md` records the line count of `users.ts` and is outside the row: one more line would have forced an edit of a generated file |
| 2026-11-30 | wave 1 | The reviewers' non-blocking notes were not fixed in the two PRs, except a misleading test title in #398 (`217de0e`, pushed before its merge); the rest are the «noticed» lines above | `AGENTS.md`: review checks against the Definition of Done, anything else is noted and not fixed in the same PR |
| 2026-11-30 | wave 1 | Nothing was deployed | a merge is not a deploy; «Redeploy» is the owner's word (`DEPLOY.md`) |
| 2026-11-30 | W2 | Built in the same cloud session as wave 1, on the session's own branch, with TWO reviewer agents (security; correctness and contract) | the owner's request arrived in that session; the change lends a person's identity to a token, so it got a second reader |
| 2026-11-30 | W2 | The new routes live under `/api/v1` behind three NEW system-only scopes; v1's four permissions and every existing answer are unchanged | the owner asked for `/api/v1`; a published contract never breaks, so nothing a sender already called changed |
| 2026-11-30 | W2 | A move is the app's own `POST /api/tasks/:id/move` run as the person; the numbers are `GET /api/owner-board` run as the token's maker | «extend, never rebuild»: one rule for who may move a card, one definition of each number |
| 2026-11-30 | W2 | `actorUserId` that is not a usable person of the space is refused (`422`); the token's own identity is used only when nobody is named | the request said «must be a member; else the token's bot user»: a silent move under another name would write a false line in «سجل النشاط» |
| 2026-11-30 | W2 | A changes feed (`GET /api/v1/tasks/changes`), not a webhook | a signed outbound webhook needs a stored address and secret (a new table, a migration); the feed needs neither |
| 2026-11-30 | W2 | Besides the cards the token created itself (readable as v1 always allowed, whatever happens to them later), only cards of the token's space that are open to the whole space («المساحة كلها») are readable, whoever made the token | a card of the owner's private space, or one «المعنيين بس» that somebody else made, must never be visible; silent oversight does not travel through a token |
| 2026-11-30 | W2 | The description of a card the token did not create is never returned; the title is | the security reviewer showed that «اعمل منها مهمة» writes the chat message there; a card without a title is no card |
| 2026-11-30 | W2 | The three scopes are held only while the token's maker is of the OWNER rank, read on every request | the security reviewer's finding: a demoted maker's token could move a card in a colleague's name |
| 2026-11-30 | W2 | The log's actor is returned only to a token holding `tasks.read.all`; a plain `tasks.read` token reads the log of its own cards with no person | the request gave the log to `tasks.read`, and the contract promised those tokens no other person |
| 2026-11-30 | W2 | `assigneeIds` (opaque ids) was added to the card's answer for `tasks.read.all` | without it the media buyer cannot tell whose card a card is |
| 2026-11-30 | W2 | Merged on a green CI of its last commit; both reviewers had approved the commit before it (`a76207a`), and the last one (`c054c7a`) is the one defect they found in that look, fixed with its test and not read again; not deployed | the owner's word for this request was «merge when green»; a deploy is his own step |
| 2026-11-30 | W2 | The row was written on this board after its merge, not before its start as the «Ramp» paragraph asks | the request came straight from the owner into a running session; the board records it rather than gates it |

## Ramp

Wave 1 had **2** rows, both merged with no conflict and no red `main`. That was the honest count: this repository has no open issue and no handover file, so the rows are the
«noticed, not fixed» lines of the merged PRs (#360, #361) that a reviewer agent confirmed against `main` on 2026-11-30, and
only the ones an agent can prove with a test. The number of agents never exceeds the number of independent rows. A wave that merges with no conflict and no red `main` → the next rows start. New rows come from: an issue
the owner opens, a «noticed, not fixed» line of a merged PR, or a row the owner dictates; each is added here by the
orchestrator before anybody starts it.

Not rows, on purpose (they are the owner's decisions, listed in `docs/restructure/OWNER-TODO.md` and `COVERAGE.md`): which
old screens to remove, the pending names of the navigation (D-N1, D-N4), the «chips and panels» drawing he has not picked.
