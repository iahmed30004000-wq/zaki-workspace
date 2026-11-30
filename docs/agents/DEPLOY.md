# DEPLOY LOG — what is merged and waiting for the owner's deploy

The orchestrator keeps this file on `main` and tells the owner, in Arabic, what is waiting; the owner deploys. One table row
per merged PR, newest at the bottom; one «Deploy:» line per merged batch, with the commit of `main` and its image tag. Only
the orchestrator edits this file (so it never conflicts).

⚠️ A merge publishes the image of `main` (`image.yml`, tags `:main` and `sha-<7 characters>`). It reaches production by itself
only if Coolify's webhook secrets are set in this repository (they were not on 2026-11-30) or Coolify still deploys from Git —
which cannot be read from here. A merge that touches `android/**` publishes the phone app's release by itself (`android.yml`).
🔧 The owner checks Coolify → Git Source once. After each deploy: the health check, a sign-in and one sent message on
`workspace.zakiai.io`, as `AGENTS.md` step 6 says.

The container runs `prisma migrate deploy` when it starts, so a row marked **migration** applies it. Migrations are additive
only (`scripts/lint-migrations.mjs`).

Rollback point before this log started: `456bba9b` (`main` after #394; image tag `sha-456bba9`).

## Batch 0 — the patch that came before the board (no migration)

| PR | main at merge | What the owner can now see or do | Migration | Deployed? |
|---|---|---|---|---|
| #395 | `e04bee25` | لوحة معلومات المحادثة: تبويب «الموسيقى» وتبويب «الصور المتحركة» بيطلعوا بس لما يكون فيهم إشي، وتبويب «الصوتيات» صار للتسجيلات الصوتية لحالها. ومربعات الصور المتحركة صارت تبيّن على الكمبيوتر (كانت تطلع فاضية) | no | — |

Deploy: `e04bee25` (image tag `sha-e04bee2`; batch 0, no migration). Way back: revert the merge of #395; nothing was migrated.
