# DEPLOY LOG — what is merged and waiting for the owner's deploy

The owner reads this file on `main` and deploys each new «Deploy:» line. One table row per merged PR, newest at the bottom;
one «Deploy:» line per merged batch, with the commit of `main` to deploy. Only the orchestrator edits this file (so it never
conflicts).

⚠️ A merge deploys nothing by itself: `image.yml` builds and publishes the image of `main`, and Coolify runs what the owner
points it at (`AGENTS.md`, «Deployment»). 🔧 After each deploy: the health check, a sign-in and one sent message on
`workspace.zakiai.io`, as `AGENTS.md` step 6 says.

The container runs `prisma migrate deploy` when it starts, so a row marked **migration** applies it. Migrations are additive
only (`scripts/lint-migrations.mjs`).

Rollback point before this log started: `456bba9b` (`main` after #394).

## Batch 0 — the patch that came before the board (no migration)

| PR | main at merge | What the owner can now see or do | Migration | Deployed? |
|---|---|---|---|---|
| #395 | `e04bee25` | لوحة معلومات المحادثة: تبويب «الموسيقى» وتبويب «الصور المتحركة» بيطلعوا بس لما يكون فيهم إشي، وتبويب «الصوتيات» صار للتسجيلات الصوتية لحالها. ومربعات الصور المتحركة صارت تبيّن على الكمبيوتر (كانت تطلع فاضية) | no | — |

Deploy: `e04bee25` (batch 0, no migration). Way back: revert the merge of #395; nothing was migrated.
