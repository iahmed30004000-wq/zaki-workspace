# Workspace door — v1

> «الباب»: how another Zaki system (System 7, first) sends **ideas** and **tasks** into Zaki Workspace.
> Machine to machine, no session, no cookie. Published contract: **a v1 field never changes meaning**.
> Inside `data` an *optional* field may be added; removing, renaming or retyping a field, or a new field
> in the envelope, is `v2` (`/api/v2/...`). This file is the original; copies in other repositories are never edited.
>
> Code: `src/app/api/v1/**` · `src/server/services/api-door.ts` · `src/server/services/api-door-work.ts` · `src/server/door/*` ·
> tests: `tests/db/api-door.test.ts`, `tests/db/api-door-work.test.ts`, `tests/api-door-*.test.ts`.

## 1. What it is, and what it is not

| | |
|---|---|
| Direction | **into** Workspace only. Workspace's own outbound, signed deliveries (`X-Zaki-Signature`) are a different channel and are not part of this contract. |
| Who may call | a holder of a **token** that the company's owner (or anybody holding «الربط والأتمتة», `integrations.manage`) made on the «الأتمتة» screen. |
| What it may do | `POST /api/v1/ideas`, `GET /api/v1/ideas`, `GET /api/v1/boards`, `POST /api/v1/tasks`, `GET /api/v1/tasks`, `GET /api/v1/tasks/{id}`. Nothing else: no reading of the company's own work, no people, no files, no chat. **Section 12 (2026-11-30) adds two things.** For every token holding `tasks.read`: the log and the changes of the tasks it could already read (event names, moments and columns; no person). For a token holding the system-only scopes of that section, and for no other: the cards of its space that are open to the whole space, a move, a comment, and the people numbers. No files, no chat, no description of somebody else's card, no price there either. |
| Where it writes | **one space** — the one chosen when the token was made. The sender never names the space. |
| Off by default | the company's feature switch `apiDoor` («باب الربط الخارجي») is **off** until the owner turns it on. Off: **every** `/api/v1` route answers `404 door.not_found` (for a valid token too). |
| Transport | HTTPS only (the production proxy terminates TLS). The token is a bearer secret: anybody who holds it holds the door. |

## 2. Privacy: no customer data crosses it

This follows the repository rule «no customer data crosses a contract».

- **Identifiers are opaque.** `externalRef` is the sender's own reference (an order id, a conversation id, a uuid) — letters, digits and `. _ : - /`, at most 128 characters, **no spaces, no `@`**, so a name or an e-mail cannot ride in it.
- **A field whose NAME says customer data is refused** with its own code, `422 door.customer_data_rejected`, **before anything else is looked at and before anything is stored**, at any depth of the body. A key is customer data when one of its words (split at camelCase, `_`, `-`, `.`) is one of: `name`, `fullName`, `firstName`, `lastName`, `phone`, `mobile`, `whatsapp`, `tel`, `address`, `street`, `city`, `email`, `customer`, `client`, `buyer`, `recipient`, `price`, `amount`, `total`, `cost`, `balance`, `iban`, `cod` … or when a one-word key contains `customer`, `phone`, `address`, `email`, `price`, … (`customername`). The answer lists the offending key paths and never their values.
- **The body is strict.** A field this contract does not declare is `422 door.validation_failed` — never ignored, never stored.
- **`title`, `description`, `externalRef` and `tags` are free text the SENDER is responsible for.** The door checks their shape, never their meaning: it does not read them for names or numbers. ⚠️ An `externalRef` of `0791234567` (a phone number is only digits) or a tag made of letters is accepted, and the **spaces-and-`@` rule above does not exclude it**. 🔧 Send opaque references only (an order id, a uuid, a conversation id), never a person's name, phone, address or e-mail in any of these four fields, and review what your system puts there. Nothing in the door can tell a reference from a phone number.
- **A NUL character (`U+0000`) in any text field is refused** (`422 door.validation_failed`), as is a `dueDate` outside the years 2000 to 2100.
- **Prices:** the door neither takes nor returns a price, an amount, a reward or a CRM value. A task made through it is a plain task (no reward, no assignee).
- **What a token can read back is only what that token sent**: its own ideas, its own tasks. Never another token's, a person's, or another company's — those answer `404`, identical to "does not exist". (A token holding `tasks.read.all` also reads the cards of its space that are open to the whole space: section 12. A token without it still reads back only its own tasks; since section 12 it may also read their log.)
- **What the answers never contain:** the author's name or id, the company id, the space id, the token id, any other person. (`source` is the token's own name, chosen by the owner.) Staff ids and names appear only in the answers of section 12 and only to a token holding the scope that section names for them; a customer never appears anywhere.

## 3. Authentication

```
Authorization: Bearer <token>
```

- A token looks like `zws_<12 hex>.<43 base64url>` (256 random bits). It is shown **once**, when the owner makes it. Workspace stores only a SHA-256 hash and compares in constant time; a lost token is replaced, never recovered.
- A token belongs to **one company**, holds **named permissions**, writes to **one space**, and acts **in the name of the person who made it** (that person appears as the author of what it sends, inside Workspace only).
- **Permissions** — a new token is read-only until the owner switches writes on:

| Permission | Allows |
|---|---|
| `ideas.write` | `POST /api/v1/ideas` (and, implied, reading the ideas this token sent) |
| `tasks.write` | `POST /api/v1/tasks` (and, implied, reading the tasks this token created) |
| `ideas.read` | `GET /api/v1/ideas` |
| `tasks.read` | `GET /api/v1/boards`, `GET /api/v1/tasks`, `GET /api/v1/tasks/{id}` (and, since section 12, `GET /api/v1/tasks/{id}/activity` and `GET /api/v1/tasks/changes` — for the same cards the token could already read, without any person in the answer) |
| `tasks.read.all` · `tasks.move` · `tasks.comment` · `people.stats.read` | section 12. **System-only**: given by «توكنات الأنظمة» to «الميديا باير»; the «الأتمتة» screen refuses them (`403`). `tasks.read.all` implies `tasks.read`. |

  A token with no permission can read nothing and write nothing. A missing permission is `403 door.forbidden`.
- **A token dies immediately** (`401 door.unauthorized`, the same answer as for an unknown token — the sender learns nothing about why) when:
  - it is **revoked** on the screen (one click, for good);
  - it **expires** (the owner picks 30 / 90 / 365 days, or "never"; the default is **no expiry**, see below);
  - the person who made it is **suspended or offboarded** — their tokens are revoked in the same commit, and reactivating the person does **not** bring them back;
  - the person who made it is no longer an ACTIVE member, was made an external partner, no longer holds «الربط والأتمتة», or is no longer in the token's space (all read from the database on every request).
- **A token survives a password reset of the person who made it.** A reset (or the person changing their own password, or «log out everywhere») ends their sign-in sessions, but a token is a separate credential and keeps working. It dies on **suspend / offboard**, on losing the «الربط والأتمتة» capability, or on losing the space, as listed above. ⚠️ If the account behind a token may have been compromised, resetting its password does not stop the token. 🔧 Revoke the token on the screen.
- **Default expiry: none.** A token made without choosing a period never expires. ⚠️ A token that lives forever is a secret that must never leak, for ever. 🔧 We recommend **90 days** (the screen preselects it) and a new token made before the old one runs out.
- **The owner can always kill a token.** The screen lists the tokens and revokes any of them **even while the switch `apiDoor` is off**; only making a new token needs the switch on.
- ⚠️ A token writes into the company from outside. 🔧 Make it from an account that stays at work, give it only the permissions it needs, set an expiry, and revoke it the moment it leaks.

## 4. Envelope

Success:

```json
{ "data": { "...": "..." } }
```

A list:

```json
{ "data": [ { "...": "..." } ], "nextCursor": "ckx…" }
```

`nextCursor` is `null` on the last page; pass it back as `?cursor=` (and `?limit=`, 1–100, default 50). Newest first.

Failure — **always** this shape, never a stack trace:

```json
{ "error": { "code": "door.validation_failed", "message": "The request body is not valid.", "details": [ { "path": "title", "message": "..." } ] } }
```

`code` is stable and machine-readable; `message` is a short English sentence for developers and may be reworded; `details` is present only where noted.
Every answer (success or failure) carries `X-Request-Id` (a uuid). Quote it when talking to the owner: it is in the server log and in the audit trail's `meta.requestId`.
Responses are `Cache-Control: no-store`.

## 5. Errors

| HTTP | `code` | When |
|---|---|---|
| 400 | `door.bad_json` | the body is not a JSON object |
| 400 | `door.idempotency_key_required` | a write without `Idempotency-Key` |
| 400 | `door.idempotency_key_invalid` | the key is not 8–128 characters of letters, digits and `. _ : -` |
| 401 | `door.unauthorized` | no / malformed / unknown / wrong / revoked / expired token, or the person it acts for is no longer allowed. Carries `WWW-Authenticate: Bearer`. |
| 403 | `door.forbidden` | the token lacks the permission, or the person it acts for may no longer add ideas / tasks (their section switches in Workspace). `message` says which. |
| 404 | `door.not_found` | the switch is off; the id is not a task this token created; or it does not exist (all identical) |
| 404 | `door.column_not_found` | (section 12) the `columnId` of a move is not a column of the card's board |
| 422 | `door.actor_not_allowed` | (section 12) `actorUserId` is not a person this token may act for (unknown, another company's, stopped, outside the space: all identical) |
| 404 | `door.board_not_found` | the `boardId` is not a board of the space this token writes to (another space's or another company's board is the same answer) |
| 409 | `door.idempotency_conflict` | the same `Idempotency-Key` was already used with a **different** body |
| 413 | `door.body_too_large` | the body is over 32 KiB |
| 415 | `door.unsupported_media_type` | `Content-Type` is not `application/json` |
| 422 | `door.validation_failed` | a bad value, or a field this contract does not declare. `details`: `[{ path, message }]` (one exception, section 12: a move stopped by a project's required fields carries `details`: `{ "missing": [ … ] }`) |
| 422 | `door.customer_data_rejected` | a field name says customer data (section 2). `details`: `{ "keys": ["customerPhone"] }` |
| 429 | `door.rate_limited` | over the limits below. Carries `Retry-After` (seconds). |
| 500 | `door.internal` | our fault; retry with the **same** `Idempotency-Key` (a move or a comment of section 12 may already be done: see 12.3) |
| 503 | `door.busy` | (section 12) too many writes of section 12 were waiting; **nothing was done**: retry with the same `Idempotency-Key` after `Retry-After` seconds |

## 6. Idempotency

Every `POST` **requires** `Idempotency-Key: <8–128 characters: letters, digits, . _ : ->`.

- The same key with the same body returns **the same answer** (same status, same `data`) and creates **nothing** — the answer carries `Idempotent-Replayed: true`. "Same body" means the same fields and values, in any order.
- The same key with a different body is `409 door.idempotency_conflict`; nothing is created.
- Two identical requests arriving at the same moment create one thing; both get its answer.
- A key is remembered for **48 hours**, then forgotten.
- A failed request (4xx, 5xx) stores nothing: retry it freely, with the same key. (Section 12's move and comment are the one exception to «stores nothing» for a `5xx` that comes after the work: see 12.3.)
- **The stored key always starts with the company**: `<organizationId>:<tokenId>:<kind>:<your key>`. One company's retry can never replace another's, and two tokens of one company never share keys. The thing, its audit row and the record of the answer are written in **one transaction**.
- Use a fresh key per logical operation (a uuid, or `s7:<your own id>`), and the same key for every retry of that operation.
- The two writes of section 12 (a move, a comment) are done by the app's own routes, so they keep the same promise in a different order: see 12.3.

## 7. Limits

| | |
|---|---|
| Requests per token | **60 per minute**, reads and writes together → `429` + `Retry-After` |
| Refused tokens per address | **20 per 10 minutes** → that address gets `429` for the rest of the window (a revoked token still looping counts). A request carrying a live token (well-formed, known, not revoked, not expired) is not refused for this and is not counted: a good sender is never locked out by somebody else behind the same address |
| Body | 32 KiB |
| `title` | idea 3–140 characters · task 1–280 |
| `text` of a comment | 1–2000 characters, after trimming (section 12) |
| writes of section 12 | at most **3** run at a time; the rest wait up to 15 s, then `503 door.busy` (nothing done) |
| `description` | idea ≤ 2000 · task ≤ 10 000 |
| `tags` | ≤ 10, each 1–32 letters / digits / `_` / `-` (Arabic allowed), repeats dropped |

## 8. Endpoints

### `POST /api/v1/ideas` — permission `ideas.write`

Request:

```json
{
  "title": "Offer a bundle for the first-order customers",
  "description": "Optional. Free text. No customer data.",
  "tags": ["offers", "q4"],
  "externalRef": "s7:idea/42"
}
```

`title` required. Everything else optional. **No other field is accepted.**

`201`:

```json
{
  "data": {
    "id": "ckx9…",
    "title": "Offer a bundle for the first-order customers",
    "description": "Optional. Free text. No customer data.",
    "status": "NEW",
    "tags": ["offers", "q4"],
    "externalRef": "s7:idea/42",
    "source": "System 7 - production",
    "createdAt": "2026-11-03T10:00:00.000Z",
    "updatedAt": "2026-11-03T10:00:00.000Z"
  }
}
```

The idea appears in the token's space, written in the name of the person who made the token, marked with its source. `status` is the idea's **current** status, moved along by the team: `NEW → UNDER_REVIEW → PLANNING → LAUNCHED`, or `REJECTED`.

### `GET /api/v1/ideas?limit=&cursor=` — permission `ideas.read` (or `ideas.write`)

The ideas **this token** sent, newest first: `{ "data": [ <idea> ], "nextCursor": … }`.

### `GET /api/v1/boards` — permission `tasks.read` (or `tasks.write`)

The boards a task may be sent to: the open boards of the token's space that the person the token acts for sees (a team's project only if they are in the team).

```json
{ "data": [ { "id": "ckb1…", "name": "Board", "project": "Weekly reports" } ] }
```

### `POST /api/v1/tasks` — permission `tasks.write`

Request:

```json
{
  "title": "Prepare the weekly report",
  "description": "Optional.",
  "boardId": "ckb1…",
  "priority": "HIGH",
  "dueDate": "2026-11-20",
  "externalRef": "s7:task/9"
}
```

`title` and `boardId` required. `priority`: `URGENT | HIGH | NORMAL | LOW | NONE` (default `NORMAL`). `dueDate`: `YYYY-MM-DD` (noon in the company's time zone) or a full ISO instant with an offset, in the years **2000 to 2100** (outside it: `422`). **No assignee, space, project, column or reward is accepted**: the token decides the space; the task lands in the **first column** of the named board, unassigned. Find the `boardId` with `GET /api/v1/boards`.

`201`:

```json
{
  "data": {
    "id": "ckt1…",
    "number": 128,
    "title": "Prepare the weekly report",
    "description": "Optional.",
    "boardId": "ckb1…",
    "status": "open",
    "column": { "id": "ckc1…", "name": "To do" },
    "priority": "HIGH",
    "dueDate": "2026-11-20T10:00:00.000Z",
    "finishedAt": null,
    "externalRef": "s7:task/9",
    "createdAt": "2026-11-03T10:00:00.000Z",
    "updatedAt": "2026-11-03T10:00:00.000Z"
  }
}
```

The task is made by the same `createTask` rules as any task of the app (numbering, the project chain, teams, the section switches of the person the token acts for).

### `GET /api/v1/tasks/{id}` — permission `tasks.read` (or `tasks.write`)

The status of a task **this token created**: the same `data` as above. `status` is `open`, or `done` when the task sits in a finished column (`finishedAt` then says when). Any other id is `404 door.not_found`.

### `GET /api/v1/tasks?limit=&cursor=` — permission `tasks.read` (or `tasks.write`)

The tasks this token created, newest first.

## 9. Examples

```bash
curl -sS -X POST "$WORKSPACE/api/v1/ideas" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Idempotency-Key: s7-idea-42-v1" \
  -H "Content-Type: application/json" \
  -d '{"title":"Offer a bundle for the first-order customers","tags":["offers"],"externalRef":"s7:idea/42"}'
```

The same command sent again (a retry) returns the same `201` body with `Idempotent-Replayed: true` and creates nothing.

```bash
curl -sS "$WORKSPACE/api/v1/tasks/$TASK_ID" -H "Authorization: Bearer $TOKEN"
```

A refused customer field:

```
POST /api/v1/ideas   {"title":"Call back","customerPhone":"..."}
422 {"error":{"code":"door.customer_data_rejected","message":"The payload names customer data. The door takes opaque identifiers only.","details":{"keys":["customerPhone"]}}}
```

## 10. What Workspace records

- The token's creation and revocation (who, when, why: `manual`, `person_suspended`, `person_offboarded`), shown on the owner's screen with the last use.
- One audit row per idea / task made through the door (`door.idea.created`, `door.task.created`): the person it acted for, the token, the sender's `externalRef`, the request id. **Never the title or the description.**
- `door.refused` lines in the server log (the reason, never the token) for refused tokens.
- One audit row per move made through the door (`door.task.moved`, section 12): the person it was done as, the token, the two columns, the request id. **Never the title.**
- One audit row per comment written through the door (`door.task.commented`, section 12): the person it was written as, the token, the comment's id, the request id. **Never its text.**

## 11. Changing this contract

`v1` is frozen: nothing above changes meaning. Section 12 is an addition: two more read routes for `tasks.read` over the tasks a token could already read (no person in them), and everything else behind NEW scopes that no existing token holds. Every call a sender made before answers exactly as it did. A new optional field inside `data` is allowed and a sender must ignore fields it does not know. Anything else — removing, renaming or retyping a field, a new field at the envelope level, a new required request field — is `v2`.

## 12. The work extension — «الميديا باير» (2026-11-30)

The owner's request: a person's task on the media buyer **is** its Workspace card (one id, both ways); the card's log and the people numbers come from Workspace, never from a second copy. The other side — what the media buyer changes, in order — is `docs/restructure/ordered-prompts/zaki-mediabuyer-W2.md`.

### 12.1 The four scopes

| Scope | Allows |
|---|---|
| `tasks.read.all` | reading **the cards of the token's space that are open to the whole space** (`GET /api/v1/tasks/{id}`, `GET /api/v1/boards/{id}/tasks`), with the ids of the people who hold them, and the name of who did each line of the log. Implies `tasks.read`. |
| `tasks.move` | `POST /api/v1/tasks/{id}/move` |
| `tasks.comment` | `POST /api/v1/tasks/{id}/comments` (added the same day, after the first three) |
| `people.stats.read` | `GET /api/v1/people/stats` |

- **System-only.** They exist on the owner's page «الإعدادات ← توكنات الأنظمة» for the system «الميديا باير» and nowhere else: a token is made on the site, by the owner, never from a server variable. The «الأتمتة» screen answers `403` (`door.err.system_only`) for them.
- **The OWNER rank's.** They are read on every request against the rank of the person who made the token: if that person is no longer of the OWNER rank, the token keeps working as a plain v1 token and these scopes answer `403 door.forbidden` until they are an owner again.
- ⚠️ **A token keeps the scopes it was born with.** One made for «الميديا باير» before 2026-11-30 holds two (`tasks.write`, `tasks.read`); one made after the first three scopes and before `tasks.comment` holds five, and answers `403 door.forbidden` on the comment route. 🔧 The owner makes a new token on «توكنات الأنظمة» and revokes the old one.

### 12.2 Which cards a token may see, and what of them

Its own (as always), and with `tasks.read.all`: a card of **the token's space** whose visibility is «الكل» (`SPACE`) and that the token's identity sees by the app's own rule (a team's project only when it is in the team).

Never, whoever made the token and whatever they can read in the app:

- a card of **another space** — the owner's private space included;
- a card «المعنيين بس» (`PARTICIPANTS`) that the token did not create itself;
- another company's card.

All three answer `404`, identical to a card that does not exist, on every route of this section (`door.not_found`; `door.board_not_found` when a board was named). Silent oversight does not travel through a token.

**What of a card leaves.** The fields of the task `data` of section 8, with two rules:

- **`description` is `null` for every card the token did not create itself.** A person writes anything there, and «اعمل منها مهمة» writes the chat message, its author and its link there. A token gets back the description of its own cards only. ⚠️ That is the description as it is **now**: if a person edits it inside Workspace, the token that created the card reads the edit (as v1 always did). 🔧 Nobody else's token does.
- ⚠️ **The title does leave**, and a card made from a chat message is titled with the message's first line. 🔧 It is the same title everybody in the space reads on the board; a card that must not be read by the media buyer is made «المعنيين بس», or kept in another space.
- An archived card is still read by its id and still appears in the changes; only the board list leaves it out.

### 12.3 Endpoints

| Method and path | Scope | What |
|---|---|---|
| `GET /api/v1/tasks/{id}` | `tasks.read` | (v1) now also any card of 12.2 for a token holding `tasks.read.all` |
| `GET /api/v1/boards/{id}/tasks?limit=&cursor=` | `tasks.read.all` | the cards of one board of the token's space that are not archived (finished ones included), newest first |
| `POST /api/v1/tasks/{id}/move` | `tasks.move` | move a card to a column of its board |
| `POST /api/v1/tasks/{id}/comments` | `tasks.comment` | write a short comment on a card |
| `GET /api/v1/tasks/{id}/activity?limit=&cursor=` | `tasks.read` | the card's «سجل النشاط», newest first |
| `GET /api/v1/tasks/changes?since=&limit=` | `tasks.read` | what changed on the cards the token may read, oldest first |
| `GET /api/v1/people/stats?from=&to=` | `people.stats.read` | the people numbers of «لوحة المالك» |

**`assigneeIds`** — an optional field of the task `data`, present only for a token holding `tasks.read.all` and only in the answers of this section (`GET /api/v1/tasks/{id}`, the board list, the move, the changes; not in `POST /api/v1/tasks` nor `GET /api/v1/tasks`): the opaque Workspace ids of the people who hold the card, the main one first. They are the ids `GET /api/v1/people/stats` returns.

A `cursor` is only ever one this same route returned for this same list; anything else is `422 door.validation_failed`. So is a cursor whose card was archived, made private or deleted between two pages: start the list again.

#### `POST /api/v1/tasks/{id}/move`

```json
{ "columnId": "ckc2…", "position": 0, "actorUserId": "cku7…" }
```

`columnId` required: a column of the card's own board (else `404 door.column_not_found`). `position` optional: the 0-based place in that column, 0 to 10000 (absent, or past the end: the end). `actorUserId` optional: the Workspace id of the person who moved the card on the sender's side. **No other field is accepted.** `Idempotency-Key` is required, as for every `POST`.

- **Who the move is done as.** `actorUserId` absent: the token's own identity (its 🤖 account, else the person who made it). Present: that person — who must be an active person of the company and reach the token's space; anything else is `422 door.actor_not_allowed` (one answer, whatever the reason). The door **never falls back silently** to another name: a sender that has no Workspace id for a person leaves the field out.
- **Whether that person may move the card is decided by the app, not by the door.** The request is handed to the app's own move route as that person, and its verdict is the answer: `403 door.forbidden` when they may not (the section switch «يضيف ويعدّل», a partner of the space, an account that still owes its first sign-in steps; `message` names the app's reason key); `404 door.not_found` when the card does not exist for them (a project of a team they are not in); `422 door.validation_failed` when the project's required fields are not filled for a finished card (`details`: `{ "missing": [ "<the field's label>", … ] }`). In every such case nothing moves.
- **What it writes** is what a drag writes: one `task.moved` line of «سجل النشاط» under that person (none when the card is already in that column), `finishedAt` set when the card enters a finished column and cleared when it leaves one, the project's automatic rules, the owner's n8n event. Plus one audit row `door.task.moved` per key (the token, the person, the two columns, the request id; never the title).
- `200` with the task `data` as it is after the move. The same key and body again: the same answer, `Idempotent-Replayed: true`, nothing moved twice. Two identical requests arriving at the same moment are served one after the other: one move, one answer for both.
- ⚠️ The answer of a move is recorded **after** the app's route committed the move (with its audit row, in one transaction). If that recording fails the sender gets a `5xx` and its retry does the move again: nothing is written when the card is still in that column, but a card somebody dragged elsewhere in between is moved back. 🔧 Retry a `5xx` at once, with the same key; read the card first when the retry is late.
- ⚠️ A token holding `tasks.move` can move a card in the name of **any** person of its space, whatever «باسم مين» the token itself has. 🔧 Only the owner can make such a token and it holds the scope only while its maker is an owner; the app's rules still judge every move as the person named; every move the door answered `200` for is in the audit log with the token (a move whose answer could not be recorded, the `5xx` above, has its line in «سجل النشاط» and gets its audit row from the retry).

#### `POST /api/v1/tasks/{id}/comments`

```json
{ "text": "خلصت تجهيز الحملة", "actorUserId": "cku7…" }
```

`text` required: 1 to 2000 characters after trimming (a short note, not a document). `actorUserId` optional, exactly as for a move. **No other field is accepted.** `Idempotency-Key` is required.

- **Which cards:** a card the token may read (12.2) — its own, or one of its space that is open to the whole space. Anything else is `404 door.not_found` and nothing is written.
- **Who it is written as, and who decides:** the same two rules as the move. `actorUserId` absent: the token's own identity (its 🤖 account, else its maker). Present: that person, or `422 door.actor_not_allowed`; never a silent fallback. The request is then handed to the app's own comment route as that person: `403 door.forbidden` when they may not write on the card (the section switch «يضيف ويعدّل», a partner of the space, an account that still owes its first sign-in steps), `404` when the card does not exist for them.
- **What it writes** is what a comment written in the app writes: the comment under that person's name, one `task.commented` line of «سجل النشاط», the notice to the card's people, the owner's n8n event. Plus one audit row `door.task.commented` per key (the token, the person, the comment's id; never its text).
- `201`:

```json
{ "data": { "id": "ckm1…", "taskId": "ckt1…", "at": "2026-11-30T10:00:00.000Z" } }
```

  **The answer carries no text**, and no route of the door returns a comment's text: the log and the changes say that a comment was written, when and (for a token that may see people) by whom.
- The same key and body again: the same answer, `Idempotent-Replayed: true`, **one** comment. Two identical requests at the same moment: one comment, one answer for both. The same key with another text: `409`.
- ⚠️ As for a move, the answer is recorded after the app's route committed the comment. If that recording fails the sender gets a `5xx` with the comment written, and a retry writes it **again**. 🔧 It is the one case where a duplicate is possible, and it needs a failure of the database between two writes. A sender that cannot accept it looks for its `task.commented` line in the card's log before retrying a `5xx`. (A burst of requests is **not** such a case: they wait their turn, at most 3 at a time, and a request that cannot get a turn within 15 s is answered `503 door.busy` before anything was done. The turn-taking, like the door's rate limits, lives in the app's one process: with a second container, two identical requests at the same moment could each write a comment, while the answer kept for the key stays one.)
- **`text` is free text the SENDER is responsible for**, like the four free-text fields of section 2: the door checks its shape, never its meaning. ⚠️ A customer's name or number typed into a comment is stored like any comment. 🔧 Send the person's own words about the work; never a customer's name, phone or address.

#### `GET /api/v1/tasks/{id}/activity`

```json
{ "data": [ { "id": "cka1…", "taskId": "ckt1…", "event": "task.moved", "at": "2026-11-30T10:00:00.000Z",
              "actor": { "id": "cku7…", "name": "…" },
              "from": { "id": "ckc1…", "name": "To do" }, "to": { "id": "ckc2…", "name": "Done" } } ],
  "nextCursor": null }
```

- `event` is the name the app records: `task.created`, `task.moved`, `task.completed`, `task.reopened`, `task.updated`, `task.commented`, `task.assign_requested`, `task.assign_returned`, `task.visibility_changed`, … A sender must ignore the names it does not know.
- `from` / `to`: both for `task.moved`; **`to` alone for `task.completed` and `task.reopened`** (the tick box moves the card into or out of the finished column and records only where it went); `null` for every other event. A column's `name` is `null` when the column was deleted since.
- `actor` is who did it — **only for a token holding `tasks.read.all`; `null` for any other token**.
- The text of a comment, the old and new values of an edit and every other detail of a line never leave Workspace.

#### `GET /api/v1/tasks/changes`

The same lines for **every** card the token may read, oldest first, each with `task`: the card as it is **now**. This is how a change made inside Workspace reaches the sender (there is no outbound webhook in this version).

- **Apply `task` (its `column`, `status`, `finishedAt`) for every line, whatever its `event`.** A card is finished by a drag (`task.moved`) or by the tick box (`task.completed`); it is reopened by either. `task` is the truth in all cases.
- First call: `?since=<ISO instant with an offset>`, URL-encoded (a `+` must be `%2B`), in the years 2000 to 2100. `since` is **inclusive**.
- A full page returns `nextCursor`; pass it back as `?cursor=` (without `since`) until it is `null`.
- Then ask again with `?since=` **one minute before** the `at` of the last change you hold, and drop the ids you already have. Delivery is at least once and `id` is unique; the overlap is part of the rule, because a line is stamped when its change begins and can be committed a moment after a later one.
- A card that stops being readable (made «المعنيين بس», moved to another space, deleted) stops appearing; its past lines are not sent.

#### `GET /api/v1/people/stats`

```json
{ "data": { "window": { "from": "2026-11-17", "to": "2026-11-30", "timeZone": "Asia/Damascus" },
            "people": [ { "id": "cku7…", "name": "…", "completed": 12, "open": 4, "overdue": 1,
                          "completedOnTimePercent": 83, "link": "https://…/owner/people/cku7…" } ] } }
```

`from` and `to` are two days of the company's calendar (`YYYY-MM-DD`), together, a window of at most 92 days; neither: the last 14 days. A `to` after today is cut at today (`window` says what was used).

- **The numbers are the owner board's, computed by the board's own code** as the person who made the token (whatever «باسم مين» the token has), with the board's definitions: `completed` — finished in the window and credited to the person; `open` — not finished and not archived, now; `overdue` — open and past the due day, now; `completedOnTimePercent` — finished on or before the due day ÷ finished that had a due day, `null` (never `0`) when none had one.
- The people are the ones the board lists for that person: the company's staff (never an external partner), and somebody stopped or offboarded who still has numbers in the window. A maker with no people table, the feature «لوحة المالك» switched off, or a maker whose own company is not the token's, is `404 door.not_found`.
- `link` is the person's page of «لوحة المالك»; it opens only for somebody who may read it, after signing in.
- Counts only: no task title, no message, no price, no customer.
- ⚠️ The numbers are the company's, as the board counts them: a person's cards in **every** space count, the ones this token could never read included (a card of a private space is one more in its holder's `open`, and nothing else of it is told). 🔧 That is what makes them equal to «لوحة المالك»; a token that must not learn them is simply not given `people.stats.read`.
