# DEPLOY LOG — what is merged and waiting for the owner's deploy

The orchestrator keeps this file on `main` and tells the owner, in Arabic, what is waiting; the owner deploys. One table row
per merged PR, newest at the bottom; one «Deploy:» line per merged batch, with the commit of `main` to deploy. Only the
orchestrator edits this file (so it never conflicts).

⚠️ A merge is not a deploy. Seen on 2026-11-30: Coolify builds this app from Git (`main`, HEAD) on the server and only on a
manual «Redeploy»; the webhook secrets of `image.yml` are not set, so the published image (`:main`, `sha-<7 characters>`) is
not what runs. A merge that touches `android/**` publishes the phone app's release by itself (`android.yml`).
🔧 A deploy is a «Redeploy» in Coolify on the owner's word. After each one: the health check, a sign-in and one sent message on
`workspace.zakiai.io`, as `AGENTS.md` step 6 says. «Redeploy» builds whatever `main` is at that minute: the «Deployed?» cell
says which commit Coolify actually built.

The container runs `prisma migrate deploy` when it starts, so a row marked **migration** applies it. Migrations are additive
only (`scripts/lint-migrations.mjs`).

Rollback point before this log started: `456bba9b` (`main` after #394).

## Batch 0 — the patch that came before the board (no migration)

| PR | main at merge | What the owner can now see or do | Migration | Deployed? |
|---|---|---|---|---|
| #395 | `e04bee25` | لوحة معلومات المحادثة: تبويب «الموسيقى» وتبويب «الصور المتحركة» بيطلعوا بس لما يكون فيهم إشي، وتبويب «الصوتيات» صار للتسجيلات الصوتية لحالها. ومربعات الصور المتحركة صارت تبيّن على الكمبيوتر (كانت تطلع فاضية) | no | ✅ 2026-11-30 09:27 UTC — Coolify built `e04bee2` in 4m 11s |

Deploy: `e04bee25` (batch 0, no migration) — deployed 2026-11-30 09:27 UTC on the owner's word. Checked from outside: the live
stylesheet carries this batch's rules, `/api/health` answers `ok` (app, database, realtime), the sign-in page opens.
⚠️ Not checked: a sign-in and a sent message (they need the owner's own account). 🔧 The owner opens a conversation that has a
song or a GIF and looks at its info panel. Way back: revert the merge of #395 and «Redeploy»; nothing was migrated.

## Batch 1 — wave 1 of the board (no migration)

| PR | main at merge | What the owner can now see or do | Migration | Deployed? |
|---|---|---|---|---|
| #397 | `d4e3c041` | «إعداداتي» ← «حسابي»: لما حدا يغيّر كلمة مروره وتكون الجديدة بلا حرف إنجليزي أو بلا رقم، بتطلعله جملة عربية بتقول شو الناقص، بدل رسالة «حدث خطأ» العامة | no | ⏳ waiting for the owner's «Redeploy» |
| #398 | `60765dad` | «إعداداتي» ← «حسابي»: الشخص صار يقدر يشيل مسمّاه الوظيفي لحاله: بيفضّي الخانة وبيحفظ، فبيروح المسمّى (قبل كان يضل زي ما هو) | no | ⏳ waiting for the owner's «Redeploy» |

Deploy: `60765dad` (batch 1: #397 + #398, no migration; a later `main` that adds only documents is the same build) —
waiting for the owner's «Redeploy» in Coolify. CI was green on both
PRs before each merge. After it: `/api/health` answers `ok`, a sign-in, one sent message, then the two checks of this batch:
empty the job title in «إعداداتي» → «حسابي», save, and it stays empty after a reload; change the password to one with no
digit and read the Arabic sentence.
⚠️ A too-short new password is stopped by the browser's own bubble before it reaches the server, so the «8 خانات» sentence
does not show on the site. 🔧 Test the sentence with a password of 8 letters and no digit; the short case is a noted row on
the board. Way back: revert the merges of #398 and #397 and «Redeploy»; nothing was migrated.

## Batch 2 — the media buyer's door (no migration)

| PR | main at merge | What the owner can now see or do | Migration | Deployed? |
|---|---|---|---|---|
| #400 | `a0391122` | «الإعدادات ← توكنات الأنظمة»: مفتاح «الميديا باير» الجديد صار بصلاحيات أكثر: بيقرأ بطاقات مساحته المفتوحة للكل، وبينقل البطاقة باسم الشخص اللي نقلها (وبتبيّن النقلة بسجل نشاط البطاقة باسمه)، وبيقرأ سجل البطاقة وأرقام الأشخاص من لوحة المالك. وتحت الصلاحيات بيطلع تنبيه بيشرح شو بيقدر يعمل المفتاح | no | ⏳ waiting for the owner's «Redeploy» |

Deploy: `a0391122` (batch 2: #400, no migration; batch 1 — #397 + #398 — is inside it if it was not deployed yet; a later `main`
that adds only documents is the same build) — waiting for the owner's «Redeploy» in Coolify. CI was green on the PR's last
commit before the merge. After it: `/api/health` answers `ok`, a sign-in, one sent message, then on «الإعدادات ← توكنات
الأنظمة» (under «لوحة التحكم ← إعدادات الشركة» when the panel's switch is on) pick «الميديا باير»: five scopes and the ⚠️ line
under them.
⚠️ Nothing the media buyer does today changes, and it gains nothing of the above, until it holds a NEW token: the one it has
keeps its two scopes. 🔧 The owner makes a
new token there (same space), pastes it into the media buyer's settings and revokes the old one; the media buyer's session
then follows `docs/restructure/ordered-prompts/zaki-mediabuyer-W2.md`.
⚠️ The new token lets that system move a card in the name of any person of its space, read the titles of the space's cards
that are open to the whole space (and who holds them), and read the people numbers of the whole company. 🔧 The app's own
rules judge every move; a card of another space or one «المعنيين بس» that the system did not create itself stays invisible;
every move the door answered is in the audit log with the token; and revoking the token stops it at once. Way back: revoke the token; or revert the merge of #400 and «Redeploy» —
nothing was migrated.

## Batch 3 — a comment through the door (no migration)

| PR | main at merge | What the owner can now see or do | Migration | Deployed? |
|---|---|---|---|---|
| #402 | `c7a9b81d` | «الإعدادات ← توكنات الأنظمة»: مفتاح «الميديا باير» الجديد صار فيه صلاحية سادسة: يكتب تعليق قصير على البطاقة باسم الشخص اللي كتبه (وبيطلع التعليق على البطاقة باسمه، وإشعاره بيوصل لأصحابها متل أي تعليق). وطلبات الكتابة من الباب (نقل وتعليق) صارت بتنتظر دورها بدل ما تجمّد التطبيق إذا انبعتت كتير مع بعض | no | ⏳ waiting for the owner's «Redeploy» |

Deploy: `c7a9b81d` (batch 3: #402, no migration; batches 1 and 2 — #397, #398, #400 — are inside it if they were not deployed yet; a later `main`
that adds only documents is the same build) — waiting for the owner's «Redeploy» in Coolify. Checked from outside right after the merge:
`POST /api/v1/tasks/x/comments` with no token still answered `404` (the route is not on the live app yet; a deployed one answers `401`),
`/api/health` answered `ok`. CI was green on the PR's last commit before the merge. After the «Redeploy»: `/api/health` answers `ok`, that same
call answers `401`, a sign-in, one sent message, then on «الإعدادات ← توكنات الأنظمة» (under «لوحة التحكم ← إعدادات الشركة» when the
panel's switch is on) pick «الميديا باير»: six scopes and the ⚠️ line under them.
⚠️ A token made before this batch does not hold the new scope: the comment route answers `403` to it. 🔧 The owner makes ONE new token there
(same space) that holds all six, pastes it into the media buyer's settings and revokes the old one; the media buyer's session then follows
step 3b of `docs/restructure/ordered-prompts/zaki-mediabuyer-W2.md`.
⚠️ The new token lets that system write a comment on a card in the name of any person of its space (the app's own rules judge each one; a card of
another space, or one «المعنيين بس» that the system did not create, stays invisible). 🔧 Every comment is in the audit log with the token (never its
text), and revoking the token stops it at once. Way back: revoke the token; or revert the merge of #402 and «Redeploy»: nothing was migrated.
