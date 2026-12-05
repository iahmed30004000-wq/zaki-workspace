# Command door — v1

> «مركز القيادة»: how **Zaki Command**, a standalone system above the Zaki systems, reads the task load of Zaki Workspace per role and — only after the owner approved a
> decision there — creates a task for a role. Machine to machine, no session, no cookie. **Two endpoints:**
> `GET /api/v1/command/snapshot` and `POST /api/v1/command/orders`.
>
> This is a NEW file. `workspace-door.v1.md` and `workspace-door.v2.md` are not touched: every route of theirs answers exactly as before. The two endpoints use the door's
> envelope, its token (`zws_…`), its error shape, `X-Request-Id`, `Cache-Control: no-store`, its switch `apiDoor` («باب الربط الخارجي» off = 404 for every token) and its
> 60-a-minute limit per token. Published contract: **a v1 field never changes meaning**; inside `data` an optional field may be added, anything else is `v2`.
>
> Code: `src/app/api/v1/command/**` · `src/server/services/command-door.ts` · `src/server/door/command-payload.ts` · tests: `tests/command-payload.test.ts`, `tests/db/command-door.test.ts`.

## 1. The token and who it acts as

Made by the **owner** on «الإعدادات ← توكنات الأنظمة», system «مركز القيادة»: fixed name, fixed scopes, **90 days** by default, shown once, stored as a SHA-256 hash
(the door's usual token: `ApiToken`). The page asks for an account in «باسم مين»: the token **must** act as a 🤖 account (an agent account of the company, in the token's
space) — **«مركز القيادة 🤖»**. A token for this system with no agent account is refused (`door.err.system_agent`), so nothing is ever written in the owner's name or any
person's. The account is made like any agent account, on the People screen («حساب وكيل»), and added to the one space Command works in.

| Scope | Allows |
|---|---|
| `command.read` | `GET /api/v1/command/snapshot` |
| `command.write` | `POST /api/v1/command/orders` |

Both are **system-only** (refused on «الأتمتة»), do not imply each other and imply no v1 scope. A token dies at once, with `401 door.unauthorized` and no hint why, when it is
revoked or expired, when its maker is no longer the owner-rank person holding «الربط والأتمتة», or when its 🤖 account is stopped or no longer in the space. Revoke it on the same page.

## 2. What it can see: counts, in one space, nothing private

- **One space**: the token's own. Never another space — the owner's private space included — even one the 🤖 account is also in.
- **Only cards open to the whole space** (`visibility = SPACE`), and only those the 🤖 account may read by the app's own rule (`taskVisibleWhere`: a team's work only if the account
  is in the team). A card «المعنيين بس» is never counted, whoever made the token: silent oversight never travels through a token.
- **Numbers only**: no person, no title, no description, no comment, no price. A role is a name and a count.
- ⚠️ With the company switch «كل واحد بيشوف مهامه بس» (`assignedTasksOnly`) on, the 🤖 account sees only the tasks it holds, so the snapshot is nearly empty.
  🔧 Leave the switch off for the space Command works in, or accept the thin numbers: the door never widens what the app lets the account see.

## 3. `GET /api/v1/command/snapshot?from=YYYY-MM-DD&to=YYYY-MM-DD`

`from` and `to` go together (or neither: the last 14 days); a range is two real days in order, at most one year; a `to` in the future is cut at today.
Anything else is `422 door.validation_failed`.

```json
{
  "system": "workspace",
  "version": "v1",
  "generated_at": "2026-12-04T20:05:54.391Z",
  "range": { "from": "2026-11-21", "to": "2026-12-04" },
  "data": {
    "tasks": {
      "open_by_role": [ { "role": "unclassified", "count": 1 }, { "role": "الدعم", "count": 1 }, { "role": "الميديا باير", "count": 2 } ],
      "overdue":      [ { "role": "unclassified", "count": 0 }, { "role": "الدعم", "count": 0 }, { "role": "الميديا باير", "count": 1 } ],
      "done_7d": 1
    }
  }
}
```

- **role** — Workspace has no role entity yet (see «what is missing»): **a role is a department of the company**, by its name. A card counts for the department of its project when
  the project has one; else for the first department of the person who holds it; else for `unclassified`. Every department is listed (zero included), so Command learns the exact
  names it may use in an order; `unclassified` is listed only when it holds something. Sorted by name.
- **open_by_role** — cards not finished and not archived, created by the end of `to`.
- **overdue** — of those, the ones whose due day has passed by the company's clock (the same line as «متأخرة» everywhere: `overdueDueFilter`, company time zone).
- **done_7d** — cards finished in the 7 days up to the end of `to` (up to now when `to` is today).
- `from` is validated and echoed; it changes no number of v1. (`to` is the day the numbers are read as of: state is live, so a past `to` hides the cards born after it and shows
  today's status of the rest.)

## 4. `POST /api/v1/command/orders`

```
POST /api/v1/command/orders
Authorization: Bearer <token>
Content-Type: application/json
```

```json
{
  "type": "workspace.create_task",
  "idempotency_key": "cmd-2026-12-04-0001",
  "role": "الميديا باير",
  "title_ar": "راجع حملة الأسبوع",
  "details_ar": "القرار وافق عليه المالك",
  "due_at": "2026-12-20"
}
```

| Field | Rule |
|---|---|
| `type` | required, **exactly** `workspace.create_task`. Any other value, or none: `422 door.command.unsupported_type` with `details: { "supported": ["workspace.create_task"] }`, nothing written |
| `idempotency_key` | required, 8–128 characters: letters, digits, `. _ : -` |
| `role` | required, the name of a department of the company (from `open_by_role`). Unknown: `422 door.command.unknown_role` |
| `title_ar` | required, 1–280 characters |
| `details_ar` | optional, up to 10 000 characters, or `null` |
| `due_at` | optional: `YYYY-MM-DD` (the whole day, company zone) or an ISO instant with an offset, year 2000–2100; `null` = no due date; absent = the company's default (today) |

**No other field is accepted** (`422 door.validation_failed`). A field whose **name** says customer data (name, phone, address, e-mail, customer, price …) is `422 door.customer_data_rejected`
with its path; so is a phone number or any run of seven digits in `title_ar` or `details_ar` (paths only, never the value). A NUL character is refused.

**What it does.** Creates ONE task **as the 🤖 account** (through `createTaskInTx`, the chain every way of making a task passes: the section grid's «يضيف ويعدّل», the team rule) in the
token's space: in the **role's own project** of that space when it has one the account sees, else in the space's «مهام فورية» board. The task is visible to the whole space, **has no
assignee** (a role is not a person, and the rank rule decides who may give work to whom), and the first line of its description is `الدور: <role>`. The creator on the card and in
«سجل النشاط» is the 🤖 account. One audit row (`door.command.order`) names the token, the type and the role — never the title or the details.

`201`:

```json
{ "data": { "type": "workspace.create_task", "idempotency_key": "cmd-2026-12-04-0001", "task_id": "ckm1…", "number": 412, "role": "الميديا باير", "created_at": "2026-12-04T20:06:10.000Z" } }
```

### Idempotency

The key is in the body. A **repeat of the same order** (same key, same body) returns the **first result** byte for byte with `Idempotent-Replayed: true` and writes nothing; two
identical orders at the same moment write one task. The **same key with another body** is `409 door.idempotency_conflict` — never a second task and never a silent answer of the first.
The stored key starts with the company, then the token: `<organizationId>:<tokenId>:command.order:<your key>`. The task, its audit row and the record of the answer are written in
**one transaction**. A key is kept 48 hours.

### Limits

Apart from the door's 60 requests a minute per token (`429 door.rate_limited` + `Retry-After`): **10 orders a minute** and **200 orders in 24 hours** per token. The daily cap is counted from
the records of the answers, so a restart does not forget it.

## 5. Errors

All in the door's envelope `{ "error": { "code", "message", "details"? } }`.

| Status | `code` | When |
|---|---|---|
| 401 | `door.unauthorized` | no, unknown, revoked, expired token; its maker or its 🤖 account no longer allowed |
| 403 | `door.forbidden` | the token does not hold the scope |
| 404 | `door.not_found` | the switch «باب الربط الخارجي» is off |
| 409 | `door.idempotency_conflict` | the key was used with another body |
| 413/415/400 | the door's | body too large / not JSON |
| 422 | `door.command.unsupported_type` | `type` is not `workspace.create_task` |
| 422 | `door.command.unknown_role` | `role` is no department of the company |
| 422 | `door.customer_data_rejected` | a customer-data field name, or a phone number in a text |
| 422 | `door.validation_failed` | anything else wrong in the body or the query |
| 429 | `door.rate_limited` | over a limit above |

## 6. What is missing in the data model

1. **There is no role.** A department stands in for it. ⚠️ A department has no machine key, so a rename in the app changes the string Command must send, and a person in several departments counts for their first.
   🔧 Next step (a separate PR, with the owner's wording): a `roleKey` on `Department` (nullable, unique per company) shown and edited on the departments screen; v1 keeps accepting the name.
2. **A role has no person.** The order creates an unassigned task. ⚠️ Nobody is told by name. 🔧 A role → lead/assignee mapping (and the rank rule for a bot giving work upward) needs the owner's decision.
3. **One space per token.** The snapshot is the load of the token's space, not the company. 🔧 A later version may take a list of spaces the owner lists on the token.
4. **The 🤖 account is made by hand** on the People screen, then picked in «باسم مين»; there is no one-click «make the bot» for this system yet.
