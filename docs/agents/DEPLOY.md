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
