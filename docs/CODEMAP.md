# Code map — Zaki Workspace

> Phase A of the owner's review (2026-10-29). This file is generated from the code, not written
> from memory: `scripts/codemap.mjs` reads `src/`, `prisma/schema.prisma` and `src/lib/features.ts`
> and prints every table below. Re-run it after a change and the map is right again.
> ⚠️ A hand-written map drifts. The generator is the source; this file is its output.
> 🔧 `node scripts/codemap.mjs` rewrites it in place.

## What this answers

1. **Where does a job live?** — the folder map (§2).
2. **Who may call this door, and what does it call?** — all 482 routes, one row each (§4).
3. **If I change a service, what breaks?** — every service and its callers (§6).
4. **If I change a table, who writes it?** — every model and the code that writes it (§7).
5. **If I flip a switch, what disappears?** — the 232 feature switches and every place that reads them (§8).

## 1. The layers

```
browser
  │  a page (server component) reads through a service, never through Prisma directly
  │  a client component mutates through fetch('/api/…')
  ▼
src/middleware.ts        ← runs on the edge for every request
  · API writes must come from this app's own pages (Origin guard, canonical path)
  · a page needs a VERIFIED session cookie, else /login?next=…
  · a cookie still owing a password change or the notice → /onboarding
  ▼
src/app/api/**/route.ts  ← thin: parse with zod, call ONE service, wrap in withApi()
  · the door: requireActor / activeOrgCtx / requireWorkspace / crmContext … (§3)
  ▼
src/server/services/*     ← the rules and the transactions
  · re-checks the door (assertMemberCan / memberCan) so a new caller cannot forget it
  ▼
prisma/schema.prisma      ← the data; a write belongs to a service (§7 lists every file that writes)
```

Two rules the code keeps, and a reviewer can check by reading the map:

- **One door per route.** No route decides access by comparing a role name; it asks a guard (§3).
- **One writer per concept.** A model belongs to the service that owns it; §7 names every file that writes a row, and §9 the handlers that still write theirs directly.

## 2. Folder map

| Where | Job |
|---|---|
| `src/app/(app)/` | the signed-in screens: one folder per place (today, boards, chat, crm, …) |
| `src/app/api/` | 482 route handlers — the only mutating surface (§4) |
| `src/app/login`, `register`, `onboarding`, `go` | the doors that work without a session |
| `src/components/` | the interface, grouped by feature; `shell/` is the frame, `ui/` the primitives |
| `src/lib/` | pure helpers that run on both sides: `i18n/`, `format.ts`, `features.ts`, `nav/`, `themes/` |
| `src/server/` | everything that may only run on the server |
| `src/server/policy/` | who may do what: ranks, capabilities, the section grid, conversation and call rules |
| `src/server/services/` | 186 services — the business rules (§6) |
| `src/server/chat/`, `calls/`, `files/`, `watch/`, `realtime/` | the larger features, split out of `services/` |
| `prisma/` | the schema and the additive-only migrations |
| `worker/` | a heartbeat placeholder: no scheduled job runs today |
| `tests/` | unit tests (`tests/`) and the real-database tests (`tests/db/`) |
| `scripts/` | the gate scripts: migrations lint, secret scan, icon and CSS builders, this map |

## 3. The guards — what each one proves

| Guard | Where | What it proves |
|---|---|---|
| `requireUser()` | `server/auth.ts` | a valid session cookie whose `tokenVersion` still matches the database; 403 `auth.onboarding_required` for a pending person |
| `requireActor()` | `policy/actor.ts` | the above, plus an ACTIVE membership: the person, their organization, rank, capabilities, `isOwner`, `isExternal` |
| `requireOrgMember(orgId)` | `auth.ts` | membership of THAT organization, ACTIVE |
| `requireOrgRole(orgId, roles)` | `auth.ts` | the above, and one of the given ranks |
| `requireWorkspace(wsId)` | `auth.ts` | a `WorkspaceMember` row — an ADMIN inherits nothing; the owner needs no row |
| `requireProjectAccess` / `requireTaskAccess` / `requireTeamWork` | `auth.ts` | the workspace a project, a task or a team belongs to, and the caller is in it |
| `activeOrgCtx()` | `services/integrations.ts` | the caller's oldest ACTIVE membership, as `{userId, orgId, orgRole}` — the commonest door |
| `crmContext(mode)` / `directoryContext()` | `app/api/_access.ts` | not a guest, plus `crm.view` / `crm.edit` / `crm.delete` / `directory.view` |
| `ideaAccessCtx(id)` / `ideasCtx` | `services/ideas.ts` | not a guest, plus the idea's own visibility |
| `assertOrgManager(orgId)` | `services/integrations.ts` | the `integrations.manage` capability |
| `assertCan` / `assertMemberCan` / `memberCan` | `policy/actor.ts` | one named capability, on the session or on a member row read from the database |
| `assertNotGuest` / `assertCanWrite` | `services/guest-guard.ts` | an external partner never reads a staff area and never writes |
| `assertFeatureOn` | `services/features.ts` | the feature's switch in «الميزات» is on |
| `currentSpace()` | `services/current-space.ts` | which space this request is working in |
| `assertMayReadFile` | `services/files.ts` | this person may open this file (owner, space, or conversation) |

## 4. Every route — its door and its service

The **Door** column is the first guard the handler calls. `public by design` means there is none on
purpose — §5 says why for each one. A handler with no `withApi` wrapper is marked with † (it answers
by hand: SSE, a redirect, an HMAC check, or the account wrapper that adds `no-store`). A handler that
writes to the database itself, instead of through a service, is marked with ‡ (§9 counts them).
**Service imports** are the functions the handler imports from `server/services/*` — the door itself
is often one of them.

Doors in use: `requireActor` 212 · `activeOrgCtx` 140 · `(none)` 56 · `requireUser` 18 · `requireTeamWork` 14 · `requireTaskAccess` 11 · `requireWorkspace` 9 · `requireAccountsActor` 7 · `crmContext` 4 · `directoryContext` 4 · `ideaAccessCtx` 4 · `currentUser` 1 · `ideasCtx` 1 · `requireOrgMember` 1.

| Method | Path | Door | Service imports |
|---|---|---|---|
| GET | `/api/analytics` | requireActor | `analytics-scope`: analyticsScreenFor |
| GET, POST | `/api/approval-forms` | requireActor † | `approval-access`: approvalsGate<br>`approval-input`: formBodySchema<br>`approval-forms`: createForm, getForm, listForms |
| GET, PUT | `/api/approval-forms/[id]` | requireActor † | `approval-access`: approvalsGate<br>`approval-input`: formBodySchema<br>`approval-forms`: getForm, updateForm |
| POST | `/api/approval-forms/[id]/archive` | requireActor † | `approval-access`: approvalsGate<br>`approval-forms`: setFormArchived |
| POST | `/api/approval-forms/[id]/submit` | requireActor † | `approval-access`: approvalsGate<br>`approval-input`: fillBodySchema<br>`approval-forms`: submitForm<br>`approvals`: getApproval |
| GET, POST | `/api/approvals` | requireActor † | `approval-access`: approvalsGate<br>`approval-input`: amountOf, createBodySchema<br>`approvals`: createApproval, getApproval, listApprovals |
| GET | `/api/approvals/[id]` | requireActor † | `approvals`: getApproval |
| POST | `/api/approvals/[id]/cancel` | requireActor † | `approval-access`: approvalsGate<br>`approvals`: cancelApproval, getApproval |
| POST | `/api/approvals/[id]/decide` | requireActor † | `approval-access`: approvalsGate<br>`approval-input`: decideBodySchema<br>`approvals`: decideApproval, getApproval |
| POST | `/api/approvals/[id]/resubmit` | requireActor † | `approval-access`: approvalsGate<br>`approval-input`: amountOf, resubmitBodySchema<br>`approvals`: getApproval, resubmitApproval<br>`approval-forms`: resubmitForm |
| GET | `/api/approvals/approvers` | requireActor † | `approval-access`: approvalsGate, eligibleApprovers, notFound, spaceViewer |
| POST | `/api/auth/app-sign-in/approve` | requireUser | `app-sign-in`: approveAppSignIn |
| POST | `/api/auth/app-sign-in/exchange` | **none** (public by design) ‡ | `app-sign-in`: exchangeAppSignIn |
| POST | `/api/auth/app-sign-in/renew` | requireUser | — |
| POST | `/api/auth/login` | **none** (public by design) ‡ | — |
| POST | `/api/auth/logout` | currentUser | `sessions`: revokeOwnSession |
| POST | `/api/auth/register` | **none** (public by design) | `registration`: RegistrationUnavailableError, requestRegistration |
| POST | `/api/auth/register/confirm` | **none** (public by design) | `registration`: confirmRegistration |
| GET | `/api/avatars/[id]` | requireActor | `avatars`: readAvatar |
| POST | `/api/boards` | requireTeamWork ‡ | `tasks`: DEFAULT_BOARD_COLUMNS |
| GET, PATCH, POST | `/api/boards/[id]` | requireTeamWork ‡ | `team-scope`: taskParticipantFilter |
| GET, POST | `/api/boards/[id]/columns` | requireTeamWork ‡ | `features`: actorFeatureOn |
| PATCH, DELETE | `/api/boards/[id]/columns/[columnId]` | requireTeamWork ‡ | — |
| GET | `/api/calendar` | requireActor | `calendar`: calendarScreenFor |
| GET | `/api/calendar/feed/[token]` | **none** (public by design) † | `calendar-feed`: authorizeFeedRequest, buildFeedFor, feedEtag |
| POST | `/api/calls` | activeOrgCtx | `integrations`: activeOrgCtx<br>`current-space`: currentSpace |
| GET | `/api/calls/[id]` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/calls/[id]/assistant` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/calls/[id]/decline` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/calls/[id]/end` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/calls/[id]/invite` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/calls/[id]/joined` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/calls/[id]/leave` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET, POST | `/api/calls/[id]/minutes` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/calls/[id]/mute` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/calls/[id]/remove` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/calls/[id]/ringing` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/calls/[id]/token` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST, DELETE | `/api/campaign-items/[itemId]` | activeOrgCtx | `integrations`: activeOrgCtx<br>`campaigns`: deleteCampaignItem, toggleCampaignItem |
| GET, PATCH, DELETE | `/api/campaigns/[id]` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`campaigns`: campaignDetail, deleteCampaign, updateCampaign, updateCampaignSchema |
| POST | `/api/campaigns/[id]/items` | activeOrgCtx | `integrations`: activeOrgCtx<br>`campaigns`: addCampaignItem, campaignItemSchema |
| GET | `/api/campaigns/mine` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`campaigns`: myCampaigns |
| GET, POST | `/api/cards` | requireActor | `cards`: createCard, createCardSchema, listCards |
| GET, PATCH, DELETE | `/api/cards/[id]` | requireActor | `cards`: archiveCard, readCard, updateCard, updateCardSchema |
| GET, POST | `/api/cards/[id]/attachments` | requireActor | `card-attachments`: addAttachment, attachSchema, listGallery |
| PATCH, DELETE | `/api/cards/[id]/attachments/[attachmentId]` | requireActor | `card-attachments`: captionSchema, removeAttachment, setCaption |
| PUT | `/api/cards/[id]/attachments/order` | requireActor | `card-attachments`: orderSchema, reorderAttachments |
| PUT | `/api/cards/[id]/cover` | requireActor | `card-attachments`: coverSchema, setCover |
| POST | `/api/cards/[id]/duplicate` | requireActor | `cards`: duplicateCard |
| GET | `/api/cards/[id]/links` | requireActor | `card-links`: listLinks |
| GET | `/api/cards/[id]/log` | requireActor | `card-log`: listLog |
| POST | `/api/cards/[id]/move` | requireActor | `cards`: moveCard, moveCardSchema |
| GET, POST | `/api/cards/[id]/notes` | requireActor | `card-notes`: addNote, listNotes, noteSchema |
| PATCH, DELETE | `/api/cards/[id]/notes/[noteId]` | requireActor | `card-notes`: deleteNote, editNote, editNoteSchema |
| GET | `/api/cards/[id]/page` | requireActor | `card-page`: readCardPage |
| GET, PUT | `/api/cards/[id]/rating` | requireActor | `card-ratings`: rateCard, ratingSchema, readRating |
| POST | `/api/cards/[id]/restore` | requireActor | `cards`: restoreCard |
| GET | `/api/cards/[id]/revisions` | requireActor | `card-revisions`: listRevisions |
| POST | `/api/cards/[id]/revisions/[version]/restore` | requireActor † | `card-revisions`: restoreRevision, restoreSchema |
| POST | `/api/cards/[id]/send` | requireActor | `cards`: sendCard, sendCardSchema |
| PUT | `/api/cards/[id]/status` | requireActor | `card-status`: setCardStatus, statusSchema |
| POST | `/api/cards/[id]/task` | requireActor | `cards`: cardTaskSchema, cardToTask |
| GET | `/api/cards/topics` | requireActor | `cards`: postableTopics |
| GET | `/api/chat/archive` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/assistant` | activeOrgCtx | `integrations`: activeOrgCtx<br>`current-space`: currentSpace<br>`assistant-chat`: openAssistantChat |
| GET | `/api/chat/assistant/proposals` | activeOrgCtx | `integrations`: activeOrgCtx<br>`owner-assistant-proposals`: expireStale, proposalViews, type ProposalView |
| GET | `/api/chat/attachments/[id]` | requireActor | — |
| POST | `/api/chat/attachments/[id]/text` | requireActor | `features`: assertFeatureOn<br>`image-ocr-route`: answerReadText |
| POST | `/api/chat/attachments/[id]/transcript` | requireActor | `voice-transcript`: transcribeAttachment, VoiceTranscriptError |
| POST | `/api/chat/botfather` | activeOrgCtx | `integrations`: activeOrgCtx<br>`current-space`: currentSpace<br>`botfather`: openBotFatherChat |
| POST | `/api/chat/botfather/press` | activeOrgCtx | `integrations`: activeOrgCtx<br>`botfather`: pressBotButton |
| GET | `/api/chat/botfather/reveal/[id]` | activeOrgCtx | `integrations`: activeOrgCtx<br>`botfather`: takeReveal |
| GET, POST | `/api/chat/conversations` | activeOrgCtx | `integrations`: activeOrgCtx<br>`current-space`: currentSpace |
| GET, POST, PATCH, DELETE | `/api/chat/conversations/[id]` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET, POST | `/api/chat/conversations/[id]/call` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/conversations/[id]/common` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/conversations/[id]/delivered` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/conversations/[id]/header` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/conversations/[id]/join` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/conversations/[id]/location` | activeOrgCtx | `integrations`: activeOrgCtx |
| PUT | `/api/chat/conversations/[id]/me` | activeOrgCtx | `integrations`: activeOrgCtx<br>`features`: assertFeatureOn |
| GET | `/api/chat/conversations/[id]/media` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/conversations/[id]/media/work` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/conversations/[id]/mentions` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET, POST | `/api/chat/conversations/[id]/messages` | activeOrgCtx | `integrations`: activeOrgCtx |
| DELETE | `/api/chat/conversations/[id]/pins` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/conversations/[id]/purge` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/conversations/[id]/read` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/conversations/[id]/recall` | requireActor | `integrations`: activeOrgCtx |
| GET, POST | `/api/chat/conversations/[id]/scheduled` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/conversations/[id]/search` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/conversations/[id]/summarize` | requireActor † | `digest`: summarizeTopic |
| POST | `/api/chat/conversations/[id]/transcribe` | requireActor | `voice-transcript`: authorizeTakeTranscript, MAX_TAKE_BYTES, takeGuard, transcribeTake, … |
| GET, PUT | `/api/chat/conversations/[id]/whiteboard` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/directory` | directoryContext | `current-space`: currentSpace<br>`last-seen`: lastSeenReader<br>`assistant-chat`: assistantContactOffered<br>`botfather`: botFatherOffered |
| POST | `/api/chat/dm` | activeOrgCtx | `integrations`: activeOrgCtx<br>`current-space`: currentSpace<br>`features`: assertFeatureOn |
| GET | `/api/chat/dm-merge` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/dm-merge/apply` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/dm-merge/try` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/dm-merge/undo` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/dm-twins` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/forward-targets` | activeOrgCtx | `integrations`: activeOrgCtx<br>`features`: assertFeatureOn |
| GET, POST | `/api/chat/gifs` | activeOrgCtx | `integrations`: activeOrgCtx |
| DELETE | `/api/chat/gifs/[id]` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/gifs/[id]/file` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/gifs/send` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/gifs/upload` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/home` | activeOrgCtx | `current-space`: currentSpace<br>`integrations`: activeOrgCtx |
| GET | `/api/chat/list` | activeOrgCtx | `current-space`: currentSpace<br>`integrations`: activeOrgCtx |
| PATCH, DELETE | `/api/chat/messages/[id]` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST, DELETE | `/api/chat/messages/[id]/ack` | activeOrgCtx | `integrations`: activeOrgCtx<br>`must-read`: setAck |
| POST | `/api/chat/messages/[id]/checklist/items` | activeOrgCtx | `integrations`: activeOrgCtx |
| PUT, PATCH, DELETE | `/api/chat/messages/[id]/checklist/items/[itemId]` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/messages/[id]/checklist/steps` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/messages/[id]/cross-reply` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/messages/[id]/effect` | requireActor | — |
| POST, GET | `/api/chat/messages/[id]/forward` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/messages/[id]/hide` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/messages/[id]/must-read` | activeOrgCtx | `integrations`: activeOrgCtx<br>`must-read`: setMustRead |
| POST | `/api/chat/messages/[id]/notes` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/messages/[id]/pin` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/messages/[id]/poll/close` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/messages/[id]/poll/options` | activeOrgCtx | `integrations`: activeOrgCtx |
| PUT | `/api/chat/messages/[id]/poll/vote` | activeOrgCtx | `integrations`: activeOrgCtx |
| DELETE | `/api/chat/messages/[id]/preview` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/messages/[id]/preview/image` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/messages/[id]/problem` | activeOrgCtx | `integrations`: activeOrgCtx<br>`problem-tickets`: problemSchema, reportProblem |
| POST | `/api/chat/messages/[id]/react` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/messages/[id]/task` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/messages/[id]/ticket` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/messages/[id]/translate` | requireActor | `message-translate`: translateMessage, TranslateError |
| GET, POST | `/api/chat/messages/delete` | activeOrgCtx | `integrations`: activeOrgCtx<br>`features`: assertFeatureOn |
| POST | `/api/chat/messages/forward` | activeOrgCtx | `integrations`: activeOrgCtx<br>`features`: assertFeatureOn |
| GET, PUT, DELETE | `/api/chat/order` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/oversight/conversations` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/oversight/conversations/[id]` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/recall` | requireActor | — |
| PATCH, DELETE | `/api/chat/scheduled/[id]` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/scheduled/[id]/send` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/chat/spaces/[spaceId]/mute` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST, GET | `/api/chat/spaces/[spaceId]/topics` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/sync` | activeOrgCtx | `integrations`: activeOrgCtx |
| PATCH, DELETE | `/api/chat/topics/[id]` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST, DELETE | `/api/chat/topics/[id]/members` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/chat/unread` | activeOrgCtx | `current-space`: currentSpace<br>`integrations`: activeOrgCtx |
| POST | `/api/chat/uploads` | requireActor | — |
| POST | `/api/checkins/answer` | **none** (public by design) | `checkins`: submitAnswer<br>`checkins-space`: resolveSpaceId |
| GET, PUT | `/api/checkins/config` | **none** (public by design) | `checkins`: getConfig, saveConfig<br>`checkins-space`: resolveSpaceId |
| POST | `/api/checkins/excuse` | **none** (public by design) | `checkins`: setExcused<br>`checkins-space`: resolveSpaceId |
| GET | `/api/checkins/history` | **none** (public by design) | `checkins`: history<br>`checkins-space`: resolveSpaceId |
| GET | `/api/checkins/mine` | **none** (public by design) | `checkins`: cardState<br>`checkins-space`: resolveSpaceId |
| GET | `/api/checkins/today` | **none** (public by design) | `checkins`: getToday<br>`checkins-space`: resolveSpaceId |
| POST | `/api/client-errors` | requireUser | — |
| GET, POST | `/api/control-panel/ai` | requireActor | `control-panel`: controlPanelAccess<br>`zaki-ai`: connectZakiAi, zakiAiStatus |
| GET | `/api/control-panel/home` | requireActor | `control-panel`: controlPanelAccess, loadPanelHome |
| GET | `/api/control-panel/reports` | requireActor | `control-panel`: controlPanelAccess, loadPanelReports |
| GET, POST | `/api/crm/customers` | crmContext | `space-place`: placeOf<br>`crm`: createCustomer, createCustomerSchema, listCustomers |
| GET, PATCH, DELETE | `/api/crm/customers/[id]` | crmContext | `crm`: deleteCustomer, getCustomer, updateCustomer, updateCustomerSchema |
| GET, POST | `/api/crm/opportunities` | crmContext | `space-place`: placeOf<br>`crm`: createOpportunity, createOpportunitySchema, listOpportunities |
| GET, PATCH, DELETE | `/api/crm/opportunities/[id]` | crmContext | `crm`: deleteOpportunity, getOpportunity, updateOpportunity, updateOpportunitySchema |
| GET, POST | `/api/daily-routines` | **none** (public by design) | `daily-routines`: createDailyRoutine, routinesScreen |
| PATCH | `/api/daily-routines/[id]` | **none** (public by design) | `daily-routines`: pauseDailyRoutine, resumeDailyRoutine, updateDailyRoutine |
| GET, POST | `/api/departments` | directoryContext | `integrations`: activeOrgCtx<br>`departments`: createDepartment, createDepartmentSchema, listDepartments |
| GET, PATCH, DELETE | `/api/departments/[id]` | directoryContext | `integrations`: activeOrgCtx<br>`departments`: deleteDepartment, getDepartment, updateDepartment, updateDepartmentSchema |
| GET, POST | `/api/departments/[id]/campaigns` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`campaigns`: createCampaign, createCampaignSchema, listDepartmentCampaigns |
| POST | `/api/departments/[id]/members` | activeOrgCtx | `integrations`: activeOrgCtx<br>`departments`: membersSchema, setMembers |
| GET, POST | `/api/departments/[id]/tickets` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`tickets`: createTicket, createTicketSchema, listDepartmentTickets |
| GET | `/api/desks/facts` | requireActor | `desks`: deskFactsFor |
| POST | `/api/device/call-ringing` | **none** (public by design) | — |
| PUT, DELETE | `/api/device/push-token` | **none** (public by design) | — |
| GET | `/api/device/stream` | **none** (public by design) † | — |
| POST | `/api/digest` | requireActor † | `digest`: morningDigest |
| GET, POST | `/api/documents` | requireActor | `documents`: createDocSchema, createDocument, listDocuments |
| GET, PATCH, DELETE | `/api/documents/[id]` | requireActor | `documents`: archiveDocument, readDocument, saveDocSchema, saveDocument |
| POST | `/api/documents/[id]/restore` | requireActor † | `documents`: restoreDocSchema, restoreDocument |
| GET | `/api/documents/[id]/revisions` | requireActor | `documents`: listDocRevisions, readDocRevision |
| POST | `/api/documents/[id]/share` | requireActor | `documents`: shareDocSchema, shareDocument |
| POST | `/api/documents/[id]/undelete` | requireActor | `documents`: undeleteDocument |
| GET | `/api/documents/deleted` | requireActor | `documents`: listDeletedDocuments |
| POST, GET | `/api/files` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`files`: listFiles<br>`current-space`: currentSpace<br>`image-ocr`: ocrAvailable |
| GET, DELETE | `/api/files/[id]` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`files`: assertMayReadFile, getFileMeta, softDelete |
| GET | `/api/files/[id]/pages` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`files`: assertMayReadFile, pdfPageCount<br>`features`: isFeatureOn |
| GET | `/api/files/[id]/raw` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`files`: assertMayReadFile, openStored |
| POST | `/api/files/[id]/text` | requireActor | `image-ocr-route`: answerReadText |
| GET | `/api/files/[id]/thumb` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`files`: assertMayReadFile, openStored |
| POST | `/api/files/[id]/versions` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`files`: assertMayReadFile, ingest, PENDING_PATH |
| GET, POST | `/api/goals` | requireActor | `guest-guard`: assertNotGuest<br>`goals`: createGoal, goalSchema, listGoals<br>`space-place`: placeOf<br>`features`: isFeatureOn |
| PATCH, DELETE | `/api/goals/[id]` | requireActor | `guest-guard`: assertNotGuest<br>`goals`: deleteGoal, goalPatchSchema, updateGoal |
| POST | `/api/goals/[id]/key-results` | requireActor | `guest-guard`: assertNotGuest<br>`okr`: addKeyResult, keyResultInputSchema |
| GET, POST, PUT | `/api/groups` | activeOrgCtx | `integrations`: activeOrgCtx |
| PATCH, DELETE | `/api/groups/[id]` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST, DELETE | `/api/groups/[id]/picture` | activeOrgCtx | `integrations`: activeOrgCtx<br>`avatars`: AVATAR_MAX_BYTES |
| POST | `/api/groups/[id]/topics` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET | `/api/guide` | requireActor | — |
| GET | `/api/guide/[slug]` | requireActor | — |
| GET | `/api/health` | **none** (public by design) † | — |
| GET, POST | `/api/ideas` | ideasCtx | `guest-guard`: assertNotGuest<br>`ideas`: createIdea, listIdeas<br>`current-space`: currentSpace<br>`n8n`: dispatchEvent |
| PATCH, DELETE | `/api/ideas/[id]` | ideaAccessCtx | `ideas`: deleteIdea, updateIdea, ideaAccessCtx<br>`n8n`: dispatchEvent |
| POST | `/api/ideas/[id]/convert` | ideaAccessCtx | `ideas`: ideaAccessCtx, convertIdeaToTask |
| POST | `/api/ideas/[id]/share` | ideaAccessCtx | `ideas`: ideaAccessCtx, shareIdea |
| POST | `/api/ideas/[id]/vote` | ideaAccessCtx | `ideas`: ideaAccessCtx, toggleIdeaVote |
| GET | `/api/instant` | activeOrgCtx | `integrations`: activeOrgCtx<br>`current-space`: currentSpace<br>`features`: isFeatureOn<br>`instant-work`: inboxInfo<br>`workspaces`: listWorkspaceMembers<br>`reward-guard`: isOrgOwner<br>`rewards`: defaultCurrencyOf |
| POST, GET | `/api/instant/inbox` | activeOrgCtx | `integrations`: activeOrgCtx<br>`current-space`: currentSpace<br>`features`: assertFeatureOn<br>`instant-work`: createInboxTask, inboxInfo, inboxSpaceFor<br>`org-day`: orgTimeZone |
| POST | `/api/instant/task` | activeOrgCtx | `integrations`: activeOrgCtx<br>`current-space`: currentSpace<br>`features`: isFeatureOn<br>`instant-work`: createInstantTask, inboxSpaceFor<br>`org-day`: orgTimeZone<br>`reward-input`: rewardBodySchema, toRewardRequest |
| POST | `/api/instant/ticket` | activeOrgCtx | `integrations`: activeOrgCtx<br>`features`: assertFeatureOn<br>`guest-guard`: assertNotGuest<br>`tickets`: createInstantTicket, instantTicketSchema |
| GET, POST | `/api/integrations/api-tokens` | requireActor | `api-tokens`: createApiToken, listApiTokens, TOKEN_EXPIRY_DAYS |
| DELETE | `/api/integrations/api-tokens/[id]` | requireActor | `api-tokens`: revokeApiToken |
| GET, PUT | `/api/integrations/call-timings` | activeOrgCtx | `integrations`: activeOrgCtx, assertOrgManager<br>`guest-guard`: assertNotGuest |
| GET, PUT | `/api/integrations/db-backup` | requireActor | `db-backup`: getBackupStatus, saveBackupConfig |
| POST | `/api/integrations/db-backup/[id]/verify` | requireActor | `db-backup`: verifyBackup |
| POST | `/api/integrations/db-backup/run` | requireActor | `db-backup`: BackupConflictError, runBackupNow |
| GET, DELETE | `/api/integrations/google` | activeOrgCtx | `integrations`: activeOrgCtx, assertOrgManager<br>`google`: disconnectGoogle, getGoogleStatus, listDriveFiles, type DriveFile |
| POST, DELETE | `/api/integrations/google/app` | activeOrgCtx | `integrations`: activeOrgCtx, assertOrgManager<br>`google`: clearGoogleApp, saveGoogleApp |
| GET | `/api/integrations/google/callback` | activeOrgCtx | `integrations`: activeOrgCtx, assertOrgManager<br>`google`: exchangeCode, connectGoogle, verifyState |
| GET | `/api/integrations/google/start` | activeOrgCtx | `integrations`: activeOrgCtx, assertOrgManager<br>`google`: buildAuthUrl, googleApp |
| GET, PUT, DELETE | `/api/integrations/mail-to-task` | requireActor | `mail-to-task`: getMailTaskStatus, removeMailTaskConfig, saveMailTaskConfig |
| POST | `/api/integrations/mail-to-task/test` | requireActor | `mail-to-task`: testMailConnection |
| GET, PUT, DELETE | `/api/integrations/mobile-push` | activeOrgCtx | `integrations`: activeOrgCtx, assertOrgManager<br>`guest-guard`: assertNotGuest |
| GET, POST, DELETE | `/api/integrations/n8n` | activeOrgCtx | `integrations`: activeOrgCtx, assertOrgManager<br>`n8n`: configureN8n, disconnectN8n, getN8nStatus, recentEvents<br>`guest-guard`: assertNotGuest |
| POST | `/api/integrations/n8n/inbound` | **none** (public by design) † | `n8n`: handleInbound |
| POST | `/api/integrations/n8n/test` | activeOrgCtx | `integrations`: activeOrgCtx, assertOrgManager<br>`n8n`: sendTestPayload |
| GET, PUT, DELETE | `/api/integrations/oms` | requireActor | `oms-link`: getOmsStatus, removeOmsConfig, saveOmsConfig |
| POST | `/api/integrations/oms/events/[receiverId]` | **none** (public by design) † | — |
| GET, POST, PUT, DELETE | `/api/integrations/oms/events/settings` | requireActor | — |
| POST | `/api/integrations/oms/sync` | requireActor | `oms-link`: syncOmsNow |
| GET, POST, DELETE | `/api/integrations/telegram` | activeOrgCtx | `integrations`: activeOrgCtx, assertOrgManager<br>`telegram`: connectBot, disconnect, listChats<br>`guest-guard`: assertNotGuest |
| GET | `/api/integrations/telegram/messages` | activeOrgCtx | `integrations`: activeOrgCtx<br>`telegram`: chatMessages<br>`guest-guard`: assertNotGuest |
| POST | `/api/integrations/telegram/send` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`telegram`: sendMessage |
| POST | `/api/integrations/telegram/sync` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`telegram`: syncUpdates |
| PATCH, DELETE | `/api/key-results/[id]` | requireActor | `guest-guard`: assertNotGuest<br>`okr`: keyResultPatchSchema, removeKeyResult, updateKeyResult |
| GET, POST | `/api/key-results/[id]/updates` | requireActor | `guest-guard`: assertNotGuest<br>`okr`: checkIn, checkInSchema, listCheckIns |
| GET, POST | `/api/knowledge` | requireActor | `knowledge`: createSheet, createSheetSchema, listSheets |
| GET, PATCH, DELETE | `/api/knowledge/[id]` | requireActor | `knowledge`: archiveSheet, readSheet, updateSheet, updateSheetSchema |
| POST | `/api/knowledge/[id]/ask` | requireActor | `knowledge`: askSchema, askSupervisor |
| POST | `/api/knowledge/[id]/copy` | requireActor | `knowledge`: copySchema, logCopy |
| GET, POST | `/api/knowledge/[id]/media` | requireActor | `integrations`: activeOrgCtx<br>`knowledge-media`: addMedia, listMedia, MEDIA_MAX_BYTES, type MediaRole |
| PATCH, DELETE | `/api/knowledge/[id]/media/[attId]` | requireActor | `knowledge-media`: removeMedia, setSheetCover |
| POST | `/api/knowledge/[id]/media/[attId]/chat` | requireActor | `integrations`: activeOrgCtx<br>`knowledge-media`: sendMediaToChat |
| PUT | `/api/knowledge/[id]/media/order` | requireActor | `knowledge-media`: reorderGallery |
| PUT | `/api/knowledge/[id]/status` | requireActor | `knowledge`: setSheetStatus, sheetStatusSchema |
| POST | `/api/knowledge/parse` | requireActor | `knowledge`: parseOldCardFor, parseSchema |
| GET, PUT | `/api/knowledge/settings` | requireActor | `knowledge`: getKnowledgeSettings, knowledgeSettingsSchema, saveKnowledgeSettings |
| GET, POST | `/api/labels` | requireWorkspace ‡ | — |
| GET | `/api/library-storage` | activeOrgCtx | `integrations`: activeOrgCtx<br>`storage`: storageMeter |
| POST | `/api/library-storage/move` | activeOrgCtx | `integrations`: activeOrgCtx<br>`storage`: deleteServerCopies, moveToDrive |
| POST | `/api/manufacturing/counts/[id]/decide` | requireActor | `manufacturing-ledger`: decideCount, decideSchema |
| GET | `/api/manufacturing/csv` | requireActor | `manufacturing`: readMaterial, readOverview |
| POST | `/api/manufacturing/lots/[id]/correct` | requireActor | `manufacturing-ledger`: correctLotPrice, correctLotPriceSchema |
| POST | `/api/manufacturing/lots/[id]/cost` | requireActor | `manufacturing-ledger`: costLot, costLotSchema |
| POST | `/api/manufacturing/materials` | requireActor | `manufacturing`: createMaterial, createMaterialSchema |
| GET, PATCH | `/api/manufacturing/materials/[id]` | requireActor | `manufacturing`: readMaterial, updateMaterial, updateMaterialSchema |
| POST | `/api/manufacturing/materials/[id]/adjust` | requireActor | `manufacturing-ledger`: adjustStock, adjustSchema |
| POST | `/api/manufacturing/materials/[id]/count` | requireActor | `manufacturing-ledger`: countSchema, startCount |
| POST | `/api/manufacturing/materials/[id]/issue` | requireActor | `manufacturing-ledger`: issueStock, issueSchema |
| POST | `/api/manufacturing/materials/[id]/receive` | requireActor | `manufacturing-ledger`: receiveStock, receiveSchema |
| POST | `/api/manufacturing/materials/[id]/units` | requireActor | `manufacturing`: addUnit, addUnitSchema |
| DELETE | `/api/manufacturing/materials/[id]/units/[unitId]` | requireActor | `manufacturing`: archiveUnit |
| POST | `/api/manufacturing/movements/[id]/reverse` | requireActor | `manufacturing-ledger`: reverseMovement, reverseSchema |
| GET, POST | `/api/manufacturing/orders` | requireActor | `manufacturing-production`: createOrder, createOrderSchema, readOrders |
| PATCH | `/api/manufacturing/orders/[id]` | requireActor | `manufacturing-production`: updateOrder, updateOrderSchema |
| POST | `/api/manufacturing/orders/[id]/cancel` | requireActor | `manufacturing-production`: cancelOrder, closeOrderSchema |
| POST | `/api/manufacturing/orders/[id]/complete` | requireActor | `manufacturing-production`: completeOrder, completeOrderSchema |
| POST | `/api/manufacturing/orders/[id]/issue` | requireActor | `manufacturing-production`: issueOrder |
| POST | `/api/manufacturing/orders/[id]/return` | requireActor | `manufacturing-production`: returnOrder, closeOrderSchema |
| GET | `/api/manufacturing/overview` | requireActor | `manufacturing`: readOverview |
| GET, POST | `/api/manufacturing/recipes` | requireActor | `manufacturing-production`: createRecipe, createRecipeSchema, readRecipes |
| PATCH | `/api/manufacturing/recipes/[id]` | requireActor | `manufacturing-production`: archiveRecipe, archiveRecipeSchema |
| POST | `/api/manufacturing/recipes/[id]/finished-stock` | requireActor | `manufacturing-production`: enableFinishedStock |
| POST | `/api/manufacturing/recipes/[id]/versions` | requireActor | `manufacturing-production`: addRecipeVersion, newVersionSchema |
| GET | `/api/manufacturing/reports` | requireActor | `manufacturing-reports`: readReports, reportQuerySchema |
| GET | `/api/manufacturing/reports/csv` | requireActor | `manufacturing-reports`: readReports, reportQuerySchema |
| POST | `/api/manufacturing/suppliers` | requireActor | `manufacturing`: createSupplier, createSupplierSchema |
| PATCH | `/api/manufacturing/suppliers/[id]` | requireActor | `manufacturing`: updateSupplier, updateSupplierSchema |
| GET, PATCH | `/api/me` | requireUser | `users`: updateProfile<br>`features`: isFeatureOn |
| GET, POST | `/api/me/app-devices` | activeOrgCtx | `integrations`: activeOrgCtx<br>`features`: assertFeatureOn |
| DELETE | `/api/me/app-devices/[id]` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET, PATCH | `/api/me/automation` | requireActor | — |
| POST, DELETE | `/api/me/avatar` | requireActor | `avatars`: clearAvatar, setAvatar, AVATAR_MAX_BYTES<br>`features`: assertFeatureOn |
| GET, POST | `/api/me/calendar-feed` | requireActor | `calendar-feed`: createFeedToken, listFeedTokens |
| DELETE | `/api/me/calendar-feed/[id]` | requireActor | `calendar-feed`: revokeFeedToken |
| GET, PUT | `/api/me/chat-prefs` | requireActor | `chat-prefs`: getMyChatPrefs, saveMyChatPrefs |
| GET | `/api/me/chat-prefs/appearance` | requireActor | `chat-prefs`: getMyAppearanceFacts |
| POST | `/api/me/digits` | requireUser ‡ | — |
| PATCH, GET | `/api/me/last-seen` | requireActor | `features`: assertFeatureOn<br>`last-seen`: myHideLastSeen, setHideLastSeen |
| POST | `/api/me/logout-everywhere` | requireUser ‡ | — |
| GET, PUT, DELETE | `/api/me/nav-order` | requireActor | `nav-order`: getNavOrder, resetNavOrder, saveNavOrder |
| POST | `/api/me/password` | requireUser | `onboarding`: changeOwnPassword |
| GET | `/api/me/places` | requireActor | `places-app`: placesForApp |
| GET | `/api/me/push` | requireActor | — |
| DELETE | `/api/me/push/[id]` | requireActor | — |
| GET | `/api/me/sessions` | requireUser | `sessions`: listSessions, mayManageSessionsOf |
| DELETE | `/api/me/sessions/[id]` | requireUser | `sessions`: revokeSessionFor |
| GET | `/api/me/settings` | requireActor | `features`: actorFeatureOn |
| GET, POST | `/api/me/sounds` | requireActor | `sounds`: addMySound, assertSoundLibraryOn, listMySounds |
| GET, DELETE | `/api/me/sounds/[id]` | requireActor | `sounds`: assertSoundLibraryOn, deleteMySound, openMySound |
| POST | `/api/me/switch` | requireUser ‡ | — |
| PUT | `/api/me/task-filters` | requireActor ‡ | — |
| POST | `/api/me/theme` | requireUser ‡ | — |
| POST | `/api/me/transparency` | requireUser | `onboarding`: acceptTransparency |
| PATCH | `/api/me/username` | requireUser | `usernames`: changeOwnUsername, UsernameError |
| PATCH, DELETE | `/api/milestones/[id]` | requireTeamWork | `features`: assertFeatureOn<br>`org-day`: orgTimeZone<br>`milestones`: deleteMilestone, updateMilestone, milestonePatch |
| GET | `/api/my-work` | requireActor | `today-app`: myWorkForApp |
| GET | `/api/notifications` | requireUser | `current-space`: bellWhere, currentSpace |
| DELETE | `/api/notifications/[id]` | requireUser ‡ | — |
| POST | `/api/notifications/read` | requireUser ‡ | `current-space`: bellWhere, currentSpace |
| GET | `/api/orders/state` | requireActor | `integrations`: activeOrgCtx<br>`order-state`: lookupOrderState |
| GET, PATCH | `/api/organizations/[id]` | requireOrgMember ‡ | — |
| POST, GET | `/api/organizations/[id]/join-code` | **none** (public by design) † | — |
| GET, POST | `/api/organizations/[id]/members` | requireAccountsActor | `accounts`: createAccount, createAccountSchema, requireAccountsActor<br>`org-members`: listOrgMembers |
| PATCH, DELETE | `/api/organizations/[id]/members/[userId]` | requireAccountsActor | `accounts`: offboardBodySchema, requireAccountsActor, setAccountStatus, updateAccount, … |
| POST | `/api/organizations/[id]/members/[userId]/logout` | requireAccountsActor | `accounts`: logoutEverywhere, requireAccountsActor |
| POST | `/api/organizations/[id]/members/[userId]/password` | requireAccountsActor | `accounts`: requireAccountsActor, resetAccountPassword |
| GET | `/api/organizations/[id]/members/[userId]/sheet` | requireAccountsActor | `accounts`: requireAccountsActor<br>`member-sheet`: memberSheetFor |
| POST | `/api/organizations/[id]/members/[userId]/status` | requireAccountsActor | `accounts`: accountStatusSchema, requireAccountsActor, setAccountStatus |
| GET, POST | `/api/organizations/[id]/members/[userId]/verify` | requireActor | `org-members`: memberVerifiedState, setMemberVerified |
| GET | `/api/organizations/[id]/members/suggest-username` | requireAccountsActor | `accounts`: requireAccountsActor<br>`usernames`: suggestFreeUsername |
| GET, PUT | `/api/organizations/[id]/role-templates` | **none** (public by design) | `permission-templates`: listRoleTemplates, requireTemplatesActor, saveRoleTemplates, saveTemplatesSchema |
| POST | `/api/organizations/[id]/role-templates/[templateId]/apply` | **none** (public by design) | `permission-templates`: applyRoleTemplate, requireTemplatesActor |
| POST | `/api/owner-assistant/chat` | requireActor † | `owner-assistant-access`: assistantAccess<br>`owner-assistant-chat`: sendMessage |
| GET | `/api/owner-assistant/conversations` | requireActor † | `owner-assistant-access`: assistantAccess<br>`owner-assistant-chat`: listConversations |
| GET, DELETE | `/api/owner-assistant/conversations/[id]` | requireActor † | `owner-assistant-access`: assistantAccess<br>`owner-assistant-chat`: deleteConversation, getConversation |
| PUT, DELETE | `/api/owner-assistant/key` | requireActor † | `owner-assistant-access`: assistantAccess<br>`owner-assistant-settings`: removeKey, saveKey |
| POST | `/api/owner-assistant/key/check` | requireActor † | `owner-assistant-access`: assistantAccess<br>`owner-assistant-key-check`: checkSavedKey |
| PUT, DELETE | `/api/owner-assistant/local/key` | requireActor † | `owner-assistant-access`: assistantAccess<br>`owner-assistant-settings`: removeGatewayKey, saveGatewayKey |
| POST | `/api/owner-assistant/local/test` | requireActor † | `owner-assistant-access`: assistantAccess<br>`local-model`: testLocalConnection |
| POST | `/api/owner-assistant/proposals/[id]/approve` | requireActor † | `owner-assistant-access`: assistantAccess<br>`owner-assistant-proposals`: approveProposal |
| POST | `/api/owner-assistant/proposals/[id]/reject` | requireActor † | `owner-assistant-access`: assistantAccess<br>`owner-assistant-proposals`: rejectProposal |
| GET, PUT | `/api/owner-assistant/settings` | requireActor † | `owner-assistant-access`: assistantAccess<br>`owner-assistant-settings`: MODEL_CHOICES, getSettings, updateSettings, usageSummary |
| GET | `/api/owner-assistant/voice-server` | requireActor † | `owner-assistant-access`: assistantAccess<br>`voice-transcript`: voiceServerStatus |
| GET | `/api/owner-board` | requireActor | `owner-board`: loadOverview<br>`owner-board-io`: parseBoardQuery |
| GET | `/api/owner-board/csv` | requireActor | `owner-board`: loadOverview<br>`owner-board-io`: parseBoardQuery, peopleCsv |
| GET | `/api/owner-board/people/[id]` | requireActor | `owner-board`: loadPerson<br>`owner-board-io`: parseBoardQuery |
| GET | `/api/people` | directoryContext | — |
| GET | `/api/presence` | requireActor | `guest-guard`: assertNotGuest<br>`features`: assertFeatureOn<br>`presence-roster`: presenceRoster<br>`current-space`: currentSpace<br>`features`: isFeatureOn |
| GET | `/api/production` | requireActor | `production`: dayChecklist, dayIso<br>`guest-guard`: assertNotGuest<br>`space-place`: placeOf |
| POST | `/api/production/campaign-items/[id]/task` | activeOrgCtx | `integrations`: activeOrgCtx<br>`campaigns`: campaignItemToTask<br>`production`: sourceTaskSchema |
| POST | `/api/production/checklist` | requireActor | `production`: setRoutineDone |
| GET, POST | `/api/production/routines` | requireActor | `production`: createRoutine, listRoutines, routineSchema<br>`guest-guard`: assertNotGuest<br>`space-place`: placeOf |
| PATCH, DELETE | `/api/production/routines/[id]` | requireActor | `production`: deleteRoutine, routineSchema, updateRoutine |
| POST | `/api/production/routines/[id]/convert` | requireActor | `production`: convertRoutineToTask |
| GET | `/api/production/task-source/[taskId]` | requireTaskAccess | `card-links`: cardSourceOf<br>`campaigns`: campaignSourceOf<br>`departments`: ticketSourceOf |
| GET, POST | `/api/projects` | requireWorkspace ‡ | `features`: isFeatureOn<br>`instant-work`: INSTANT_PROJECT_KEY<br>`team-scope`: taskParticipantFilter, teamFilterInSpace<br>`teams`: assertMayCreateInTeam |
| PATCH | `/api/projects/[id]` | requireTeamWork ‡ | `teams`: moveProjectToTeam |
| GET | `/api/projects/[id]/boards` | requireTeamWork | — |
| GET, POST | `/api/projects/[id]/fields` | **none** (public by design) | `custom-fields`: createField, listProjectFields |
| PATCH | `/api/projects/[id]/fields/[fieldId]` | **none** (public by design) | `custom-fields`: updateField |
| GET | `/api/projects/[id]/fields/csv` | **none** (public by design) | `custom-fields-export`: projectFieldsCsv |
| GET, POST | `/api/projects/[id]/milestones` | requireTeamWork | `features`: assertFeatureOn<br>`org-day`: orgTimeZone<br>`milestones`: createMilestone, listMilestones, milestoneInput |
| GET, POST | `/api/projects/[id]/rules` | **none** (public by design) | `task-rules`: createRule, listRules, ruleOptions |
| PATCH, DELETE | `/api/projects/[id]/rules/[ruleId]` | **none** (public by design) | `task-rules`: deleteRule, setRuleActive, updateRule |
| GET | `/api/projects/[id]/rules/log` | **none** (public by design) | `task-rules`: readLog |
| GET | `/api/projects/[id]/timeline` | requireTeamWork | `timeline`: getProjectTimeline |
| GET | `/api/push/key` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST, DELETE | `/api/push/subscribe` | activeOrgCtx | `integrations`: activeOrgCtx |
| GET, POST | `/api/reminders` | requireActor | `reminders`: createReminder, listMyReminders<br>`org-day`: orgTimeZone |
| PATCH, DELETE | `/api/reminders/[id]` | requireActor | `reminders`: dismissReminder, snoozeReminder |
| GET | `/api/rewards/totals` | requireActor | `rewards`: openRewardTotals |
| GET | `/api/rt` | requireActor † | — |
| POST | `/api/rt/typing` | requireActor | — |
| POST | `/api/rt/visibility` | requireActor | — |
| GET | `/api/search` | requireUser | `current-space`: currentSpace<br>`team-scope`: loadWorkScope, narrowScope, projectVisibleWhere, scopeSpaceIds, …<br>`files`: searchLibrary<br>`documents`: searchDocuments<br>`features`: isFeatureOn<br>`search-semantic`: semanticHits, SEMANTIC_MESSAGES, SEMANTIC_TASKS<br>`search-embeddings`: mergeHits |
| GET, PATCH, POST | `/api/settings/features` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`features`: applyFeaturePreset, listFeatures, setFeature |
| GET | `/api/settings/server-health` | activeOrgCtx | `integrations`: activeOrgCtx<br>`server-health`: serverHealth |
| POST | `/api/site-guide/step` | requireActor † | `site-guide`: guideStep |
| GET | `/api/spaces/[id]/settings` | requireActor | `space-settings`: spaceSettingsFor |
| GET | `/api/spaces/overview` | requireActor | `space-manage`: spacesScreenFor |
| GET | `/api/spaces/unplaced` | requireActor | `move-to-space`: listUnplaced |
| POST | `/api/spaces/unplaced/move` | requireActor | `move-to-space`: moveSchema, moveToSpace |
| GET, POST | `/api/stories` | requireActor | `stories`: assertStoriesDoor, createStory, storiesFeed |
| DELETE | `/api/stories/[id]` | requireActor | `stories`: deleteStory |
| GET | `/api/stories/[id]/media` | requireActor | `stories`: openStoryMedia |
| POST | `/api/stories/[id]/view` | requireActor | `stories`: markStoryViewed |
| GET | `/api/stories/[id]/viewers` | requireActor | `stories`: storyViewers |
| GET, POST | `/api/system-tokens` | requireActor | `system-tokens`: createSystemToken, listSystemTokens<br>`api-tokens`: TOKEN_EXPIRY_DAYS |
| DELETE | `/api/system-tokens/[id]` | requireActor | `system-tokens`: revokeSystemToken |
| GET, POST | `/api/tasks` | requireWorkspace | `team-scope`: teamFilterInSpace<br>`tasks`: createTask, listTasks<br>`org-day`: orgTimeZone<br>`n8n`: dispatchEvent<br>`rewards`: rewardsVisibleTo<br>`reward-input`: rewardBodySchema, toRewardRequest |
| GET, PATCH, DELETE | `/api/tasks/[id]` | requireTaskAccess | `team-scope`: loadWorkScope, taskVisibleWhere, userSeesProject<br>`tasks`: updateTask, deleteTask<br>`active-people`: assertActiveAssignee<br>`org-day`: orgTimeZone<br>`rewards`: rewardsVisibleTo, setReward<br>`reward-input`: rewardBodySchema, toRewardRequest |
| POST, GET | `/api/tasks/[id]/comments` | requireTeamWork ‡ | `n8n`: dispatchEvent |
| PATCH, DELETE | `/api/tasks/[id]/comments/[commentId]` | requireTeamWork ‡ | — |
| POST | `/api/tasks/[id]/complete` | requireTeamWork | `tasks`: setTaskCompletion<br>`n8n`: dispatchEvent |
| GET | `/api/tasks/[id]/fields` | **none** (public by design) | `custom-fields`: readTaskFields |
| PUT | `/api/tasks/[id]/fields/[fieldId]` | **none** (public by design) | `custom-fields`: setTaskFieldValue |
| GET, POST | `/api/tasks/[id]/links` | requireTaskAccess | `features`: assertFeatureOn<br>`task-links`: addTaskLink, listTaskLinks |
| DELETE | `/api/tasks/[id]/links/[linkId]` | requireTaskAccess | `features`: assertFeatureOn<br>`task-links`: removeTaskLink |
| POST | `/api/tasks/[id]/move` | requireTeamWork | `tasks`: moveTask<br>`n8n`: dispatchEvent |
| POST | `/api/tasks/[id]/pin` | requireTaskAccess | `rewards`: setPinned |
| GET, PUT, DELETE | `/api/tasks/[id]/recurrence` | requireTaskAccess | `task-recurrence`: getRecurrence, setRecurrence, stopRecurrence |
| POST | `/api/tasks/[id]/request/accept` | requireTaskAccess | `task-assign`: answerAssignRequest |
| POST | `/api/tasks/[id]/request/return` | requireTaskAccess | `task-assign`: answerAssignRequest |
| POST | `/api/tasks/[id]/reward` | requireTaskAccess | `rewards`: setReward<br>`reward-input`: rewardBodySchema, toRewardRequest<br>`org-day`: orgTimeZone |
| POST | `/api/tasks/[id]/reward/award` | requireTaskAccess | `rewards`: awardReward |
| POST | `/api/tasks/[id]/reward/cancel` | requireTaskAccess | `rewards`: cancelReward |
| GET | `/api/tasks/[id]/sheet` | requireActor | `task-sheet`: taskSheetFor |
| GET, POST | `/api/tasks/[id]/steps` | **none** (public by design) | `task-steps`: addStep, listSteps |
| PATCH, DELETE | `/api/tasks/[id]/steps/[stepId]` | **none** (public by design) | `task-steps`: deleteStep, updateStep |
| GET | `/api/tasks/[id]/time` | **none** (public by design) | `time-tracking`: taskTimeCard |
| POST | `/api/tasks/[id]/time/manual` | **none** (public by design) | `time-tracking`: addManualEntry |
| POST | `/api/tasks/[id]/time/start` | **none** (public by design) | `time-tracking`: startTimer |
| GET, POST | `/api/tasks/bulk-assign` | activeOrgCtx | `integrations`: activeOrgCtx<br>`bulk-assign`: bulkAssign, bulkAssignSchema, listOpenTasks |
| GET, POST | `/api/team-development/criteria` | requireActor | `team-criteria`: addCriterion, criterionInputSchema, listCriteria |
| PATCH | `/api/team-development/criteria/[id]` | requireActor | `team-criteria`: criterionPatchSchema, updateCriterion |
| PATCH | `/api/team-development/goals/[id]` | requireActor | `team-plans`: goalPatchSchema, updateGoal |
| POST | `/api/team-development/goals/[id]/apply` | requireActor | `team-plans`: applyGoal |
| GET | `/api/team-development/home` | requireActor | `team-people`: loadDevelopmentHome, periodChoicesFor |
| GET | `/api/team-development/lines` | requireActor | `team-lines`: loadStructure |
| PUT | `/api/team-development/lines/[userId]` | requireActor | `team-lines`: setSupervisor, setSupervisorSchema |
| PATCH | `/api/team-development/notes/[id]` | requireActor | `team-plans`: setNoteShared |
| GET | `/api/team-development/people` | requireActor | `team-score`: loadScoreTable<br>`team-score-io`: periodKind |
| GET | `/api/team-development/people/[id]` | requireActor | `team-people`: loadPersonHeader, periodChoicesFor |
| GET, POST | `/api/team-development/people/[id]/goals` | requireActor | `team-plans`: createGoal, goalInputSchema, listGoals |
| GET, POST | `/api/team-development/people/[id]/notes` | requireActor | `team-plans`: addNote, listNotes, noteInputSchema |
| GET, PUT | `/api/team-development/people/[id]/reviews` | requireActor | `team-reviews`: listReviews, reviewInputSchema, saveReview |
| GET | `/api/team-development/people/[id]/score` | requireActor | `team-score`: loadPersonScore<br>`team-score-io`: periodKind |
| GET, PUT | `/api/team-development/people/[id]/skills` | requireActor | `team-skills`: loadPersonSkills, personSkillSchema, setPersonSkill |
| GET | `/api/team-development/people/[id]/skills/history` | requireActor | `team-skills`: loadSkillHistory |
| GET | `/api/team-development/people/csv` | requireActor | `team-score`: loadScoreTable<br>`team-score-io`: periodKind, scoreTableCsv |
| PATCH | `/api/team-development/reviews/[id]` | requireActor | `team-reviews`: advanceReview, reviewStatusSchema |
| GET, POST | `/api/team-development/skills` | requireActor | `team-skills`: createSkill, listSkills, skillInputSchema |
| PATCH | `/api/team-development/skills/[id]` | requireActor | `team-skills`: skillPatchSchema, updateSkill |
| GET | `/api/team-development/skills/matrix` | requireActor | `team-skills`: loadSkillMatrix |
| GET | `/api/team-development/skills/matrix/csv` | requireActor | `team-skills`: loadSkillMatrix, skillMatrixCsv |
| GET, PUT | `/api/team-development/weights` | requireActor | `team-score`: getWeights, setWeights, weightsSchema |
| PATCH, DELETE | `/api/tickets/[id]` | activeOrgCtx | `integrations`: activeOrgCtx<br>`tickets`: deleteTicket, updateTicket, updateTicketSchema |
| PATCH, DELETE | `/api/tickets/[id]/comments/[commentId]` | activeOrgCtx | `integrations`: activeOrgCtx<br>`tickets`: deleteTicketComment, editTicketComment, ticketCommentSchema |
| GET, POST | `/api/tickets/[id]/detail` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`tickets`: addTicketComment, ticketCommentSchema, ticketDetail<br>`departments`: ticketTaskView |
| POST | `/api/tickets/[id]/task` | activeOrgCtx | `integrations`: activeOrgCtx<br>`production`: sourceTaskSchema<br>`departments`: ticketToTask |
| GET | `/api/tickets/instant` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`tickets`: listInstantTickets |
| GET | `/api/tickets/mine` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`tickets`: myTickets |
| GET, PUT | `/api/tickets/problem-settings` | requireActor | `problem-settings`: problemSettingsSchema, readProblemSettings, saveProblemSettings |
| PATCH, DELETE | `/api/time/[id]` | **none** (public by design) | `time-tracking`: deleteEntry, updateEntry |
| GET | `/api/time/me` | **none** (public by design) | `time-tracking`: myTimeToday |
| GET | `/api/time/report` | **none** (public by design) | `time-tracking`: timeReport |
| POST | `/api/time/stop` | **none** (public by design) | `time-tracking`: stopTimer |
| GET | `/api/today` | requireActor | `today-app`: todayForApp |
| PATCH | `/api/topics/[id]` | activeOrgCtx | `integrations`: activeOrgCtx |
| POST | `/api/uploads` | requireActor | `guest-guard`: assertNotGuest |
| GET, PUT, DELETE | `/api/uploads/[id]` | requireActor | — |
| POST | `/api/uploads/[id]/finish` | requireActor | `guest-guard`: assertNotGuest |
| GET | `/api/users/[id]` | requireActor | `users`: getProfileForViewer |
| GET | `/api/v1/boards` | **none** (public by design) † | `api-door`: authenticateDoor, doorListBoards |
| GET | `/api/v1/boards/[id]/tasks` | **none** (public by design) † | `api-door`: authenticateDoor<br>`api-door-work`: doorBoardTasks |
| POST | `/api/v1/command/orders` | **none** (public by design) † | `api-door`: authenticateDoor<br>`command-door`: doorCommandOrder |
| GET | `/api/v1/command/snapshot` | **none** (public by design) † | `api-door`: authenticateDoor<br>`command-door`: doorCommandSnapshot |
| POST, GET | `/api/v1/ideas` | **none** (public by design) † | `api-door`: authenticateDoor, doorCreateIdea, doorListIdeas, idempotencyKeyOf |
| GET | `/api/v1/people/stats` | **none** (public by design) † | `api-door`: authenticateDoor<br>`api-door-work`: doorPeopleStats |
| POST, GET | `/api/v1/tasks` | **none** (public by design) † | `api-door`: authenticateDoor, doorCreateTask, doorListTasks, idempotencyKeyOf |
| GET | `/api/v1/tasks/[id]` | **none** (public by design) † | `api-door`: authenticateDoor<br>`api-door-work`: doorReadTask |
| GET | `/api/v1/tasks/[id]/activity` | **none** (public by design) † | `api-door`: authenticateDoor<br>`api-door-work`: doorTaskActivity |
| POST | `/api/v1/tasks/[id]/comments` | **none** (public by design) † | `api-door`: authenticateDoor, idempotencyKeyOf<br>`api-door-work`: doorCommentTask |
| POST | `/api/v1/tasks/[id]/move` | **none** (public by design) † | `api-door`: authenticateDoor, idempotencyKeyOf<br>`api-door-work`: doorMoveTask |
| GET | `/api/v1/tasks/changes` | **none** (public by design) † | `api-door`: authenticateDoor<br>`api-door-work`: doorTaskChanges, parseChangesCursor |
| POST | `/api/v2/messages` | **none** (public by design) † | `api-door`: idempotencyKeyOf |
| POST | `/api/voice-agent/transcript` | **none** (public by design) † | — |
| POST | `/api/voice-agent/turn` | **none** (public by design) † | — |
| GET, POST | `/api/watch` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`features`: assertFeatureOn<br>`current-space`: currentSpace<br>`watch`: listWatch, startWatch, startWatchSchema |
| GET | `/api/watch/[id]` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`features`: assertFeatureOn<br>`watch`: watchDetail |
| GET | `/api/watch/[id]/conversions` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`features`: assertFeatureOn<br>`watch`: watchDetail |
| POST | `/api/watch/[id]/end` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`features`: assertFeatureOn<br>`watch`: endWatch |
| GET, POST, PATCH | `/api/watch/[id]/remote` | activeOrgCtx | `integrations`: activeOrgCtx<br>`guest-guard`: assertNotGuest<br>`features`: assertFeatureOn<br>`watch`: handOverRemote, handOverSchema, pressRemote, pressSchema, … |
| GET | `/api/watch/home` | requireActor | `features`: assertFeatureOn<br>`watch`: watchHome |
| GET | `/api/work/boards/[id]` | requireActor | `work-app`: boardScreenFor |
| GET | `/api/work/projects` | requireActor | `work-app`: projectsScreenFor |
| GET | `/api/work/projects/[id]` | requireActor | `work-app`: projectScreenFor |
| GET | `/api/work/requests` | requireActor | `features`: assertFeatureOn<br>`work-requests`: requestsScopeHere, workRequestsOf |
| GET, POST | `/api/work/stale` | requireActor | `current-space`: currentSpace<br>`features`: assertFeatureOn<br>`stale-tasks`: staleListFor, sweepStale |
| GET, POST | `/api/work/tasks` | requireActor | `integrations`: activeOrgCtx<br>`current-space`: currentSpace<br>`features`: assertFeatureOn, isFeatureOn<br>`instant-work`: createInboxTask, createInstantTask, inboxSpaceFor<br>`my-work`: workScreenFor<br>`org-day`: orgTimeZone |
| GET | `/api/work/tasks/[id]` | requireActor | `features`: assertFeatureOn<br>`current-space`: currentSpace<br>`my-work`: workTaskPanelFor |
| POST | `/api/work/tasks/[id]/stage` | requireTeamWork | `features`: assertFeatureOn<br>`tasks`: moveTask<br>`n8n`: dispatchEvent |
| GET, POST | `/api/workspaces` | requireUser | `workspaces`: createWorkspace<br>`features`: assertFeatureOn<br>`access`: accessibleWorkspaceIds<br>`current-space`: currentSpace<br>`nav-order`: foreignSpaceOf, overdueBySpace<br>`features`: orgSummaryOf<br>`work-requests`: requestsScopeHere, waitingBySpace, waitingRequestCount |
| GET, PATCH, DELETE | `/api/workspaces/[id]` | requireWorkspace ‡ | `workspaces`: SpaceConflictError, deleteEmptyWorkspace, readWorkspace |
| POST | `/api/workspaces/[id]/archive` | requireActor | `workspaces`: SpaceConflictError<br>`space-manage`: archiveSchema, setSpaceArchived |
| GET, POST | `/api/workspaces/[id]/delete-all` | requireActor | `workspaces`: SpaceConflictError<br>`space-delete`: deleteAllSchema, deleteSpaceWithWork, spaceContents |
| GET, POST, PATCH, DELETE | `/api/workspaces/[id]/members` | requireWorkspace | `workspaces`: SpaceConflictError, canManageHere, changeWorkspaceMembers, listWorkspaceMembers, … |
| GET, POST | `/api/workspaces/[id]/private-tasks` | requireWorkspace | `task-privacy-bulk`: countPublicAssignedTasks, makeAssignedTasksPrivate |
| GET, POST | `/api/workspaces/[id]/teams` | requireWorkspace | `teams`: TeamConflictError, createTeam, listTeams |
| PATCH, DELETE | `/api/workspaces/[id]/teams/[teamId]` | requireWorkspace | `teams`: TeamConflictError, deleteTeam, updateTeam |
| POST | `/api/workspaces/[id]/teams/[teamId]/members` | requireWorkspace | `teams`: setTeamMembers |
| PUT | `/api/workspaces/order` | requireActor | `space-manage`: orderSchema, reorderSpaces |
| GET | `/boards/[id]/trail` | requireActor | `features`: actorFeatureOn<br>`team-scope`: loadWorkScope, projectVisibleWhere |
| GET | `/go` | requireActor | `current-space`: SPACE_COOKIE, spacesOf |
| POST, GET, DELETE | `/mcp` | **none** (public by design) † ‡ | `api-door`: authenticateDoor |
| GET | `/offline` | **none** (public by design) † | — |

## 5. Routes with no guard — and why that is correct

Six of 482. Each one is a door that cannot have a session, or one that is closed.

| Route | Why it has no guard |
|---|---|
| `/api/health` | The liveness probe. Answers `{status, checks:{app,database}}` and nothing else; no data, no identity. |
| `/api/auth/login` | Sign-in itself. Rate-limited (`RateLimitedError`, `login-guard.ts`) and audited; the caller has no session yet by definition. |
| `/api/auth/register` | Asking for a NEW company. Always answers the same 202 (no address enumeration), capped per address and per server (`registration.ts`). |
| `/api/auth/register/confirm` | The one-time link e-mailed by the step above. The token in the body IS the credential. |
| `/api/integrations/n8n/inbound` | Machine door, no session: the caller proves it holds the org's secret with `x-zaki-signature` (HMAC over `timestamp.body`, 5-minute replay window) or the legacy `x-zaki-token`. Org from `x-zaki-org`. |
| `/api/organizations/[id]/join-code` | Retired: answers 410 to every method. It reads nothing and writes nothing. |

Everything else is behind a door. The middleware adds a second line in front of all of them: a write
to `/api/…` must carry an `Origin`/`Sec-Fetch-Site` this app accepts, judged on the canonical path.

## 6. Services → who calls them

`callers` counts the files that import the service (a route, a page, another service). A service with a
high count is a wide surface: changing its signature reaches all of them.

| Service | Lines | Imported by | What it owns |
|---|---|---|---|
| `features` | 87 | 197 | «الميزات» on the server: the company's switches (`Organization.settings.features`), read on every request. |
| `integrations` | 180 | 157 | Connect/disconnect/config changes (org-level assets): the `integrations.manage` capability. |
| `current-space` | 155 | 78 | THE SPACE YOU ARE IN — the owner's decision (2026-10-25, «العزل شامل… كأني بفتح سايت جديد»): entering a space is like opening a separate site. |
| `team-scope` | 299 | 54 | TEAMS INSIDE A SPACE — the one place that says which projects and tasks a person may see. |
| `guest-guard` | 30 | 48 | Org GUESTs are external partners (for example the factory): they see only what is shared with them, never write business data, and never see prices or the staff directory. |
| `org-day` | 26 | 42 | The start of the COMPANY's today — `Organization.timezone`, never the server's clock and never the browser's. |
| `files` | 616 | 30 | no header comment — exports `fileLibrary`, `PENDING_PATH`, `PREVIEWABLE`, `INLINE_TEXT`, `logFile`, … |
| `tasks` | 750 | 28 | no header comment — exports `TASK_INCLUDE`, `assignedTo`, `DEFAULT_BOARD_COLUMNS`, `nextTaskNumber`, `createTask`, … |
| `control-panel` | 514 | 26 | «لوحة التحكم» — THE NUMBERS, for the OWNER alone. |
| `access` | 76 | 21 | Workspace-level isolation — the company's master switch. |
| `owner-assistant-settings` | 398 | 20 | «مساعد المالك» — THE SETTINGS, THE KEY AND THE COUNTERS. |
| `owner-assistant-access` | 29 | 19 | «مساعد المالك» — WHO MAY OPEN IT, in one place. |
| `rewards` | 355 | 19 | «مهمة بمكافأة» — set, award, cancel; and «تثبيت» — pin. |
| `api-door` | 542 | 18 | «الباب» (docs/contracts/workspace-door.v1.md): what System 7 (or any Zaki system holding a token) may do through /api/v1. |
| `cards` | 631 | 18 | «اللوحات» — the cards of a space. |
| `knowledge` | 582 | 18 | «المنتجات» — the company's product sheets (Q1.1): ONE door for the PRODUCT cards of the knowledge space. |
| `time-tracking` | 664 | 17 | «حساب وقت الشغل» — the time people log on tasks (the owner, 2026-10-30: «حساب وقت الشغل: نعم»). |
| `n8n` | 295 | 15 | Events we allow orgs to forward to n8n — the UI shows exactly this list. |
| `approval-access` | 170 | 14 | «طلبات الموافقة» — WHO MAY DO WHAT, in one place. |
| `checkins` | 625 | 14 | «التسجيل اليومي» — a short stand-up per space (the owner's approved backlog, 2026-10-31). |
| `owner-board` | 801 | 14 | «لوحة المالك» — THE NUMBERS. |
| `team-skills` | 302 | 13 | «المهارات» — the company's skills checklist and each person's level in it. |
| `approvals` | 831 | 12 | «طلبات الموافقة» — ask, decide, send back, resubmit, cancel, read. |
| `knowledge-media` | 256 | 12 | Product photos and feedback pictures (Q1.2). |
| `manufacturing-production` | 791 | 12 | «مخزون التصنيع», slice 2 — recipes and production orders. |
| `tickets` | 530 | 12 | IT tickets live inside a department. |
| `custom-fields` | 545 | 11 | «حقول مخصصة» — the custom fields of a project's tasks. |
| `documents` | 465 | 11 | «المستندات» — the text documents of a space. |
| `accounts` | 989 | 10 | The account lifecycle: the owner (and, below him, whoever holds `users.manage`) creates, edits, suspends, reactivates and offboards people, resets passwords and ends sessions. |
| `ideas` | 419 | 10 | Membership context resolved from the idea's own org (shared by API routes). |
| `manufacturing` | 450 | 10 | «مخزون التصنيع» — materials, their unit conversions, suppliers, and what the screens read. |
| `production` | 525 | 10 | Daily production. |
| `space-place` | 30 | 10 | WHERE A SPACE'S OWN THINGS ARE READ (the owner's decision, 2026-10-25: each space is like a separate site) — for the goals, the daily routines, the customers and the opportuniti… |
| `active-people` | 71 | 9 | "Nobody who was suspended or removed still counts." A suspended or offboarded member keeps their OrganizationMember row (history, authorship), so a query that reads that table w… |
| `chat-assistant` | 499 | 9 | «@المساعد» في الدردشة والتوبكس — the owner's assistant as a mentionable participant. |
| `instant-work` | 214 | 9 | «مهمة فورية» (the owner's ask, 2026-10-27: «+ بالمهام ومهمة فورية لشخص محدد مع أولوية»): a task typed in one go — a title, the person, the priority, a day — with no project to p… |
| `owner-assistant-proposals` | 400 | 9 | «مساعد المالك» — PROPOSALS: what the model SUGGESTED, and what happens ONLY when the owner presses «وافق». |
| `task-recurrence` | 210 | 9 | «مهمة متكررة» — a task marked as repeating, and the one series it belongs to. |
| `team-score` | 269 | 9 | «السكور» — a transparent composite per person per period, read from data that already exists. |
| `assistant-provider` | 78 | 8 | «نموذج محلي» — WHICH MODEL ANSWERS, in one place. |
| `card-audit` | 36 | 8 | Every card entry of the audit log starts with this, then the `LogAction` (`card.edited`). |
| `google` | 360 | 8 | Only the files the app itself creates (the library's): a non-sensitive scope, so Google asks for no review and the owner's published app keeps its connection. |
| `manufacturing-ledger` | 528 | 8 | «مخزون التصنيع» — the movements. |
| `owner-board-io` | 78 | 8 | «لوحة المالك» — what comes in (the query string, parsed once, the same for the pages and the routes) and what goes out (the CSV of the people table: exactly the columns on the s… |
| `team-plans` | 259 | 8 | «خطة التطوير» and «ملاحظات ١:١» of one person. |
| `watch` | 390 | 8 | «نتفرّج سوا» — people of a space watch one link together (the owner's ask, 2026-10-26). |
| `workspaces` | 396 | 8 | Spaces (workspaces): who is in one, who may change it. |
| `api-door-work` | 366 | 7 | «الباب»، section 12 of docs/contracts/workspace-door.v1.md: what «الميديا باير» needs so that a person's task there IS its Workspace card (one id, both ways) and the card's log … |
| `approval-forms` | 297 | 7 | «نموذج» — reusable forms that create approval requests. |
| `campaigns` | 310 | 7 | Campaigns live inside a department (marketing calendars). |
| `card-guards` | 45 | 7 | The questions the page inside a card asks about its viewer, answered in one place. |
| `departments` | 333 | 7 | The departments area is the company's staff directory (who works where, with which job title), so org GUESTs get 403 on every function here, read or write. |
| `last-seen` | 124 | 7 | «آخر ظهور» — WHO MAY SEE WHEN SOMEBODY WAS LAST AT THEIR SCREEN (the owner, 2026-10-31: «بدي كمان احط آخر ظهور للأعضاء»). |
| `task-assign` | 272 | 7 | GIVING A TASK BY RANK (the owner's decision, 2026-10-30; the pure rule is `policy/assign-rank.ts`). |
| `task-steps` | 160 | 7 | «خطوات» — the short checklist inside a task. |
| `team-criteria` | 109 | 7 | «معايير التقييم» — the criteria a reviewer rates 1-5: the five the owner named (جودة الشغل، الالتزام بالمواعيد، التعاون، المبادرة، التواصل), which the owner may rename, add to (… |
| `approval-input` | 79 | 6 | What a request body says about an approval: the amount as typed (`amount`: "12.5", in the major unit) or already in minor units (`amountMinor`), the currency, the chain, the thi… |
| `botfather` | 526 | 6 | «بوت فاذر» — the system chat where the owner and the admins make bots (docs/contracts/bots.md), like Telegram's. |
| `checkins-space` | 18 | 6 | The space a check-in request is about: the one the request names (`workspaceId`, which the guards in src/server/services/checkins.ts check against the person), or else the space… |
| `my-work` | 604 | 6 | The company's zone as the person's My Work page reads it: the first company they are an ACTIVE member of. |
| `pinned` | 70 | 6 | «مثبّتة» — the pinned tasks a person may be shown, for the strip at the top of a project and the compact card of «اليوم». |
| `spaces-overview` | 72 | 6 | «كل المساحات» — the owner's and the admins' one look over every space they can open (the owner's decision, 2026-10-25): each space stays a separate site, and this page only coun… |
| `users` | 354 | 6 | no header comment — exports `isAgentAccount`, `updateProfile`, `getProfileForViewer`, `getPublicProfile`, `memberDirectory` |
| `api-tokens` | 222 | 5 | «الباب»: the owner's screen for the tokens (src/components/api-door-card.tsx, under «الأتمتة»). |
| `avatars` | 118 | 5 | A PERSON'S PICTURE (the owner's ask, 2026-10-29: «خيار إن المستخدم يحط صورة بروفايل»). |
| `card-attachments` | 124 | 5 | «المعرض»: a cover picture and an ordered gallery of pictures and files, with captions. |
| `daily-routines` | 286 | 5 | «روتين يومي» — the routines screen: the list, and making, changing, pausing and resuming one. |
| `must-read` | 232 | 5 | «لازم ينقرأ» (Q1.6): an instruction post that people must acknowledge. |
| `nav-order` | 172 | 5 | «ترتيبي» — the person's own order of the menu, kept on the account (`User.navOrder`, one nullable JSON column). |
| `owner-assistant-chat` | 306 | 5 | «مساعد المالك» — THE CONVERSATION. |
| `owner-board-sections` | 85 | 5 | «لوحة المالك» — THE EXTENSION POINT. |
| `reminders` | 169 | 5 | «ذكّرني» — a person's reminder for THEMSELVES (never for somebody else), on a task, on a chat message, or on its own. |
| `search-embeddings` | 278 | 5 | «بحث بالمعنى» — the connector and the pure rules. |
| `sounds` | 70 | 5 | A PERSON'S OWN SOUNDS («إضافة صوت» of the sounds library). |
| `stories` | 240 | 5 | «القصص» on the server. |
| `task-rules` | 306 | 5 | «القواعد التلقائية» — the if-then rules of a project: who defines them, what a saved rule may name, and the log. |
| `team-lines` | 157 | 5 | «الهيكل» — who answers to whom. |
| `team-reviews` | 209 | 5 | «التقييمات» — what the owner and the supervisors write about a person for a period. |
| `teams` | 234 | 5 | TEAMS INSIDE A SPACE — who is in which team, and which project belongs to which (the reading rule is in team-scope.ts). |
| `telegram` | 299 | 5 | Validates a bot token by calling getMe. |
| `voice-transcript` | 340 | 5 | «كتابة نص الرسالة الصوتية» — the text of a voice note, written by a speech-to-text service the owner runs on his OWN machine. |
| `work-app` | 291 | 5 | M2 N3 — what the projects pages show, read ONCE for the page and for the phone's doors (the way `taskSheetFor` serves the task page and `/api/tasks/[id]/sheet`). |
| `calendar-feed` | 331 | 4 | «اشتراك التقويم» — a person's private calendar feed. |
| `crm` | 228 | 4 | no header comment — exports `OPPORTUNITY_STAGES`, `createCustomerSchema`, `updateCustomerSchema`, `createOpportunitySchema`, `updateOpportunitySchema`, … |
| `db-backup` | 460 | 4 | «نسخ احتياطي لقاعدة البيانات»: a daily, encrypted copy of the WHOLE database on the owner's own Google Drive. |
| `digest` | 403 | 4 | «شو فاتني؟» — a short catch-up written by the owner's assistant for ONE person, on «اليوم», and «لخّصلي» inside a topic. |
| `gateway-address` | 24 | 4 | The address of the OpenAI-compatible gateway, judged with the owner's switch «بوابة نموذج خارجية» (`externalGateway`, off by default). |
| `milestones` | 178 | 4 | «المعالم» — the milestones of a project (the owner, 2026-10-30: the table, the project page's list and the timeline's diamonds all existed and nothing in the repository ever cre… |
| `okr` | 489 | 4 | «الأهداف والنتائج» — the key results of an objective (src/lib/okr.ts holds the arithmetic). |
| `problem-settings` | 136 | 4 | The kinds of problem, the rules and the working hours of «المشاكل تصير تذاكر» (Q1.5): who edits them is «ضبط التصعيد» (`escalation.configure`), a capability that was checked now… |
| `problem-tickets` | 271 | 4 | «🎫 مشكلة» (Q1.5): a ticket made where the message is. |
| `reward-guard` | 39 | 4 | «مهمة بمكافأة» — the guard every writer of a task goes through (tasks.ts `updateTask` / `deleteTask` / `createTask`, the reward routes). |
| `reward-input` | 30 | 4 | What a request body says about a reward: the amount as the person typed it (`amount`: "12.5", in the major unit) or already in minor units (`amountMinor`), the currency (optiona… |
| `search-embed-index` | 314 | 4 | «بحث بالمعنى» — WHAT GETS A VECTOR, and when. |
| `space-manage` | 71 | 4 | MANAGING THE SPACES FROM «كل المساحات» (the owner's asks, 2026-10-26): put them in order by dragging, archive one (it leaves every list — the switcher, the overview, search by s… |
| `team-people` | 125 | 4 | «الأداء والتطوير» — the front door: the people the viewer reads, and the header of one person's file. |
| `views` | 596 | 4 | Zones already warned about, per organization, so a bad stored zone is logged once and not on every request. |
| `work-requests` | 493 | 4 | «الطلبات» (W1.4) — ONE inbox for everything that waits for a decision. |
| `calendar` | 125 | 3 | The calendar's data logic, taken out of the page so it can be tested with an injected `now`. |
| `desks` | 94 | 3 | The facts the pages «الحملات», «الأقسام» and «الروتين اليومي» read on the server before they draw (src/app/(app)/campaigns, departments, production): who the person is to these … |
| `image-ocr` | 304 | 3 | «قراءة نص الصور» — the words inside a picture (a chat image, a library image), read by a vision model the owner runs himself, kept, and found by search. |
| `mail-to-task` | 486 | 3 | «بريد يصير مهمة» — the company's mailbox is read by the app and each new mail becomes ONE task. |
| `manufacturing-reports` | 166 | 3 | «مخزون التصنيع», slice 2 — the reports. |
| `member-rules` | 184 | 3 | The rank rules of account management, in ONE place, as pure functions with no database and no server-only import — so the members screen can offer exactly what the server allows… |
| `order-state` | 120 | 3 | AN ORDER'S STATE (Q1.4): what the chip and the «/طلب» card show. |
| `org-members` | 304 | 3 | Organization members: the rank rules of account management and the roster. |
| `owner-assistant-names` | 85 | 3 | «مساعد المالك» — PUTTING THE REAL NAMES BACK, for the owner's eyes only. |
| `registration` | 126 | 3 | Opening a company is open to anyone (owner's decision 23/10), behind three guards: The address is checked. |
| `sessions` | 159 | 3 | C4.2 — the person's signed-in devices (`UserSession`), the one place that reads and writes them. |
| `space-figures` | 50 | 3 | THE per-space task numbers — ONE function (B4): «كل المساحات» (`/spaces`), the control panel's report «حسب المساحة», the overview's insight about late work, the number beside ev… |
| `stale-tasks` | 369 | 3 | W1.9 «مهام قديمة» — the review list of open tasks nobody touched for N days, for the people who run a space, with bulk actions that go through the services that already exist (`… |
| `system-tokens` | 74 | 3 | «الإعدادات ← توكنات الأنظمة» (W1): the OWNER's page for the tokens of the systems that call Zaki Workspace (first: «الميديا باير»). |
| `team-score-io` | 28 | 3 | `?kind=` as a period kind (anything else: the month). |
| `today` | 339 | 3 | «اليوم» — everything the Today page shows, in one call (`getToday(actor)`), so the page decides nothing. |
| `analytics` | 67 | 2 | Numbers behind the analytics page. |
| `analytics-scope` | 39 | 2 | «التقارير» of the person (src/components/control-panel/sections/analytics-report.tsx and the phone's GET /api/analytics): the company's numbers over the spaces the person can op… |
| `app-sign-in` | 55 | 2 | «ادخل من المتصفح»: the site's half of the desktop program's sign-in (src/lib/app-sign-in.ts says the whole story). |
| `assistant-chat` | 73 | 2 | «المساعد» كجهة اتصال — the assistant as a name in the chat's people lists, with a private conversation of its own for each person. |
| `bots` | 327 | 2 | «بوت فاذر» — the bots of a company (docs/contracts/bots.md). |
| `card-links` | 106 | 2 | What the card was turned into: the tasks made from it («حوّلها لمهمة») and the topic it was sent to («أرسل»). |
| `card-notes` | 113 | 2 | «الملاحظات» (the card's thread). |
| `card-page` | 47 | 2 | The page inside a card, as ONE read: the card, what the viewer may do on it, the stars, the gallery. |
| `card-ratings` | 58 | 2 | «التقييم» (the first of the two systems): stars 1 to 5 from the people of the space, one per person per card, changeable. |
| `card-revisions` | 91 | 2 | «الإصدارات»: the snapshots every saved edit left behind (written by `saveCardEdit`, never changed or removed: the table refuses an UPDATE). |
| `chat-prefs` | 83 | 2 | C3a.2 — the person's own chat preferences, kept on their account (`User.chatPrefs`, one nullable JSON column; the schema is `src/lib/chat/prefs.ts`). |
| `command-door` | 208 | 2 | «مركز القيادة» (docs/contracts/command-door.v1.md): the one read door and the one narrow write door of Zaki Command. |
| `credentials` | 64 | 2 | Account credentials as pure functions (no database): what a username may look like, the password policy, and the temporary passwords the owner hands to a new or reset account. |
| `daily-routine-spawn` | 108 | 2 | «روتين يومي» — how a routine's card of one day is born, and what stops a routine. |
| `gateway-env` | 39 | 2 | «بوابة ثابتة من السيرفر» — the gateway of the owner's assistant, fixed by VARIABLES of the server instead of typed on a screen. |
| `goals` | 307 | 2 | no header comment — exports `periodWindow`, `goalSchema`, `goalStatus`, `listGoals`, `createGoal`, … |
| `image-ocr-route` | 23 | 2 | The answer of «اقرا النص» for both doors (a library file, a chat attachment): the body may say `{ "again": true }` («اقرا من جديد»). |
| `message-translate` | 183 | 2 | «ترجمة رسالة» — one tap turns a text message into Arabic (or, when it is mostly Arabic, into English). |
| `move-to-space` | 106 | 2 | «انقل لمساحة» (the plan, 2026-10-25: each space is like a separate site). |
| `oms-link` | 151 | 2 | «ربط نظام الطلبات» — the card under «التكاملات» (Q1.0). |
| `onboarding` | 88 | 2 | The one-time onboarding every account goes through (the owner creates accounts with a temporary password and nobody has accepted the transparency notice yet): choose your own pa… |
| `orgs` | 154 | 2 | no header comment — exports `JOIN_CODE_ALPHABET`, `generateJoinCode`, `registrationOpen`, `registerOrganization`, `canManageOrg` |
| `owner-assistant-data` | 124 | 2 | «مساعد المالك» — WHAT THE MODEL MAY LEARN FROM, as raw material for `buildContext` (src/server/ai/redact.ts). |
| `permission-templates` | 81 | 2 | «قوالب» (A1.1, switch `permissionTemplates`): the company's templates and how one is applied. |
| `project-created` | 15 | 2 | «أنشأها فلان · 25 تشرين الثاني 14:30» for a project the caller already reads (an older project, or one the system made, has no maker: its date alone). |
| `recurrence-spawn` | 227 | 2 | «مهمة متكررة» — how ONE occurrence of a series is born, shared by the job runner (mode «حسب الجدول») and by the completion path (mode «عند الإنجاز»), so there is exactly one way… |
| `space-settings` | 68 | 2 | «إعدادات المساحة» as one answer (A2.2): who the person is to the space (`facts`), the tabs they are offered, and what the read-only tabs show — the space's name, description, em… |
| `storage` | 300 | 2 | THE STORAGE OF THE COMPANY'S FILES — what the owner sees and does about the server's disk filling up (his decision, 2026-11-01). |
| `task-links` | 173 | 2 | «التبعيات» — the links between two tasks (the owner, 2026-10-30: the table existed and nothing wrote it). |
| `task-sheet` | 237 | 2 | What the viewer may do with a pending request to give the task to somebody of a higher rank. |
| `ticket-chat` | 40 | 2 | A ticket made from a message tells its conversation (Q1.5): `ticket.changed` (ids only) so the chip under the message refreshes, and when the ticket is RESOLVED a reply to the o… |
| `time-section` | 50 | 2 | «الوقت المسجّل» — ONE section for two screens: the owner board's people table (registered in `BOARD_SECTIONS`) and the number beside a person's score (registered in `SCORE_SECTI… |
| `timeline` | 77 | 2 | Microsoft-Project-style timeline data for one project: dated tasks become bars, milestones become diamonds, undated tasks are reported separately. |
| `today-app` | 89 | 2 | «اليوم» FOR THE PHONE (M2 N2): the very service calls the page makes (src/app/(app)/page.tsx, its newer shape `simpleToday`), for the space the person is in — nothing computed t… |
| `today-dashboard` | 248 | 2 | The smart cards of «اليوم» — a few numbers, each over what the person may already see. |
| `usernames` | 49 | 2 | A free sign-in name made from a person's name: the suggestion itself, or the first of «name2», «name3»… nobody has. |
| `voice-server` | 79 | 2 | THE VOICE PROGRAM ON THE OWNER'S SERVER as a place for «اكتب النص»: where it is and what it says about itself right now. |
| `zaki-ai` | 171 | 2 | «ذكي أي أي» — THE OWNER'S OWN AI AGENT, connected to the system, and the one question the control panel asks about it: «is it connected?». |
| `ai-settings` | 30 | 1 | THE AI CONNECTION — ONE PLACE (A2.1). |
| `assistant-work` | 107 | 1 | «المساعد» يعرف شغلك — the work picture the assistant contact gets with every question asked in a person's OWN conversation. |
| `bot-webhooks` | 136 | 1 | «بوت فاذر» — the webhook of a bot (docs/contracts/bots.md): the messages that ADDRESS a bot are sent to its address, signed. |
| `bulk-assign` | 145 | 1 | «نقل أو فكّ المهام المفتوحة»: when a person leaves, their OPEN cards (not archived, not completed, not in a finished column) are listed and handed to somebody else, or unassigne… |
| `card-log` | 92 | 1 | «السجل»: a read-only timeline made of the AuditLog rows written about this card. |
| `card-status` | 32 | 1 | «حالة الاعتماد» (the second of the two systems): مسودة → قيد المراجعة → معتمدة → مؤرشفة, set by a moderator of the space or the OWNER. |
| `checkins-section` | 27 | 1 | «التسجيل اليومي» as a section of the team score: how many days a person answered in the period and the run of answered days. |
| `custom-fields-export` | 74 | 1 | «حقول مخصصة» — the project's values as a CSV file. |
| `department-space` | 93 | 1 | EVERY DEPARTMENT HAS ITS SPACE (the owner's decision, 2026-10-25: each space is like a separate site). |
| `first-steps` | 106 | 1 | The first-steps card («خطواتك الأولى») computed from REAL data for the signed-in actor: nothing is stored about "progress" - a step is done because the rows say so (a theme chos… |
| `landing` | 13 | 1 | N1.8 — does «/» alone send this person to the chat? |
| `local-model` | 65 | 1 | «اختبر الاتصال» — the button of the local model's settings. |
| `manufacturing-proof` | 36 | 1 | The gate of the file routes for a proof photo of a receipt: it opens ONLY for the people who may read the receipt, that is to say the ledger's own rule and nothing looser than i… |
| `meeting-model-env` | 51 | 1 | «نموذج الاجتماعات» — a FAST model for the meeting assistant only, fixed by VARIABLES of the server (like `gateway-env.ts`). |
| `member-sheet` | 104 | 1 | One person's sheet of «الحسابات والصلاحيات» as the site draws it, decided on the server by the site's OWN functions (`offeredActions`, `permissionAreas`, `capabilityGroups`, `to… |
| `owner-assistant-key-check` | 25 | 1 | «افحص المفتاح»: asks the provider, with the key already saved, whether it still accepts it — ONE request of a few tokens, never counted against the owner's limits. |
| `places-app` | 20 | 1 | The places this person is offered — the site's own map (`buildNav`, the one the (app) layout draws the bottom bar and the side menu from), as plain data for the phone: a key and… |
| `presence-roster` | 104 | 1 | THE PEOPLE DOCK — who works here and who is at their screen right now (the owner's ask, 2026-10-29: «المستخدمين ظاهرين على زاوية الموقع تحت وكل واحد جنبه علامة خضراء أونلاين»). |
| `registration-mail` | 38 | 1 | The two e-mails of «افتح شركة جديدة» (src/server/services/registration.ts), as pure text. |
| `reporting-line` | 31 | 1 | Everybody BELOW a person in the reporting line of ONE company (`OrganizationMember.managerId`, transitive, ACTIVE people only), as user ids. |
| `search-semantic` | 191 | 1 | «بحث بالمعنى» — THE QUESTION. |
| `server-health` | 90 | 1 | «حال السيرفر» — a read-only look at how hard the box is working, for the OWNER alone (the one who can switch «وضع التوفير»). |
| `site-guide` | 140 | 1 | «المرشد» — ONE STEP of the guide. |
| `space-delete` | 117 | 1 | DELETING A SPACE WITH ALL ITS WORK (the owner's decision, 2026-10-26: «كلها مع شغلها»). |
| `task-privacy-bulk` | 38 | 1 | «خلّي المهام المسندة المفتوحة خاصة»: one click for the whole space (P0.2). |
| `task-rules-hook` | 43 | 1 | THE DOOR BETWEEN A TASK EVENT AND THE PROJECT'S RULES («القواعد التلقائية»). |
| `task-rules-run` | 301 | 1 | THE ENGINE OF «القواعد التلقائية»: what happens when a task event meets a rule. |
| `team-score-sections` | 20 | 1 | «السكور» — THE EXTENSION POINT. |
| `ticket-escalation` | 73 | 1 | Waiting and escalation of the tickets «🎫 مشكلة» made (Q1.5). |
| `approval-notify` | 128 | 0 | The bell of «طلبات الموافقة». |
| `manufacturing-access` | 107 | 0 | «مخزون التصنيع» — WHO MAY DO WHAT, in one place. |
| `manufacturing-costing` | 114 | 0 | «مخزون التصنيع» — reads the lots and movements of a material and turns them into its POSITION (balance, value of what has a price, the stock that has none, and the lots as first… |
| `manufacturing-order-cost` | 158 | 0 | «مخزون التصنيع», slice 3 — what an order TOOK and what it cost, read from the ledger, and the freezing of that cost once the order is completed. |
| `task-rules-guards` | 57 | 0 | THE QUESTIONS A RULE ASKS ABOUT PEOPLE AND PLACES («القواعد التلقائية») — one place, asked twice: when a rule is SAVED (the admin's screen) and again every time it RUNS (what wa… |

## 7. Models → who writes them

Only `.create`, `.update`, `.upsert` and `.delete` are counted — that is the code that changes a row.
A model written from more than one place is listed with all of them: those are the places a new rule has
to be added to, and the places a bug can leave the row half-written.

| Model | Writes | Written by (file: calls) |
|---|---|---|
| `User` | 28 | `server/services/bots.ts`: 5<br>`server/services/accounts.ts`: 3<br>`server/chat/dm-merge.ts`: 2<br>`server/services/avatars.ts`: 2<br>+14 more |
| `UserSession` | 7 | `server/services/sessions.ts`: 6<br>`app/api/me/logout-everywhere/route.ts`: 1 |
| `Department` | 5 | `server/services/departments.ts`: 3<br>`server/services/accounts.ts`: 1<br>`server/services/space-delete.ts`: 1 |
| `Ticket` | 7 | `server/services/tickets.ts`: 4<br>`server/chat/make-work.ts`: 1<br>`server/services/accounts.ts`: 1<br>`server/services/problem-tickets.ts`: 1 |
| `TicketComment` | 3 | `server/services/tickets.ts`: 3 |
| `TicketActivity` | 10 | `server/services/tickets.ts`: 6<br>`server/services/ticket-escalation.ts`: 2<br>`server/services/accounts.ts`: 1<br>`server/services/ticket-chat.ts`: 1 |
| `Campaign` | 4 | `server/services/campaigns.ts`: 3<br>`server/services/accounts.ts`: 1 |
| `CampaignItem` | 4 | `server/services/campaigns.ts`: 4 |
| `Routine` | 7 | `server/services/production.ts`: 4<br>`server/services/accounts.ts`: 1<br>`server/services/move-to-space.ts`: 1<br>`server/services/space-delete.ts`: 1 |
| `RoutineLog` | 2 | `server/services/production.ts`: 2 |
| `Goal` | 6 | `server/services/goals.ts`: 3<br>`server/services/move-to-space.ts`: 1<br>`server/services/okr.ts`: 1<br>`server/services/space-delete.ts`: 1 |
| `DepartmentMember` | 3 | `server/services/departments.ts`: 2<br>`server/services/accounts.ts`: 1 |
| `StoredFile` | 20 | `server/services/files.ts`: 7<br>`server/chat/link-preview.ts`: 2<br>`server/services/knowledge-media.ts`: 2<br>`server/chat/attachments.ts`: 1<br>+8 more |
| `FileText` | 1 | `server/services/image-ocr.ts`: 1 |
| `Story` | 2 | `server/services/stories.ts`: 2 |
| `StoryView` | 1 | `server/services/stories.ts`: 1 |
| `Conversation` | 40 | `server/chat/topics.ts`: 6<br>`server/chat/dm-merge.ts`: 5<br>`server/chat/dm.ts`: 5<br>`server/chat/messages.ts`: 4<br>+15 more |
| `TopicGroup` | 6 | `server/chat/groups.ts`: 4<br>`server/chat/group-picture.ts`: 2 |
| `TopicGroupMember` | 3 | `server/chat/groups.ts`: 3 |
| `ConversationMember` | 32 | `server/chat/topics.ts`: 6<br>`server/chat/dm-merge.ts`: 5<br>`server/chat/dm.ts`: 5<br>`server/chat/groups.ts`: 4<br>+8 more |
| `ChatMessage` | 21 | `server/chat/messages.ts`: 7<br>`server/chat/dm-merge.ts`: 2<br>`server/chat/link-preview.ts`: 2<br>`server/services/botfather.ts`: 2<br>+7 more |
| `LinkPreview` | 3 | `server/chat/link-preview.ts`: 3 |
| `ScheduledChatMessage` | 8 | `server/chat/scheduled.ts`: 5<br>`server/chat/dm-merge.ts`: 2<br>`server/jobs/chat-scheduled.ts`: 1 |
| `ChatReaction` | 4 | `server/chat/messages.ts`: 2<br>`server/services/must-read.ts`: 2 |
| `ChatMessageHidden` | 1 | `server/chat/hidden-messages.ts`: 1 |
| `Poll` | 3 | `components/chat/composer/poll-dialog.tsx`: 1<br>`components/chat/v2/composer/poll-form-tg.tsx`: 1<br>`server/chat/polls.ts`: 1 |
| `PollOption` | 1 | `server/chat/polls.ts`: 1 |
| `PollVote` | 2 | `server/chat/polls.ts`: 2 |
| `ChatChecklistItem` | 4 | `server/chat/checklists.ts`: 4 |
| `UserChatOrder` | 9 | `server/chat/read-state.ts`: 4<br>`server/chat/order.ts`: 3<br>`server/chat/dm-merge.ts`: 2 |
| `MessageRevision` | 1 | `server/chat/messages.ts`: 1 |
| `MessageNote` | 1 | `server/chat/messages.ts`: 1 |
| `MessageAttachment` | 5 | `server/chat/messages.ts`: 4<br>`server/chat/attachments.ts`: 1 |
| `SavedGif` | 3 | `server/chat/gifs.ts`: 3 |
| `RealtimeEvent` | 2 | `server/chat/moderation.ts`: 1<br>`server/realtime/emit.ts`: 1 |
| `Whiteboard` | 4 | `server/chat/dm-merge.ts`: 2<br>`server/chat/whiteboard.ts`: 2 |
| `Call` | 17 | `server/calls/minutes.ts`: 6<br>`server/calls/calls.ts`: 4<br>`server/calls/transcripts.ts`: 4<br>`server/chat/dm-merge.ts`: 2<br>+1 more |
| `CallTranscriptLine` | 2 | `server/calls/transcripts.ts`: 2 |
| `CallPerson` | 7 | `server/calls/calls.ts`: 5<br>`server/calls/ring-state.ts`: 2 |
| `PushSubscription` | 6 | `server/calls/push.ts`: 5<br>`app/api/me/logout-everywhere/route.ts`: 1 |
| `AppDevice` | 8 | `server/devices/devices.ts`: 4<br>`server/calls/phone-push.ts`: 3<br>`app/api/me/logout-everywhere/route.ts`: 1 |
| `AppSignInCode` | 4 | `server/services/app-sign-in.ts`: 4 |
| `WatchSession` | 4 | `server/services/watch.ts`: 4 |
| `Organization` | 13 | `server/services/features.ts`: 2<br>`server/services/google.ts`: 2<br>`app/api/organizations/[id]/route.ts`: 1<br>`server/calls/ring-state.ts`: 1<br>+7 more |
| `OrganizationMember` | 8 | `server/services/accounts.ts`: 4<br>`server/services/bots.ts`: 1<br>`server/services/last-seen.ts`: 1<br>`server/services/org-members.ts`: 1<br>+1 more |
| `Workspace` | 9 | `server/services/department-space.ts`: 2<br>`server/services/space-manage.ts`: 2<br>`server/services/workspaces.ts`: 2<br>`app/api/workspaces/[id]/route.ts`: 1<br>+2 more |
| `WorkspaceMember` | 17 | `server/services/accounts.ts`: 6<br>`server/services/workspaces.ts`: 5<br>`server/services/department-space.ts`: 3<br>`server/chat/hq.ts`: 2<br>+1 more |
| `Team` | 8 | `server/services/teams.ts`: 4<br>`server/services/accounts.ts`: 3<br>`server/services/workspaces.ts`: 1 |
| `TeamMember` | 6 | `server/services/teams.ts`: 3<br>`server/services/accounts.ts`: 1<br>`server/services/department-space.ts`: 1<br>`server/services/workspaces.ts`: 1 |
| `Project` | 10 | `server/services/accounts.ts`: 2<br>`server/services/instant-work.ts`: 2<br>`app/api/projects/[id]/route.ts`: 1<br>`app/api/projects/route.ts`: 1<br>+4 more |
| `Milestone` | 5 | `server/services/milestones.ts`: 3<br>`server/services/accounts.ts`: 2 |
| `Board` | 4 | `app/api/boards/[id]/route.ts`: 1<br>`app/api/boards/route.ts`: 1<br>`server/services/instant-work.ts`: 1<br>`server/services/production.ts`: 1 |
| `BoardColumn` | 4 | `app/api/boards/[id]/columns/[columnId]/route.ts`: 2<br>`app/api/boards/[id]/columns/route.ts`: 1<br>`app/api/boards/[id]/route.ts`: 1 |
| `TaskCounter` | 1 | `server/services/tasks.ts`: 1 |
| `Task` | 19 | `server/services/tasks.ts`: 5<br>`server/services/rewards.ts`: 4<br>`server/chat/make-work.ts`: 1<br>`server/services/accounts.ts`: 1<br>+8 more |
| `TaskRecurrence` | 7 | `server/services/task-recurrence.ts`: 3<br>`server/jobs/recurrence.ts`: 2<br>`server/services/recurrence-spawn.ts`: 2 |
| `DailyRoutine` | 6 | `server/services/daily-routines.ts`: 4<br>`server/jobs/daily-routines.ts`: 1<br>`server/services/daily-routine-spawn.ts`: 1 |
| `DailyRoutineRun` | 2 | `server/services/daily-routine-spawn.ts`: 2 |
| `TaskStep` | 8 | `server/services/task-steps.ts`: 5<br>`server/chat/checklists.ts`: 2<br>`server/services/recurrence-spawn.ts`: 1 |
| `Reminder` | 5 | `server/services/reminders.ts`: 3<br>`server/jobs/reminders.ts`: 2 |
| `TimeEntry` | 5 | `server/services/time-tracking.ts`: 5 |
| `CalendarFeedToken` | 3 | `server/services/calendar-feed.ts`: 3 |
| `TaskAssignRequest` | 2 | `server/services/task-assign.ts`: 2 |
| `TaskCoAssignee` | 4 | `server/services/task-assign.ts`: 2<br>`server/services/accounts.ts`: 1<br>`server/services/teams.ts`: 1 |
| `Label` | 1 | `app/api/labels/route.ts`: 1 |
| `TaskDependency` | 2 | `server/services/task-links.ts`: 2 |
| `TaskComment` | 3 | `app/api/tasks/[id]/comments/[commentId]/route.ts`: 2<br>`app/api/tasks/[id]/comments/route.ts`: 1 |
| `TaskActivity` | 13 | `server/services/tasks.ts`: 5<br>`server/services/task-assign.ts`: 3<br>`app/api/tasks/[id]/comments/route.ts`: 1<br>`server/activity.ts`: 1<br>+3 more |
| `Notification` | 10 | `server/notify.ts`: 3<br>`server/chat/dm-merge.ts`: 2<br>`app/api/notifications/[id]/route.ts`: 1<br>`app/api/notifications/read/route.ts`: 1<br>+3 more |
| `AuditLog` | 71 | `server/services/bots.ts`: 6<br>`server/services/owner-assistant-settings.ts`: 5<br>`server/services/teams.ts`: 5<br>`server/services/approvals.ts`: 4<br>+31 more |
| `Idea` | 6 | `server/services/ideas.ts`: 4<br>`server/services/move-to-space.ts`: 1<br>`server/services/space-delete.ts`: 1 |
| `IdeaVote` | 2 | `server/services/ideas.ts`: 2 |
| `Integration` | 12 | `server/integrations/oms-events.ts`: 4<br>`server/integrations/oms-sync.ts`: 2<br>`server/services/integrations.ts`: 2<br>`server/services/oms-link.ts`: 2<br>+2 more |
| `OmsOrderState` | 2 | `server/integrations/oms-events.ts`: 1<br>`server/services/order-state.ts`: 1 |
| `InboundDelivery` | 3 | `server/jobs/oms-daily-card.ts`: 2<br>`server/integrations/oms-events.ts`: 1 |
| `TelegramChat` | 1 | `server/services/telegram.ts`: 1 |
| `TelegramMessage` | 3 | `server/services/telegram.ts`: 3 |
| `IntegrationEvent` | 5 | `server/door/messages.ts`: 1<br>`server/integrations/oms-events.ts`: 1<br>`server/jobs/oms-daily-card.ts`: 1<br>`server/services/bot-webhooks.ts`: 1<br>+1 more |
| `Customer` | 5 | `server/services/crm.ts`: 3<br>`server/services/move-to-space.ts`: 1<br>`server/services/space-delete.ts`: 1 |
| `Opportunity` | 7 | `server/services/crm.ts`: 3<br>`server/services/move-to-space.ts`: 2<br>`server/services/accounts.ts`: 1<br>`server/services/space-delete.ts`: 1 |
| `PendingRegistration` | 4 | `server/services/registration.ts`: 4 |
| `Card` | 18 | `server/services/cards.ts`: 6<br>`server/services/knowledge.ts`: 4<br>`server/integrations/oms-sync.ts`: 3<br>`server/services/knowledge-media.ts`: 3<br>+2 more |
| `CardRevision` | 1 | `server/services/cards.ts`: 1 |
| `CardNote` | 3 | `server/services/card-notes.ts`: 3 |
| `CardRating` | 1 | `server/services/card-ratings.ts`: 1 |
| `CardAttachment` | 7 | `server/services/card-attachments.ts`: 4<br>`server/services/knowledge-media.ts`: 3 |
| `AiSettings` | 5 | `server/services/owner-assistant-settings.ts`: 5 |
| `AiUsage` | 4 | `server/services/chat-assistant.ts`: 1<br>`server/services/digest.ts`: 1<br>`server/services/message-translate.ts`: 1<br>`server/services/owner-assistant-settings.ts`: 1 |
| `AiConversation` | 5 | `server/services/owner-assistant-chat.ts`: 3<br>`server/calls/minutes.ts`: 1<br>`server/services/chat-assistant.ts`: 1 |
| `AiMessage` | 4 | `server/services/owner-assistant-chat.ts`: 2<br>`server/calls/minutes.ts`: 1<br>`server/services/chat-assistant.ts`: 1 |
| `AiProposal` | 8 | `server/services/owner-assistant-proposals.ts`: 8 |
| `ProjectField` | 3 | `server/services/custom-fields.ts`: 3 |
| `TaskFieldValue` | 2 | `server/services/custom-fields.ts`: 2 |
| `CheckinConfig` | 1 | `server/services/checkins.ts`: 1 |
| `CheckinAnswer` | 5 | `server/services/checkins.ts`: 5 |
| `ApprovalRequest` | 4 | `server/services/approvals.ts`: 4 |
| `ApprovalStep` | 6 | `server/services/approvals.ts`: 6 |
| `ApprovalAttachment` | 2 | `server/services/approvals.ts`: 2 |
| `FormTemplate` | 4 | `server/services/approval-forms.ts`: 4 |
| `Skill` | 2 | `server/services/team-skills.ts`: 2 |
| `PersonSkill` | 2 | `server/services/team-skills.ts`: 2 |
| `PersonSkillHistory` | 1 | `server/services/team-skills.ts`: 1 |
| `ReviewCriterion` | 3 | `server/services/team-criteria.ts`: 3 |
| `Review` | 4 | `server/services/team-reviews.ts`: 4 |
| `DevGoal` | 4 | `server/services/team-plans.ts`: 4 |
| `ReviewNote` | 2 | `server/services/team-plans.ts`: 2 |
| `Document` | 5 | `server/services/documents.ts`: 5 |
| `DocumentRevision` | 1 | `server/services/documents.ts`: 1 |
| `KeyResult` | 4 | `server/services/okr.ts`: 4 |
| `KeyResultTask` | 3 | `server/services/okr.ts`: 3 |
| `KeyResultUpdate` | 1 | `server/services/okr.ts`: 1 |
| `ApiToken` | 7 | `server/services/api-tokens.ts`: 3<br>`server/services/bots.ts`: 3<br>`server/door/messages.ts`: 1 |
| `IdempotencyRecord` | 8 | `server/services/api-door.ts`: 5<br>`server/door/messages.ts`: 3 |
| `TaskRule` | 4 | `server/services/task-rules.ts`: 4 |
| `TaskRuleRun` | 1 | `server/services/task-rules-run.ts`: 1 |
| `Material` | 6 | `server/services/manufacturing-ledger.ts`: 2<br>`server/services/manufacturing-production.ts`: 2<br>`server/services/manufacturing.ts`: 2 |
| `MaterialUnit` | 3 | `server/services/manufacturing.ts`: 3 |
| `Supplier` | 2 | `server/services/manufacturing.ts`: 2 |
| `MaterialLot` | 2 | `server/services/manufacturing-ledger.ts`: 1<br>`server/services/manufacturing-production.ts`: 1 |
| `MaterialMovement` | 8 | `server/services/manufacturing-ledger.ts`: 5<br>`server/services/manufacturing-production.ts`: 3 |
| `MaterialCount` | 2 | `server/services/manufacturing-ledger.ts`: 2 |
| `MaterialCosting` | 1 | `server/services/manufacturing-ledger.ts`: 1 |
| `MaterialPriceCorrection` | 1 | `server/services/manufacturing-ledger.ts`: 1 |
| `Recipe` | 3 | `server/services/manufacturing-production.ts`: 3 |
| `RecipeVersion` | 1 | `server/services/manufacturing-production.ts`: 1 |
| `ProductionOrder` | 7 | `server/services/manufacturing-production.ts`: 7 |
| `ProductionOrderLine` | 2 | `server/services/manufacturing-production.ts`: 2 |
| `ProductionOrderMovement` | 2 | `server/services/manufacturing-production.ts`: 2 |
| `ProductionOrderCostLine` | 1 | `server/services/manufacturing-order-cost.ts`: 1 |
| `BackupRun` | 5 | `server/services/db-backup.ts`: 5 |
| `MailInbox` | 9 | `server/services/mail-to-task.ts`: 9 |
| `MailTaskSeen` | 3 | `server/services/mail-to-task.ts`: 3 |
| `SearchEmbedding` | 4 | `server/chat/dm-merge.ts`: 2<br>`server/services/search-embed-index.ts`: 2 |
| `DigestCache` | 1 | `server/services/digest.ts`: 1 |
| `Bot` | 9 | `server/services/bots.ts`: 9 |

`ChatChecklist` has no direct write of its own: it is filled only through a nested write on `ChatMessage.checklist`, `ChatChecklistItem.checklist` in `server/chat/messages.ts` — counted here so a change there is read as a change here.
`TaskLabel` has no direct write of its own: it is filled only through a nested write on `Task.labels` in `server/services/tasks.ts` — counted here so a change there is read as a change here.
⚠️ **Nothing writes `CheckinRound` — not a route, not a service, not the seed, not a nested write.** The table was created by the first migration and has never held a row: a feature that was not built. 🔧 Keep the table (additive-only) and either build the feature or stop selecting it in Phase E.
`RecipeLine` has no direct write of its own: it is filled only through a nested write on `RecipeVersion.lines` in `server/services/manufacturing-production.ts` — counted here so a change there is read as a change here.

## 8. Feature switches → where they are read

The owner's rule: every new feature sits behind its own switch, and off means the site is as it was
before it. A switch is only honest if something reads it, so this is the list of readers.

| Switch | Places that read it |
|---|---|
| `watch` | 22 — `app/(app)/watch/[id]/page.tsx`, `app/(app)/watch/loading.tsx`, `app/(app)/watch/page.tsx`, `app/api/watch/[id]/conversions/route.ts`, `app/api/watch/[id]/end/route.ts`, `app/api/watch/[id]/remote/route.ts`, `app/api/watch/[id]/route.ts`, `app/api/watch/home/route.ts`, `app/api/watch/route.ts`, `components/chat/v2/pane/pane-header.tsx`, `components/watch/watch-home.tsx`, `lib/chat/v2/pane/header-model.ts`, `lib/chat/v2/pane/switch.ts`, `lib/feature-groups.ts`, `lib/guide/page-help.ts`, `lib/members-ui.ts`, `lib/nav/new-actions.ts`, `lib/nav/places.ts`, `lib/nav/shell-v2.ts`, `lib/watch/source.ts`, `server/policy/capabilities.ts`, `server/services/nav-order.ts` |
| `sectionPermissions` | 3 — `components/members/capability-panel.tsx`, `server/policy/capabilities.ts`, `server/policy/section-grid.ts` |
| `libraryDrive` | 1 — `server/services/google.ts` |
| `pushEverything` | 3 — `app/api/device/stream/route.ts`, `server/notify.ts`, `server/push-chat.ts` |
| `appConnection` | 7 — `app/(app)/app-link/page.tsx`, `app/(app)/settings/me/[section]/page.tsx`, `app/api/me/app-devices/route.ts`, `app/api/me/settings/route.ts`, `server/calls/phone-push.ts`, `server/calls/ring-state.ts`, `server/devices/devices.ts` |
| `chatRowMenu` | 3 — `app/(app)/chat/layout.tsx`, `server/chat/home.ts`, `server/chat/purge.ts` |
| `callNoiseFilter` | 1 — `server/calls/calls.ts` |
| `instantWork` | 3 — `app/api/instant/route.ts`, `app/api/instant/ticket/route.ts`, `server/services/instant-work.ts` |
| `avatars` | 4 — `app/(app)/profile/page.tsx`, `app/(app)/settings/me/[section]/page.tsx`, `app/api/me/avatar/route.ts`, `app/api/me/settings/route.ts` |
| `peopleDock` | 1 — `app/api/presence/route.ts` |
| `chatBubbles` | 1 — `server/chat/topics.ts` |
| `taskLinks` | 4 — `app/(app)/tasks/[id]/page.tsx`, `app/api/tasks/[id]/links/[linkId]/route.ts`, `app/api/tasks/[id]/links/route.ts`, `lib/feature-groups.ts` |
| `milestones` | 8 — `app/(app)/projects/[id]/page.tsx`, `app/(app)/projects/[id]/project-chrome.ts`, `app/api/milestones/[id]/route.ts`, `app/api/projects/[id]/milestones/route.ts`, `lib/feature-groups.ts`, `server/services/calendar-feed.ts`, `server/services/milestones.ts`, `server/services/task-sheet.ts` |
| `ownerHiddenOnline` | 5 — `app/api/presence/route.ts`, `server/chat/directory.ts`, `server/chat/topics.ts`, `server/realtime/hub.ts`, `server/services/last-seen.ts` |
| `quickChat` | 0 —  |
| `taskSteps` | 7 — `app/(app)/list/page.tsx`, `server/chat/checklists.ts`, `server/services/my-work.ts`, `server/services/task-rules-run.ts`, `server/services/task-sheet.ts`, `server/services/task-steps.ts`, `server/services/work-app.ts` |
| `reminders` | 8 — `app/(app)/page.tsx`, `lib/today.ts`, `server/chat/topics.ts`, `server/jobs/run.ts`, `server/services/calendar-feed.ts`, `server/services/reminders.ts`, `server/services/task-sheet.ts`, `server/services/today-app.ts` |
| `timeTracking` | 7 — `app/(app)/page.tsx`, `app/(app)/tasks/[id]/page.tsx`, `app/(app)/time/page.tsx`, `lib/feature-groups.ts`, `server/services/time-section.ts`, `server/services/time-tracking.ts`, `server/services/today-app.ts` |
| `recurringTasks` | 10 — `app/(app)/list/page.tsx`, `app/(app)/my-work/page.tsx`, `app/(app)/my-work/routines/page.tsx`, `app/(app)/tasks/[id]/page.tsx`, `server/services/daily-routines.ts`, `server/services/desks.ts`, `server/services/my-work.ts`, `server/services/production.ts`, `server/services/task-recurrence.ts`, `server/services/work-app.ts` |
| `calendarFeed` | 2 — `app/(app)/calendar/page.tsx`, `server/services/calendar-feed.ts` |
| `ownerBoard` | 5 — `app/(app)/analytics/page.tsx`, `lib/nav/places.ts`, `server/policy/board.ts`, `server/policy/capabilities.ts`, `server/services/assistant-work.ts` |
| `taskRewards` | 5 — `app/api/instant/route.ts`, `lib/feature-groups.ts`, `server/services/my-work.ts`, `server/services/reward-guard.ts`, `server/services/rewards.ts` |
| `ownerAssistant` | 10 — `lib/nav/places.ts`, `server/calls/assistant-agent.ts`, `server/calls/transcripts.ts`, `server/chat/topics.ts`, `server/services/chat-assistant.ts`, `server/services/digest.ts`, `server/services/message-translate.ts`, `server/services/owner-assistant-access.ts`, `server/services/site-guide.ts`, `server/services/zaki-ai.ts` |
| `chatAssistant` | 5 — `lib/chat/customer-data-hint.ts`, `server/chat/topics.ts`, `server/services/chat-assistant.ts`, `server/services/digest.ts`, `server/services/message-translate.ts` |
| `chatOutbox` | 1 — `server/chat/topics.ts` |
| `customFields` | 6 — `app/(app)/projects/[id]/page.tsx`, `app/(app)/projects/[id]/project-chrome.ts`, `lib/feature-groups.ts`, `server/services/custom-fields-export.ts`, `server/services/custom-fields.ts`, `server/services/space-settings.ts` |
| `checkins` | 12 — `app/(app)/checkins/loading.tsx`, `app/(app)/checkins/page.tsx`, `app/(app)/page.tsx`, `lib/feature-groups.ts`, `lib/guide/page-help.ts`, `lib/nav/places.ts`, `lib/today.ts`, `server/jobs/run.ts`, `server/services/checkins-section.ts`, `server/services/checkins.ts`, `server/services/space-settings.ts`, `server/services/today-app.ts` |
| `lastSeen` | 6 — `app/(app)/settings/me/[section]/page.tsx`, `app/api/me/last-seen/route.ts`, `app/api/me/settings/route.ts`, `server/chat/topics.ts`, `server/realtime/presence.ts`, `server/services/last-seen.ts` |
| `approvals` | 9 — `app/(app)/approvals/[id]/page.tsx`, `app/(app)/approvals/forms/page.tsx`, `app/(app)/approvals/page.tsx`, `components/work/requests/types.ts`, `lib/guide/page-help.ts`, `lib/nav/places.ts`, `server/services/approval-access.ts`, `server/services/space-settings.ts`, `server/services/work-requests.ts` |
| `teamDevelopment` | 6 — `app/(app)/owner/page.tsx`, `lib/nav/places.ts`, `server/policy/capabilities.ts`, `server/policy/team-development.ts`, `server/services/desks.ts`, `server/services/team-score.ts` |
| `okr` | 4 — `app/api/goals/route.ts`, `lib/feature-groups.ts`, `server/services/goals.ts`, `server/services/okr.ts` |
| `taskRules` | 6 — `app/(app)/projects/[id]/page.tsx`, `app/(app)/projects/[id]/project-chrome.ts`, `lib/feature-groups.ts`, `server/jobs/run.ts`, `server/services/task-rules-run.ts`, `server/services/task-rules.ts` |
| `apiDoor` | 4 — `server/door/messages.ts`, `server/services/api-door.ts`, `server/services/api-tokens.ts`, `server/services/botfather.ts` |
| `spaceDocs` | 3 — `app/(app)/documents/page.tsx`, `lib/nav/places.ts`, `server/services/documents.ts` |
| `mfgLedger` | 8 — `app/(app)/cards/page.tsx`, `app/(app)/manufacturing/orders/page.tsx`, `app/(app)/manufacturing/page.tsx`, `app/(app)/manufacturing/recipes/page.tsx`, `app/(app)/manufacturing/reports/page.tsx`, `server/policy/capabilities.ts`, `server/services/manufacturing-access.ts`, `server/services/manufacturing-proof.ts` |
| `calls` | 19 — `app/(app)/calls/[id]/page.tsx`, `components/chat/v2/pane/message-viewport.tsx`, `components/chat/v2/pane/viewport-row.tsx`, `components/settings-me/notifications-section.tsx`, `components/settings-me/notify-types.tsx`, `lib/call-timings.ts`, `lib/chat/prefs.ts`, `lib/chat/viewport/rows.ts`, `lib/chat/viewport/sizes.ts`, `lib/chat/viewport/use-message-viewport.ts`, `lib/guide/articles.ts`, `lib/guide/page-help.ts`, `lib/members-ui.ts`, `server/calls/assistant-agent.ts`, `server/calls/calls.ts`, `server/calls/push.ts`, `server/calls/ring-state.ts`, `server/chat/topics.ts`, `server/policy/capabilities.ts` |
| `whiteboard` | 6 — `app/(app)/chat/[id]/whiteboard/page.tsx`, `components/chat/v2/pane/pane-header.tsx`, `lib/chat/v2/pane/header-model.ts`, `lib/feature-groups.ts`, `server/chat/topics.ts`, `server/chat/whiteboard.ts` |
| `voiceNotes` | 4 — `server/chat/attachments.ts`, `server/chat/messages.ts`, `server/chat/topics.ts`, `server/services/voice-transcript.ts` |
| `voiceTranscript` | 2 — `server/chat/topics.ts`, `server/services/voice-transcript.ts` |
| `externalGateway` | 2 — `server/services/gateway-address.ts`, `server/services/owner-assistant-settings.ts` |
| `assistantContact` | 2 — `server/services/assistant-chat.ts`, `server/services/chat-assistant.ts` |
| `assistantWorkData` | 1 — `server/services/assistant-work.ts` |
| `assistantProposals` | 1 — `server/services/chat-assistant.ts` |
| `siteGuide` | 2 — `server/chat/topics.ts`, `server/services/site-guide.ts` |
| `morningDigest` | 2 — `server/chat/topics.ts`, `server/services/digest.ts` |
| `watchConvert` | 2 — `app/(app)/watch/[id]/page.tsx`, `server/watch/convert.ts` |
| `messageTranslate` | 3 — `lib/chat/customer-data-hint.ts`, `server/chat/topics.ts`, `server/services/message-translate.ts` |
| `pdfPageCount` | 1 — `app/api/files/[id]/pages/route.ts` |
| `search` | 37 — `app/api/search/route.ts`, `components/cards/cards-view.tsx`, `components/chat/conversation/conversation-search.tsx`, `components/chat/home/new-dm-dialog.tsx`, `components/chat/home/new-group-dialog.tsx`, `components/chat/v2/feedback/conversation-picker.tsx`, `components/chat/v2/forward/forward-sheet.tsx`, `components/chat/v2/forward/reply-elsewhere-sheet.tsx`, `components/chat/v2/info/info-actions.tsx`, `components/chat/v2/info/info-menu.tsx`, `components/chat/v2/info/info-panel.tsx`, `components/chat/v2/list/folder-form.tsx`, `components/chat/v2/list/list-header.tsx`, `components/chat/v2/pane/pane-header.tsx`, `components/chat/v2/phone/list-bar.tsx`, `components/chat/v2/topics/phone-topics-screen.tsx`, `components/contacts/contacts-screen.tsx`, `components/feature-switches.tsx`, `components/files-view.tsx`, `components/guide/guide-search.tsx`, `components/list-filters.tsx`, `components/members/members-list.tsx`, `components/pwa/share-picker.tsx`, `components/shell/app-bar.tsx`, `components/shell/quick-chat.tsx`, `components/shell/rail-tools.tsx`, `components/shell/top-bar.tsx`, `components/theme/gallery/lumen-scenes.tsx`, `components/work/my-tasks/toolbar.tsx`, `components/work/project/project-tasks-view.tsx`, `lib/chat/shortcuts.ts`, `lib/chat/v2/info/info-model.ts`, `lib/chat/v2/info/use-list-search.ts`, `lib/chat/v2/pane/header-model.ts`, `lib/chat/zaki-emoji.ts`, `lib/guide/tours.ts`, `server/chat/search.ts` |
| `backgroundNudges` | 2 — `server/jobs/checkins.ts`, `server/services/task-rules-run.ts` |
| `economyMode` | 4 — `components/feature-switches.tsx`, `components/members/capability-panel.tsx`, `lib/feature-groups.ts`, `server/features-sql.ts` |
| `dbBackup` | 3 — `components/db-backup-card.tsx`, `lib/db-backup.ts`, `server/services/db-backup.ts` |
| `controlPanel` | 5 — `app/(app)/analytics/page.tsx`, `app/(app)/owner/page.tsx`, `lib/nav/places.ts`, `lib/today.ts`, `server/services/control-panel.ts` |
| `taskPrivacy` | 1 — `server/services/tasks.ts` |
| `omsLink` | 5 — `components/oms-link-card.tsx`, `server/chat/topics.ts`, `server/integrations/oms-sync.ts`, `server/services/oms-link.ts`, `server/services/order-state.ts` |
| `knowledgeCards` | 7 — `app/(app)/knowledge/[cardId]/page.tsx`, `app/(app)/knowledge/page.tsx`, `lib/nav/places.ts`, `server/chat/topics.ts`, `server/integrations/oms-sync.ts`, `server/services/knowledge.ts`, `server/services/work-requests.ts` |
| `quickRecall` | 2 — `server/chat/recall.ts`, `server/chat/topics.ts` |
| `orderStatus` | 2 — `server/chat/topics.ts`, `server/services/order-state.ts` |
| `autoTickets` | 7 — `lib/chat/customer-data-hint.ts`, `server/chat/topics.ts`, `server/policy/capabilities.ts`, `server/services/problem-settings.ts`, `server/services/problem-tickets.ts`, `server/services/ticket-chat.ts`, `server/services/ticket-escalation.ts` |
| `mustRead` | 7 — `lib/chat/cache/reducers.ts`, `server/chat/messages.ts`, `server/chat/topics.ts`, `server/door/messages.ts`, `server/jobs/run.ts`, `server/policy/capabilities.ts`, `server/services/must-read.ts` |
| `orderTemplateHint` | 1 — `server/chat/topics.ts` |
| `navV2` | 9 — `app/(app)/boards/[id]/page.tsx`, `app/(app)/boards/[id]/trail/route.ts`, `app/(app)/page.tsx`, `app/(app)/projects/[id]/page.tsx`, `app/(app)/projects/[id]/timeline/page.tsx`, `app/api/workspaces/route.ts`, `server/policy/org-settings.ts`, `server/services/current-space.ts`, `server/services/landing.ts` |
| `chatOneList` | 1 — `app/api/chat/list/route.ts` |
| `omsEvents` | 3 — `components/control-panel/sections/integrations-section.tsx`, `server/integrations/oms-events.ts`, `server/jobs/oms-daily-card.ts` |
| `doorMessages` | 2 — `server/door/messages.ts`, `server/services/botfather.ts` |
| `chatLayoutV2` | 12 — `app/(app)/chat/layout.tsx`, `app/(app)/chat/page.tsx`, `app/(app)/chat/s/[spaceId]/page.tsx`, `app/(app)/settings/me/[section]/page.tsx`, `lib/chat/v2/pane/switch.ts`, `server/chat/gifs.ts`, `server/chat/hidden-messages.ts`, `server/chat/link-preview.ts`, `server/chat/location.ts`, `server/chat/messages.ts`, `server/chat/topics.ts`, `server/services/sounds.ts` |
| `chatFormatting` | 2 — `server/chat/sync.ts`, `server/chat/topics.ts` |
| `workInbox` | 9 — `app/api/instant/inbox/route.ts`, `app/api/instant/route.ts`, `app/api/instant/task/route.ts`, `app/api/projects/route.ts`, `app/api/work/tasks/route.ts`, `server/services/command-door.ts`, `server/services/instant-work.ts`, `server/services/production.ts`, `server/services/work-app.ts` |
| `chatAlbums` | 1 — `server/chat/topics.ts` |
| `permissionTemplates` | 4 — `components/control-panel/sections/accounts-section.tsx`, `server/services/accounts.ts`, `server/services/org-members.ts`, `server/services/permission-templates.ts` |
| `workRequests` | 5 — `app/(app)/requests/page.tsx`, `app/api/work/requests/route.ts`, `app/api/workspaces/route.ts`, `lib/nav/places.ts`, `server/services/today-dashboard.ts` |
| `chatPersonalState` | 3 — `app/api/chat/conversations/[id]/me/route.ts`, `server/chat/list.ts`, `server/chat/read-state.ts` |
| `chatFolders` | 4 — `app/(app)/settings/me/[section]/page.tsx`, `app/(app)/settings/me/layout.tsx`, `app/api/me/settings/route.ts`, `server/services/chat-prefs.ts` |
| `savedMessages` | 3 — `app/api/chat/dm/route.ts`, `server/chat/forward-targets.ts`, `server/chat/list.ts` |
| `linkPreviews` | 1 — `server/chat/link-preview.ts` |
| `chatSilentSend` | 2 — `server/chat/messages.ts`, `server/chat/topics.ts` |
| `chatScheduled` | 3 — `server/chat/scheduled.ts`, `server/chat/topics.ts`, `server/jobs/scheduler.ts` |
| `chatMultiSelect` | 4 — `app/api/chat/forward-targets/route.ts`, `app/api/chat/messages/delete/route.ts`, `app/api/chat/messages/forward/route.ts`, `server/chat/make-work.ts` |
| `chatChecklists` | 4 — `server/chat/checklists.ts`, `server/chat/messages.ts`, `server/chat/sync.ts`, `server/chat/topics.ts` |
| `workStages` | 2 — `app/api/boards/[id]/columns/route.ts`, `server/services/space-settings.ts` |
| `workMyTasks` | 9 — `app/(app)/boards/[id]/page.tsx`, `app/(app)/calendar/page.tsx`, `app/(app)/list/page.tsx`, `app/(app)/my-work/page.tsx`, `app/(app)/projects/[id]/project-chrome.ts`, `app/api/work/tasks/[id]/route.ts`, `app/api/work/tasks/[id]/stage/route.ts`, `app/api/work/tasks/route.ts`, `server/policy/org-settings.ts` |
| `workStaleSweep` | 5 — `app/(app)/my-work/automated.ts`, `app/(app)/my-work/page.tsx`, `app/(app)/my-work/stale/page.tsx`, `app/api/work/stale/route.ts`, `lib/nav/places.ts` |
| `zakiEmojis` | 2 — `server/chat/messages.ts`, `server/chat/topics.ts` |
| `controlPanelV2` | 10 — `app/(app)/owner/page.tsx`, `app/(app)/owner/people/[id]/page.tsx`, `app/(app)/projects/page.tsx`, `app/(app)/settings/page.tsx`, `app/(app)/spaces/current/page.tsx`, `components/settings-me/server-data.ts`, `lib/nav/shell-v2.ts`, `server/services/control-panel.ts`, `server/services/first-steps.ts`, `server/services/space-settings.ts` |
| `spaceTemplates` | 2 — `app/api/workspaces/route.ts`, `components/space-templates/new-space-from-template.tsx` |
| `settingsOneDoor` | 4 — `components/settings-me/server-data.ts`, `lib/nav/shell-v2.ts`, `server/services/control-panel.ts`, `server/services/first-steps.ts` |
| `verifiedBadge` | 5 — `server/chat/list.ts`, `server/chat/redact.ts`, `server/chat/space-people.ts`, `server/chat/topics.ts`, `server/services/org-members.ts` |
| `meetingMinutes` | 3 — `server/calls/assistant-agent.ts`, `server/calls/minutes.ts`, `server/calls/transcripts.ts` |
| `chatSounds` | 1 — `app/api/me/route.ts` |
| `spaceBadges` | 1 — `app/api/workspaces/route.ts` |
| `themeV2Default` | 1 — `server/services/chat-prefs.ts` |
| `expenseForms` | 2 — `server/services/approval-forms.ts`, `server/services/approval-notify.ts` |
| `semanticSearch` | 6 — `app/(app)/settings/page.tsx`, `components/control-panel/sections/features-section.tsx`, `lib/chat/customer-data-hint.ts`, `server/services/search-embed-index.ts`, `server/services/search-embeddings.ts`, `server/services/search-semantic.ts` |
| `imageOcr` | 5 — `app/api/chat/attachments/[id]/text/route.ts`, `server/chat/search.ts`, `server/chat/topics.ts`, `server/services/files.ts`, `server/services/image-ocr.ts` |
| `emailToTask` | 2 — `components/mail-to-task-card.tsx`, `server/services/mail-to-task.ts` |
| `assistantInMeetings` | 2 — `server/calls/assistant-agent.ts`, `server/calls/transcripts.ts` |
| `themeSwitchFx` | 1 — `app/(app)/theme-gallery/page.tsx` |
| `voiceTelegram` | 1 — `server/chat/topics.ts` |
| `voiceLiveText` | 2 — `app/(app)/settings/me/[section]/page.tsx`, `server/chat/topics.ts` |
| `tgLook` | 2 — `app/(app)/chat/layout.tsx`, `server/chat/topics.ts` |
| `tgTabBar` | 3 — `app/(app)/profile/page.tsx`, `app/(app)/settings/me/[section]/page.tsx`, `app/(app)/settings/me/layout.tsx` |
| `botFather` | 3 — `server/services/bot-webhooks.ts`, `server/services/botfather.ts`, `server/services/bots.ts` |
| `groupPictures` | 1 — `server/chat/group-picture.ts` |
| `chatAutomation` | 3 — `app/(app)/settings/me/[section]/page.tsx`, `app/api/me/settings/route.ts`, `server/chat/away.ts` |
| `assignedTasksOnly` | 1 — `server/policy/assigned-only.ts` |
| `tgPhone` | 3 — `app/(app)/settings/me/[section]/page.tsx`, `app/(app)/settings/me/layout.tsx`, `server/services/sounds.ts` |
| `stories` | 3 — `app/(app)/chat/layout.tsx`, `components/chat/v2/stories/use-stories.tsx`, `server/services/stories.ts` |
| `storyCamera` | 1 — `app/(app)/chat/layout.tsx` |
| `videoNotes` | 2 — `server/chat/attachments.ts`, `server/chat/topics.ts` |
| `chatGifs` | 3 — `app/(app)/settings/me/[section]/page.tsx`, `server/chat/gifs.ts`, `server/chat/topics.ts` |
| `chatTypeSounds` | 1 — `app/(app)/settings/me/[section]/page.tsx` |
| `chatLocation` | 2 — `server/chat/location.ts`, `server/chat/topics.ts` |
| `chatReplyElsewhere` | 2 — `server/chat/cross-reply.ts`, `server/chat/topics.ts` |
| `chatEditMedia` | 2 — `server/chat/messages.ts`, `server/chat/topics.ts` |
| `chatPollExtras` | 3 — `server/chat/messages.ts`, `server/chat/polls.ts`, `server/chat/topics.ts` |
| `chatArticles` | 2 — `server/chat/messages.ts`, `server/chat/topics.ts` |
| `instantWork` | 3 — `app/api/instant/route.ts`, `app/api/instant/ticket/route.ts`, `server/services/instant-work.ts` |
| `taskLinks` | 4 — `app/(app)/tasks/[id]/page.tsx`, `app/api/tasks/[id]/links/[linkId]/route.ts`, `app/api/tasks/[id]/links/route.ts`, `lib/feature-groups.ts` |
| `milestones` | 8 — `app/(app)/projects/[id]/page.tsx`, `app/(app)/projects/[id]/project-chrome.ts`, `app/api/milestones/[id]/route.ts`, `app/api/projects/[id]/milestones/route.ts`, `lib/feature-groups.ts`, `server/services/calendar-feed.ts`, `server/services/milestones.ts`, `server/services/task-sheet.ts` |
| `taskSteps` | 7 — `app/(app)/list/page.tsx`, `server/chat/checklists.ts`, `server/services/my-work.ts`, `server/services/task-rules-run.ts`, `server/services/task-sheet.ts`, `server/services/task-steps.ts`, `server/services/work-app.ts` |
| `reminders` | 8 — `app/(app)/page.tsx`, `lib/today.ts`, `server/chat/topics.ts`, `server/jobs/run.ts`, `server/services/calendar-feed.ts`, `server/services/reminders.ts`, `server/services/task-sheet.ts`, `server/services/today-app.ts` |
| `calendarFeed` | 2 — `app/(app)/calendar/page.tsx`, `server/services/calendar-feed.ts` |
| `recurringTasks` | 10 — `app/(app)/list/page.tsx`, `app/(app)/my-work/page.tsx`, `app/(app)/my-work/routines/page.tsx`, `app/(app)/tasks/[id]/page.tsx`, `server/services/daily-routines.ts`, `server/services/desks.ts`, `server/services/my-work.ts`, `server/services/production.ts`, `server/services/task-recurrence.ts`, `server/services/work-app.ts` |
| `timeTracking` | 7 — `app/(app)/page.tsx`, `app/(app)/tasks/[id]/page.tsx`, `app/(app)/time/page.tsx`, `lib/feature-groups.ts`, `server/services/time-section.ts`, `server/services/time-tracking.ts`, `server/services/today-app.ts` |
| `taskRewards` | 5 — `app/api/instant/route.ts`, `lib/feature-groups.ts`, `server/services/my-work.ts`, `server/services/reward-guard.ts`, `server/services/rewards.ts` |
| `customFields` | 6 — `app/(app)/projects/[id]/page.tsx`, `app/(app)/projects/[id]/project-chrome.ts`, `lib/feature-groups.ts`, `server/services/custom-fields-export.ts`, `server/services/custom-fields.ts`, `server/services/space-settings.ts` |
| `checkins` | 12 — `app/(app)/checkins/loading.tsx`, `app/(app)/checkins/page.tsx`, `app/(app)/page.tsx`, `lib/feature-groups.ts`, `lib/guide/page-help.ts`, `lib/nav/places.ts`, `lib/today.ts`, `server/jobs/run.ts`, `server/services/checkins-section.ts`, `server/services/checkins.ts`, `server/services/space-settings.ts`, `server/services/today-app.ts` |
| `okr` | 4 — `app/api/goals/route.ts`, `lib/feature-groups.ts`, `server/services/goals.ts`, `server/services/okr.ts` |
| `taskRules` | 6 — `app/(app)/projects/[id]/page.tsx`, `app/(app)/projects/[id]/project-chrome.ts`, `lib/feature-groups.ts`, `server/jobs/run.ts`, `server/services/task-rules-run.ts`, `server/services/task-rules.ts` |
| `approvals` | 9 — `app/(app)/approvals/[id]/page.tsx`, `app/(app)/approvals/forms/page.tsx`, `app/(app)/approvals/page.tsx`, `components/work/requests/types.ts`, `lib/guide/page-help.ts`, `lib/nav/places.ts`, `server/services/approval-access.ts`, `server/services/space-settings.ts`, `server/services/work-requests.ts` |
| `taskPrivacy` | 1 — `server/services/tasks.ts` |
| `assignedTasksOnly` | 1 — `server/policy/assigned-only.ts` |
| `mfgLedger` | 8 — `app/(app)/cards/page.tsx`, `app/(app)/manufacturing/orders/page.tsx`, `app/(app)/manufacturing/page.tsx`, `app/(app)/manufacturing/recipes/page.tsx`, `app/(app)/manufacturing/reports/page.tsx`, `server/policy/capabilities.ts`, `server/services/manufacturing-access.ts`, `server/services/manufacturing-proof.ts` |
| `workInbox` | 9 — `app/api/instant/inbox/route.ts`, `app/api/instant/route.ts`, `app/api/instant/task/route.ts`, `app/api/projects/route.ts`, `app/api/work/tasks/route.ts`, `server/services/command-door.ts`, `server/services/instant-work.ts`, `server/services/production.ts`, `server/services/work-app.ts` |
| `workRequests` | 5 — `app/(app)/requests/page.tsx`, `app/api/work/requests/route.ts`, `app/api/workspaces/route.ts`, `lib/nav/places.ts`, `server/services/today-dashboard.ts` |
| `workStages` | 2 — `app/api/boards/[id]/columns/route.ts`, `server/services/space-settings.ts` |
| `workMyTasks` | 9 — `app/(app)/boards/[id]/page.tsx`, `app/(app)/calendar/page.tsx`, `app/(app)/list/page.tsx`, `app/(app)/my-work/page.tsx`, `app/(app)/projects/[id]/project-chrome.ts`, `app/api/work/tasks/[id]/route.ts`, `app/api/work/tasks/[id]/stage/route.ts`, `app/api/work/tasks/route.ts`, `server/policy/org-settings.ts` |
| `workStaleSweep` | 5 — `app/(app)/my-work/automated.ts`, `app/(app)/my-work/page.tsx`, `app/(app)/my-work/stale/page.tsx`, `app/api/work/stale/route.ts`, `lib/nav/places.ts` |
| `zakiEmojis` | 2 — `server/chat/messages.ts`, `server/chat/topics.ts` |
| `backgroundNudges` | 2 — `server/jobs/checkins.ts`, `server/services/task-rules-run.ts` |
| `libraryDrive` | 1 — `server/services/google.ts` |
| `spaceDocs` | 3 — `app/(app)/documents/page.tsx`, `lib/nav/places.ts`, `server/services/documents.ts` |
| `pdfPageCount` | 1 — `app/api/files/[id]/pages/route.ts` |
| `imageOcr` | 5 — `app/api/chat/attachments/[id]/text/route.ts`, `server/chat/search.ts`, `server/chat/topics.ts`, `server/services/files.ts`, `server/services/image-ocr.ts` |
| `knowledgeCards` | 7 — `app/(app)/knowledge/[cardId]/page.tsx`, `app/(app)/knowledge/page.tsx`, `lib/nav/places.ts`, `server/chat/topics.ts`, `server/integrations/oms-sync.ts`, `server/services/knowledge.ts`, `server/services/work-requests.ts` |
| `quickRecall` | 2 — `server/chat/recall.ts`, `server/chat/topics.ts` |
| `chatBubbles` | 1 — `server/chat/topics.ts` |
| `chatOutbox` | 1 — `server/chat/topics.ts` |
| `voiceNotes` | 4 — `server/chat/attachments.ts`, `server/chat/messages.ts`, `server/chat/topics.ts`, `server/services/voice-transcript.ts` |
| `voiceTranscript` | 2 — `server/chat/topics.ts`, `server/services/voice-transcript.ts` |
| `messageTranslate` | 3 — `lib/chat/customer-data-hint.ts`, `server/chat/topics.ts`, `server/services/message-translate.ts` |
| `whiteboard` | 6 — `app/(app)/chat/[id]/whiteboard/page.tsx`, `components/chat/v2/pane/pane-header.tsx`, `lib/chat/v2/pane/header-model.ts`, `lib/feature-groups.ts`, `server/chat/topics.ts`, `server/chat/whiteboard.ts` |
| `calls` | 19 — `app/(app)/calls/[id]/page.tsx`, `components/chat/v2/pane/message-viewport.tsx`, `components/chat/v2/pane/viewport-row.tsx`, `components/settings-me/notifications-section.tsx`, `components/settings-me/notify-types.tsx`, `lib/call-timings.ts`, `lib/chat/prefs.ts`, `lib/chat/viewport/rows.ts`, `lib/chat/viewport/sizes.ts`, `lib/chat/viewport/use-message-viewport.ts`, `lib/guide/articles.ts`, `lib/guide/page-help.ts`, `lib/members-ui.ts`, `server/calls/assistant-agent.ts`, `server/calls/calls.ts`, `server/calls/push.ts`, `server/calls/ring-state.ts`, `server/chat/topics.ts`, `server/policy/capabilities.ts` |
| `callNoiseFilter` | 1 — `server/calls/calls.ts` |
| `quickChat` | 0 —  |
| `linkPreviews` | 1 — `server/chat/link-preview.ts` |
| `chatLayoutV2` | 12 — `app/(app)/chat/layout.tsx`, `app/(app)/chat/page.tsx`, `app/(app)/chat/s/[spaceId]/page.tsx`, `app/(app)/settings/me/[section]/page.tsx`, `lib/chat/v2/pane/switch.ts`, `server/chat/gifs.ts`, `server/chat/hidden-messages.ts`, `server/chat/link-preview.ts`, `server/chat/location.ts`, `server/chat/messages.ts`, `server/chat/topics.ts`, `server/services/sounds.ts` |
| `lastSeen` | 6 — `app/(app)/settings/me/[section]/page.tsx`, `app/api/me/last-seen/route.ts`, `app/api/me/settings/route.ts`, `server/chat/topics.ts`, `server/realtime/presence.ts`, `server/services/last-seen.ts` |
| `ownerHiddenOnline` | 5 — `app/api/presence/route.ts`, `server/chat/directory.ts`, `server/chat/topics.ts`, `server/realtime/hub.ts`, `server/services/last-seen.ts` |
| `chatRowMenu` | 3 — `app/(app)/chat/layout.tsx`, `server/chat/home.ts`, `server/chat/purge.ts` |
| `chatOneList` | 1 — `app/api/chat/list/route.ts` |
| `chatFormatting` | 2 — `server/chat/sync.ts`, `server/chat/topics.ts` |
| `chatAlbums` | 1 — `server/chat/topics.ts` |
| `chatPersonalState` | 3 — `app/api/chat/conversations/[id]/me/route.ts`, `server/chat/list.ts`, `server/chat/read-state.ts` |
| `chatFolders` | 4 — `app/(app)/settings/me/[section]/page.tsx`, `app/(app)/settings/me/layout.tsx`, `app/api/me/settings/route.ts`, `server/services/chat-prefs.ts` |
| `savedMessages` | 3 — `app/api/chat/dm/route.ts`, `server/chat/forward-targets.ts`, `server/chat/list.ts` |
| `chatSilentSend` | 2 — `server/chat/messages.ts`, `server/chat/topics.ts` |
| `chatScheduled` | 3 — `server/chat/scheduled.ts`, `server/chat/topics.ts`, `server/jobs/scheduler.ts` |
| `chatMultiSelect` | 4 — `app/api/chat/forward-targets/route.ts`, `app/api/chat/messages/delete/route.ts`, `app/api/chat/messages/forward/route.ts`, `server/chat/make-work.ts` |
| `chatChecklists` | 4 — `server/chat/checklists.ts`, `server/chat/messages.ts`, `server/chat/sync.ts`, `server/chat/topics.ts` |
| `mustRead` | 7 — `lib/chat/cache/reducers.ts`, `server/chat/messages.ts`, `server/chat/topics.ts`, `server/door/messages.ts`, `server/jobs/run.ts`, `server/policy/capabilities.ts`, `server/services/must-read.ts` |
| `autoTickets` | 7 — `lib/chat/customer-data-hint.ts`, `server/chat/topics.ts`, `server/policy/capabilities.ts`, `server/services/problem-settings.ts`, `server/services/problem-tickets.ts`, `server/services/ticket-chat.ts`, `server/services/ticket-escalation.ts` |
| `orderTemplateHint` | 1 — `server/chat/topics.ts` |
| `orderStatus` | 2 — `server/chat/topics.ts`, `server/services/order-state.ts` |
| `watch` | 22 — `app/(app)/watch/[id]/page.tsx`, `app/(app)/watch/loading.tsx`, `app/(app)/watch/page.tsx`, `app/api/watch/[id]/conversions/route.ts`, `app/api/watch/[id]/end/route.ts`, `app/api/watch/[id]/remote/route.ts`, `app/api/watch/[id]/route.ts`, `app/api/watch/home/route.ts`, `app/api/watch/route.ts`, `components/chat/v2/pane/pane-header.tsx`, `components/watch/watch-home.tsx`, `lib/chat/v2/pane/header-model.ts`, `lib/chat/v2/pane/switch.ts`, `lib/feature-groups.ts`, `lib/guide/page-help.ts`, `lib/members-ui.ts`, `lib/nav/new-actions.ts`, `lib/nav/places.ts`, `lib/nav/shell-v2.ts`, `lib/watch/source.ts`, `server/policy/capabilities.ts`, `server/services/nav-order.ts` |
| `watchConvert` | 2 — `app/(app)/watch/[id]/page.tsx`, `server/watch/convert.ts` |
| `sectionPermissions` | 3 — `components/members/capability-panel.tsx`, `server/policy/capabilities.ts`, `server/policy/section-grid.ts` |
| `permissionTemplates` | 4 — `components/control-panel/sections/accounts-section.tsx`, `server/services/accounts.ts`, `server/services/org-members.ts`, `server/services/permission-templates.ts` |
| `avatars` | 4 — `app/(app)/profile/page.tsx`, `app/(app)/settings/me/[section]/page.tsx`, `app/api/me/avatar/route.ts`, `app/api/me/settings/route.ts` |
| `peopleDock` | 1 — `app/api/presence/route.ts` |
| `teamDevelopment` | 6 — `app/(app)/owner/page.tsx`, `lib/nav/places.ts`, `server/policy/capabilities.ts`, `server/policy/team-development.ts`, `server/services/desks.ts`, `server/services/team-score.ts` |
| `ownerBoard` | 5 — `app/(app)/analytics/page.tsx`, `lib/nav/places.ts`, `server/policy/board.ts`, `server/policy/capabilities.ts`, `server/services/assistant-work.ts` |
| `controlPanel` | 5 — `app/(app)/analytics/page.tsx`, `app/(app)/owner/page.tsx`, `lib/nav/places.ts`, `lib/today.ts`, `server/services/control-panel.ts` |
| `ownerAssistant` | 10 — `lib/nav/places.ts`, `server/calls/assistant-agent.ts`, `server/calls/transcripts.ts`, `server/chat/topics.ts`, `server/services/chat-assistant.ts`, `server/services/digest.ts`, `server/services/message-translate.ts`, `server/services/owner-assistant-access.ts`, `server/services/site-guide.ts`, `server/services/zaki-ai.ts` |
| `chatAssistant` | 5 — `lib/chat/customer-data-hint.ts`, `server/chat/topics.ts`, `server/services/chat-assistant.ts`, `server/services/digest.ts`, `server/services/message-translate.ts` |
| `assistantContact` | 2 — `server/services/assistant-chat.ts`, `server/services/chat-assistant.ts` |
| `assistantWorkData` | 1 — `server/services/assistant-work.ts` |
| `assistantProposals` | 1 — `server/services/chat-assistant.ts` |
| `assistantInMeetings` | 2 — `server/calls/assistant-agent.ts`, `server/calls/transcripts.ts` |
| `siteGuide` | 2 — `server/chat/topics.ts`, `server/services/site-guide.ts` |
| `morningDigest` | 2 — `server/chat/topics.ts`, `server/services/digest.ts` |
| `pushEverything` | 3 — `app/api/device/stream/route.ts`, `server/notify.ts`, `server/push-chat.ts` |
| `appConnection` | 7 — `app/(app)/app-link/page.tsx`, `app/(app)/settings/me/[section]/page.tsx`, `app/api/me/app-devices/route.ts`, `app/api/me/settings/route.ts`, `server/calls/phone-push.ts`, `server/calls/ring-state.ts`, `server/devices/devices.ts` |
| `search` | 37 — `app/api/search/route.ts`, `components/cards/cards-view.tsx`, `components/chat/conversation/conversation-search.tsx`, `components/chat/home/new-dm-dialog.tsx`, `components/chat/home/new-group-dialog.tsx`, `components/chat/v2/feedback/conversation-picker.tsx`, `components/chat/v2/forward/forward-sheet.tsx`, `components/chat/v2/forward/reply-elsewhere-sheet.tsx`, `components/chat/v2/info/info-actions.tsx`, `components/chat/v2/info/info-menu.tsx`, `components/chat/v2/info/info-panel.tsx`, `components/chat/v2/list/folder-form.tsx`, `components/chat/v2/list/list-header.tsx`, `components/chat/v2/pane/pane-header.tsx`, `components/chat/v2/phone/list-bar.tsx`, `components/chat/v2/topics/phone-topics-screen.tsx`, `components/contacts/contacts-screen.tsx`, `components/feature-switches.tsx`, `components/files-view.tsx`, `components/guide/guide-search.tsx`, `components/list-filters.tsx`, `components/members/members-list.tsx`, `components/pwa/share-picker.tsx`, `components/shell/app-bar.tsx`, `components/shell/quick-chat.tsx`, `components/shell/rail-tools.tsx`, `components/shell/top-bar.tsx`, `components/theme/gallery/lumen-scenes.tsx`, `components/work/my-tasks/toolbar.tsx`, `components/work/project/project-tasks-view.tsx`, `lib/chat/shortcuts.ts`, `lib/chat/v2/info/info-model.ts`, `lib/chat/v2/info/use-list-search.ts`, `lib/chat/v2/pane/header-model.ts`, `lib/chat/zaki-emoji.ts`, `lib/guide/tours.ts`, `server/chat/search.ts` |
| `semanticSearch` | 6 — `app/(app)/settings/page.tsx`, `components/control-panel/sections/features-section.tsx`, `lib/chat/customer-data-hint.ts`, `server/services/search-embed-index.ts`, `server/services/search-embeddings.ts`, `server/services/search-semantic.ts` |
| `economyMode` | 4 — `components/feature-switches.tsx`, `components/members/capability-panel.tsx`, `lib/feature-groups.ts`, `server/features-sql.ts` |
| `dbBackup` | 3 — `components/db-backup-card.tsx`, `lib/db-backup.ts`, `server/services/db-backup.ts` |
| `externalGateway` | 2 — `server/services/gateway-address.ts`, `server/services/owner-assistant-settings.ts` |
| `emailToTask` | 2 — `components/mail-to-task-card.tsx`, `server/services/mail-to-task.ts` |
| `apiDoor` | 4 — `server/door/messages.ts`, `server/services/api-door.ts`, `server/services/api-tokens.ts`, `server/services/botfather.ts` |
| `doorMessages` | 2 — `server/door/messages.ts`, `server/services/botfather.ts` |
| `omsLink` | 5 — `components/oms-link-card.tsx`, `server/chat/topics.ts`, `server/integrations/oms-sync.ts`, `server/services/oms-link.ts`, `server/services/order-state.ts` |
| `omsEvents` | 3 — `components/control-panel/sections/integrations-section.tsx`, `server/integrations/oms-events.ts`, `server/jobs/oms-daily-card.ts` |
| `navV2` | 9 — `app/(app)/boards/[id]/page.tsx`, `app/(app)/boards/[id]/trail/route.ts`, `app/(app)/page.tsx`, `app/(app)/projects/[id]/page.tsx`, `app/(app)/projects/[id]/timeline/page.tsx`, `app/api/workspaces/route.ts`, `server/policy/org-settings.ts`, `server/services/current-space.ts`, `server/services/landing.ts` |
| `themeSwitchFx` | 1 — `app/(app)/theme-gallery/page.tsx` |
| `themeV2Default` | 1 — `server/services/chat-prefs.ts` |
| `expenseForms` | 2 — `server/services/approval-forms.ts`, `server/services/approval-notify.ts` |
| `controlPanelV2` | 10 — `app/(app)/owner/page.tsx`, `app/(app)/owner/people/[id]/page.tsx`, `app/(app)/projects/page.tsx`, `app/(app)/settings/page.tsx`, `app/(app)/spaces/current/page.tsx`, `components/settings-me/server-data.ts`, `lib/nav/shell-v2.ts`, `server/services/control-panel.ts`, `server/services/first-steps.ts`, `server/services/space-settings.ts` |
| `spaceTemplates` | 2 — `app/api/workspaces/route.ts`, `components/space-templates/new-space-from-template.tsx` |
| `settingsOneDoor` | 4 — `components/settings-me/server-data.ts`, `lib/nav/shell-v2.ts`, `server/services/control-panel.ts`, `server/services/first-steps.ts` |
| `verifiedBadge` | 5 — `server/chat/list.ts`, `server/chat/redact.ts`, `server/chat/space-people.ts`, `server/chat/topics.ts`, `server/services/org-members.ts` |
| `meetingMinutes` | 3 — `server/calls/assistant-agent.ts`, `server/calls/minutes.ts`, `server/calls/transcripts.ts` |
| `chatSounds` | 1 — `app/api/me/route.ts` |
| `spaceBadges` | 1 — `app/api/workspaces/route.ts` |
| `voiceTelegram` | 1 — `server/chat/topics.ts` |
| `voiceLiveText` | 2 — `app/(app)/settings/me/[section]/page.tsx`, `server/chat/topics.ts` |
| `tgLook` | 2 — `app/(app)/chat/layout.tsx`, `server/chat/topics.ts` |
| `tgTabBar` | 3 — `app/(app)/profile/page.tsx`, `app/(app)/settings/me/[section]/page.tsx`, `app/(app)/settings/me/layout.tsx` |
| `botFather` | 3 — `server/services/bot-webhooks.ts`, `server/services/botfather.ts`, `server/services/bots.ts` |
| `groupPictures` | 1 — `server/chat/group-picture.ts` |
| `chatAutomation` | 3 — `app/(app)/settings/me/[section]/page.tsx`, `app/api/me/settings/route.ts`, `server/chat/away.ts` |
| `tgPhone` | 3 — `app/(app)/settings/me/[section]/page.tsx`, `app/(app)/settings/me/layout.tsx`, `server/services/sounds.ts` |
| `stories` | 3 — `app/(app)/chat/layout.tsx`, `components/chat/v2/stories/use-stories.tsx`, `server/services/stories.ts` |
| `storyCamera` | 1 — `app/(app)/chat/layout.tsx` |
| `videoNotes` | 2 — `server/chat/attachments.ts`, `server/chat/topics.ts` |
| `chatGifs` | 3 — `app/(app)/settings/me/[section]/page.tsx`, `server/chat/gifs.ts`, `server/chat/topics.ts` |
| `chatTypeSounds` | 1 — `app/(app)/settings/me/[section]/page.tsx` |
| `chatLocation` | 2 — `server/chat/location.ts`, `server/chat/topics.ts` |
| `chatReplyElsewhere` | 2 — `server/chat/cross-reply.ts`, `server/chat/topics.ts` |
| `chatEditMedia` | 2 — `server/chat/messages.ts`, `server/chat/topics.ts` |
| `chatPollExtras` | 3 — `server/chat/messages.ts`, `server/chat/polls.ts`, `server/chat/topics.ts` |
| `chatArticles` | 2 — `server/chat/messages.ts`, `server/chat/topics.ts` |

## 9. What this map noticed

Written down, not fixed: Phase E decides what becomes a PR. Every item was read in the code, not guessed.

- **Every guarded route asks a guard — none compares a role name.** 476 of 482 routes open with a function from §3; the other 6 are the doors listed in §5.
- **Two doors carry most of the traffic.** `activeOrgCtx()` and `requireActor()` are the first call of 352 routes; both re-read the membership and its status from the database on every request, so a suspension takes effect on the next call, not on the next sign-in.
- **21 route handlers write to the database themselves instead of calling a service.** 12 of them write their own `audit()` row (`/api/auth/app-sign-in/exchange`, `/api/auth/login`, `/api/boards`, `/api/boards/[id]`, `/api/boards/[id]/columns`, `/api/boards/[id]/columns/[columnId]`, `/api/labels`, `/api/me/logout-everywhere`, `/api/organizations/[id]`, `/api/projects`, `/api/projects/[id]`, `/api/workspaces/[id]`); 2 write a task-feed row instead (`/api/tasks/[id]/comments`, `/api/tasks/[id]/comments/[commentId]`); 7 write neither (`/api/me/digits`, `/api/me/switch`, `/api/me/task-filters`, `/api/me/theme`, `/api/notifications/[id]`, `/api/notifications/read`, `/mcp`); 6 of those are one person's own preference (`/api/me/digits`, `/api/me/switch`, `/api/me/task-filters`, `/api/me/theme`, `/api/notifications/[id]`, `/api/notifications/read`), which is right; the 1 left (`/mcp`) are the ones Phase E looks at. Nothing is silently lost today, but *who may, what is logged and what is notified* lives in the handler, not in one place. No screen file writes directly: every write comes through `/api`.
- **26 models are written from more than three files** — see §7 for the list. Those are where a new invariant has to be added more than once, and where a half-written row is possible if one caller forgets a field.

