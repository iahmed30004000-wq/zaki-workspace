# DEPLOY LOG — what is merged and waiting for the owner's deploy

The orchestrator keeps this file on `main` and tells the owner, in Arabic, what is waiting; the owner deploys. One table row
per merged PR, newest at the bottom; one «Deploy:» line per merged batch, with the commit of `main` and its image tag. Only
the orchestrator edits this file (so it never conflicts).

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
