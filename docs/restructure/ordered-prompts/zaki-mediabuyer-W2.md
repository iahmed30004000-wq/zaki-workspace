# zaki-mediabuyer — ordered prompt W2 (a person's task IS its Workspace card)

**Repository:** the media buyer (`zaki-mediabuyer`), which already creates tasks in Zaki Workspace through the door `/api/v1` and reads their status. **Why (the owner,
2026-11-30):** a person's task here must BE its Workspace card — one id, both ways — and the card's log and the per-person numbers must come from the Workspace
(`TaskActivity`, «لوحة المالك»), never from a second copy kept here. The Workspace side is section 12 of `docs/contracts/workspace-door.v1.md` in the Workspace
repository: read it first, it is the contract. This file is executed HERE, by this system's own session; it is written in the Workspace repository and never run from there.

No secret, no ad token, no private address and no customer value is in this file. The owner pastes the Workspace's address and the token into this system's own settings.

## Impact

| System | What changes | Breaking? |
|---|---|---|
| Zaki Workspace | six additions to `/api/v1` behind four new scopes (`tasks.read.all`, `tasks.move`, `tasks.comment`, `people.stats.read`); the system «الميديا باير» of «توكنات الأنظمة» now holds them | no: nothing a v1 token could do changed, no existing token gained a scope |
| zaki-mediabuyer (here) | the steps below | no: the two calls it makes today keep working with the token it has |
| OMS, System 7, n8n | nothing | — |

## The changes, in this order

### 1. A new token
⚠️ The token this system holds today was born with two scopes and keeps them. 🔧 The owner makes a new one on «الإعدادات ← توكنات الأنظمة» (system «الميديا باير», the same
space), pastes it into this system's settings, and revokes the old one. Store it exactly as the current one is stored (encrypted, never logged, never in an answer).
Until then every new call below answers `403 door.forbidden`: treat that as «not connected yet», not as an error to retry.

### 2. One id
Keep the Workspace card id (`data.id` of `POST /api/v1/tasks`) on this system's task, and keep, per person, their **Workspace user id**. The ids come from
`GET /api/v1/people/stats` (`people[].id`, with the name beside it for the owner to match once in this system's settings). Never match by name automatically.
A card that already exists in the Workspace is linked by reading it: `GET /api/v1/boards` → `GET /api/v1/boards/{id}/tasks` (`assigneeIds` says who holds each card).
The `description` of a card this system did not create is always `null`: show the title and link to the card, never expect its text.
A `422` that names `cursor` while paging a list means the card the cursor pointed at left the list (archived, made private, deleted): start that list again from
its first page. This is the one `4xx` that is answered by starting over.

### 3. A move made here
When a person moves their task between stages here, send ONE request, with the column that stage maps to (the owner maps stages to columns once; the columns of a
board are in the `column` field of its cards):

```
POST <workspace>/api/v1/tasks/<card id>/move
Authorization: Bearer <token>
Idempotency-Key: mb:move:<this system's own move id>
Content-Type: application/json

{ "columnId": "<column id>", "actorUserId": "<the Workspace user id of the person who moved it>" }
```
- Send `actorUserId` only when the person is linked (step 2). Without it the move is recorded under the token's own identity.
- `403 door.forbidden`: the Workspace's own rules say that person may not move that card. Show it to the person and put the task back; do not retry and do not resend
  without `actorUserId` to get around it.
- `422 door.actor_not_allowed`: the link of step 2 is wrong or the person is no longer in the space. `404`: the card or the column is not visible to this token, or
  not to that person. `422 door.validation_failed` with `details.missing`: the project asks for those fields before a card is finished; show them to the person.
- After a `5xx`, retry at once with the same key; if the retry is late, read the card first (`GET /api/v1/tasks/<id>`).
- The same `Idempotency-Key` for every retry of the same move.

### 3b. A comment made here
When a person writes a note on their task here, send it as a comment on the card:

```
POST <workspace>/api/v1/tasks/<card id>/comments
Authorization: Bearer <token>
Idempotency-Key: mb:comment:<this system's own comment id>
Content-Type: application/json

{ "text": "<1 to 2000 characters>", "actorUserId": "<the Workspace user id of the person who wrote it>" }
```
- ⚠️ This needs the scope `tasks.comment`, which a token made before it existed does not hold (`403 door.forbidden`). 🔧 The owner makes a new token on «توكنات الأنظمة»
  and revokes the old one, as in step 1.
- `actorUserId` only when the person is linked; without it the comment is the token's own identity. The answer is `{ id, taskId, at }`: no text comes back, and no route
  returns a comment's text. `403`, `404` and `422 door.actor_not_allowed` mean what they mean for a move.
- **No customer data in the text**: the person's own words about the work, never a customer's name, phone or address.
- The same `Idempotency-Key` for every retry: a retry never writes a second comment, with one exception: after a `5xx` the comment may already be written and
  a retry writes it again, so look for the card's `task.commented` line in `GET /api/v1/tasks/<id>/activity` before sending again. A `503 door.busy` is the
  opposite case: nothing was done, wait `Retry-After` seconds and send it again with the same key.

### 4. A change made there
Every minute (or on the schedule this system already has), ask `GET /api/v1/tasks/changes?since=<one minute before the `at` of the last change held>` (URL-encoded) and
follow `nextCursor` until it is `null`. **For every line, whatever its `event`,** set the task here to the stage of `task.column` and to `task.status` — `task` is the card
as it is now. Do not filter on `task.moved`: a card is also finished or reopened with the tick box (`task.completed`, `task.reopened`). Drop a line whose `id` was already
applied (`since` is inclusive and the one-minute overlap is deliberate: delivery is at least once). A move this system made itself comes back here too: applying it again
changes nothing.

### 5. The log and the numbers are read, never stored
- The task's history screen reads `GET /api/v1/tasks/{id}/activity` (event, who, when, from/to column) when it is opened. Do not copy it into a table here.
- The per-person numbers read `GET /api/v1/people/stats?from=&to=` (finished, open, overdue, finished on time %, and `link` to the person's page in the Workspace).
  Cache for a few minutes at most; never keep a second count.

### 6. Failures
On `429` wait `Retry-After` seconds; on `5xx` retry with the same key; on any other `4xx` do not retry: log the `error.code` (never a title or a name) and show it in
this system's integration status.

## Hand back
Reply with: where the Workspace user id is kept per person, the stage → column map, the polling interval, and one recorded exchange of each of the five calls with
invented ids.

## What the Workspace does until this lands
Nothing changes: the five routes answer only a token that holds the new scopes, and no such token exists until the owner makes one.
