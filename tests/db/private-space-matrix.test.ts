/**
 * «مساحة خاصة» — the privacy matrix of the per-space switch (the owner's order of 2026-12-03).
 *
 * One space with real content, eight kinds of person, and every surface that can show the space or something in it. Each row
 * says who sees it in an ORDINARY space (`off`). With the switch ON the expected answer is never written by hand: it is
 * `off AND inside`, where inside is the space's own members and the company's primary owner. The same row is asked three
 * times: never switched on, switched on, switched off again (everything back as it was).
 *
 * A red cell means the CODE is wrong. Never loosen a cell without the owner's recorded answer. A new place that shows a
 * space's content adds one row here.
 *
 * The switch is set on the row directly, so this file also runs against the code from before the switch existed (that run is
 * the proof the ON rows were open): the switch's own door is tests/db/private-space-switch.test.ts.
 */
import { afterAll, describe, expect, it } from "vitest";
import * as spacesRoute from "@/app/api/workspaces/route";
import * as spaceRoute from "@/app/api/workspaces/[id]/route";
import * as membersRoute from "@/app/api/workspaces/[id]/members/route";
import * as projectsRoute from "@/app/api/projects/route";
import * as tasksRoute from "@/app/api/tasks/route";
import * as taskRoute from "@/app/api/tasks/[id]/route";
import * as commentsRoute from "@/app/api/tasks/[id]/comments/route";
import * as boardRoute from "@/app/api/boards/[id]/route";
import * as searchRoute from "@/app/api/search/route";
import * as conversationRoute from "@/app/api/chat/conversations/[id]/route";
import * as messagesRoute from "@/app/api/chat/conversations/[id]/messages/route";
import * as spaceTopicsRoute from "@/app/api/chat/spaces/[spaceId]/topics/route";
import * as fileRoute from "@/app/api/files/[id]/route";
import { requireActor } from "@/server/policy/actor";
import { SPACE_COOKIE, bellWhere, resolveCurrentSpace } from "@/server/services/current-space";
import { accessibleWorkspaceIds } from "@/server/services/access";
import { chatList } from "@/server/chat/list";
import { chatHome } from "@/server/chat/home";
import { searchChat } from "@/server/chat/search";
import { unreadBySpace } from "@/server/chat/unread";
import { listOversight } from "@/server/chat/oversight";
import { readArchive, readArchiveFilterOptions } from "@/server/chat/archive";
import { listGroups } from "@/server/chat/groups";
import { openDm } from "@/server/chat/dm";
import { presenceRoster } from "@/server/services/presence-roster";
import { addClient, deliverEvent, filterVisible, resetHubForTests, type RtEvent } from "@/server/realtime/hub";
import { setPolicyStubs } from "@/server/realtime/policy-gate";
import { pushNotification } from "@/server/notify";
import { buildFeedFor } from "@/server/services/calendar-feed";
import { createTask } from "@/server/services/tasks";
import { openRewardTotals } from "@/server/services/rewards";
import { boardAccess } from "@/server/policy/board";
import { loadPerson } from "@/server/services/owner-board";
import { loadScope } from "@/server/services/owner-assistant-data";
import { loadPanelReports, controlPanelAccess } from "@/server/services/control-panel";
import { managedSpacesOf } from "@/server/services/stale-tasks";
import { timeReport } from "@/server/services/time-tracking";
import { getApproval, createApproval } from "@/server/services/approvals";
import { listApiTokens, createApiToken } from "@/server/services/api-tokens";
import { createBot, listBots } from "@/server/services/bots";
import { getProfileForViewer } from "@/server/services/users";
import { listOrgMembers } from "@/server/services/org-members";
import { readCard } from "@/server/services/cards";
import { readDocument } from "@/server/services/documents";
import { goalAccess } from "@/server/services/okr";
import { listIdeas } from "@/server/services/ideas";
import { loadCallFacts, canJoinCall } from "@/server/policy/call";
import { getKnowledgeSettings } from "@/server/services/knowledge";
import { spacesScreenFor } from "@/server/services/space-manage";
import { call, db, loginAs, makeProject, makeTask, makeUser, makeWorkspace, makeOrg, uid } from "./helpers";

// ───────────────────────────── the people ─────────────────────────────
const WHO = ["primary", "partner", "partnerIn", "admin", "lead", "member", "keeper", "guest"] as const;
type Who = (typeof WHO)[number];
//            the primary owner (NOT in the space) · a partner outside it · a partner inside it · an ADMIN outside · a LEAD outside
//            · a member of the space · the space's own ADMIN (a plain member of the company) · an external partner outside
const INSIDE: Record<Who, boolean> = { primary: true, partner: false, partnerIn: true, admin: false, lead: false, member: true, keeper: true, guest: false };
const RANK = { primary: "OWNER", partner: "OWNER", partnerIn: "OWNER", admin: "ADMIN", lead: "LEAD", member: "MEMBER", keeper: "MEMBER", guest: "GUEST" } as const;

const WORD = "كلمةسريةخاصة";

type World = Awaited<ReturnType<typeof world>>;
let cached: Promise<World> | null = null;
const getWorld = () => (cached ??= world());

async function world() {
  const org = await makeOrg();
  const orgId = org.id;
  const features = { ownerBoard: true, controlPanel: true, controlPanelV2: true, timeTracking: true, taskRewards: true, approvals: true, okr: true, apiDoor: true, doorMessages: true, botFather: true, calls: true, knowledgeCards: true, ownerAssistant: true };
  await db.organization.update({ where: { id: orgId }, data: { settings: { features } } });
  const people = {} as Record<Who, { id: string; name: string }>;
  for (const who of WHO) people[who] = await makeUser({ orgId, role: RANK[who], name: `p-${who}` });
  // every OWNER fixture is born the primary owner: the two partners are not
  await db.organizationMember.updateMany({ where: { organizationId: orgId, userId: { in: [people.partner.id, people.partnerIn.id] } }, data: { primaryOwner: false } });
  const space = await makeWorkspace(orgId, [{ userId: people.member.id }, { userId: people.keeper.id, role: "ADMIN" }, { userId: people.partnerIn.id }], `مساحة ${WORD}`);
  const hq = await db.workspace.create({
    data: { organizationId: orgId, name: "الشركة", slug: `hq-${uid()}`, kind: "HQ", systemKey: "hq", members: { create: (["admin", "lead", "member", "keeper"] as const).map((w) => ({ userId: people[w].id })) } },
  });
  const { project, board, todo } = await makeProject(space.id, `مشروع ${WORD}`);
  const tomorrow = new Date(Date.now() + 86_400_000);
  const base = { orgId, workspaceId: space.id, projectId: project.id, boardId: board.id, columnId: todo.id };
  const task = await makeTask({ ...base, creatorId: people.member.id, assigneeId: people.member.id, title: `مهمة ${WORD}`, dueDate: tomorrow });
  await db.task.update({ where: { id: task.id }, data: { rewardStatus: "OPEN", rewardAmountMinor: 700, rewardCurrency: "JOD" } });
  await db.taskComment.create({ data: { taskId: task.id, authorId: people.member.id, body: `تعليق ${WORD}` } });
  // a card of everybody's own, for the calendar feed (it holds only the viewer's tasks)
  const shared = await makeTask({ ...base, creatorId: people.member.id, assigneeId: people.keeper.id, title: `تقويم ${WORD}`, dueDate: tomorrow });
  await db.taskCoAssignee.createMany({ data: WHO.filter((w) => w !== "keeper").map((w) => ({ taskId: shared.id, userId: people[w].id })) });

  // ---- the talk ----
  const topic = await db.conversation.create({ data: { orgId, kind: "TOPIC", spaceId: space.id, title: `موضوع ${WORD}` } });
  const said = await db.chatMessage.create({ data: { orgId, conversationId: topic.id, authorId: people.member.id, body: `رسالة ${WORD}` } });
  await db.chatMessage.create({ data: { orgId, conversationId: topic.id, authorId: people.member.id, body: `محذوفة ${WORD}`, deletedAt: new Date(), deletedById: people.member.id } });
  // a topic everybody has once opened (a row of their own), for the unread numbers
  const joined = await db.conversation.create({ data: { orgId, kind: "TOPIC", spaceId: space.id, title: "انضم" } });
  await db.conversationMember.createMany({ data: WHO.map((w) => ({ conversationId: joined.id, userId: people[w].id, lastReadAt: new Date(0) })) });
  const writer = await makeUser({ orgId, role: "MEMBER", name: "Writer" });
  await db.chatMessage.create({ data: { orgId, conversationId: joined.id, authorId: writer.id, body: "جديدة" } });
  const pair = [people.member.id, people.keeper.id].sort();
  const dm = await db.conversation.create({ data: { orgId, kind: "DM", spaceId: space.id, dmKey: `${pair.join("|")}@${space.id}`, members: { create: pair.map((userId) => ({ userId })) } } });
  await db.chatMessage.create({ data: { orgId, conversationId: dm.id, authorId: people.member.id, body: `خاص ${WORD}` } });
  const group = await db.topicGroup.create({ data: { orgId, spaceId: space.id, name: `مجموعة ${WORD}` } });
  const meeting = await db.call.create({ data: { orgId, spaceId: space.id, title: `اجتماع ${WORD}`, startedById: people.member.id } });

  // ---- the other things a space holds ----
  const fileId = `f${uid()}`;
  await db.storedFile.create({ data: { id: fileId, orgId, uploaderId: people.member.id, familyId: fileId, name: `${WORD}.txt`, path: `t/${fileId}`, mimeType: "text/plain", size: 1, purpose: "LIBRARY", workspaceId: space.id } });
  const card = await db.card.create({ data: { orgId, workspaceId: space.id, createdById: people.member.id, kind: "NOTE", title: `لوحة ${WORD}`, data: { body: "x" } } });
  const doc = await db.document.create({ data: { orgId, workspaceId: space.id, createdById: people.member.id, lastEditorId: people.member.id, title: `مستند ${WORD}`, content: "نص", mentions: [] } });
  const goal = await db.goal.create({ data: { orgId, workspaceId: space.id, creatorId: people.member.id, title: `هدف ${WORD}`, period: "MONTHLY", periodStart: new Date(), periodEnd: tomorrow } });
  const idea = await db.idea.create({ data: { orgId, workspaceId: space.id, creatorId: people.member.id, title: `فكرة ${WORD}`, sharedAt: new Date() } });
  await loginAs(people.member.id);
  const approval = await createApproval(await requireActor(), { workspaceId: space.id, title: `طلب ${WORD}`, details: "", approverIds: [people.keeper.id], fileIds: [] } as never);
  await loginAs(people.primary.id);
  const token = await createApiToken(await requireActor(), { name: `مفتاح ${WORD}`, permissions: ["tasks.read"], workspaceId: space.id, expiresInDays: null });
  await loginAs(people.partnerIn.id);
  const bot = await createBot({ orgId, userId: people.partnerIn.id, orgRole: "OWNER" }, { name: "بوت", username: `b${uid()}_bot`, workspaceId: space.id });
  // a notice of each person about the space, written while it was ordinary
  for (const who of WHO) await db.notification.create({ data: { userId: people[who].id, type: "task_assigned", title: "قديم", body: WORD, workspaceId: space.id, organizationId: orgId } });

  return { org, orgId, people, space, hq, project, board, task, shared, topic, said, joined, dm, group, meeting, fileId, card, doc, goal, idea, approval, token, bot };
}

// ───────────────────────────── asking as a person ─────────────────────────────

const ctxOf = (w: World, who: Who) => ({ orgId: w.orgId, userId: w.people[who].id, orgRole: RANK[who] });
const signIn = (w: World, who: Who) => loginAs(w.people[who].id);
const actorOf = async (w: World, who: Who) => {
  await signIn(w, who);
  return requireActor();
};
/** «sees it» is true; a refusal of any kind (a thrown error) is false. */
const tried = async (ask: () => Promise<boolean>): Promise<boolean> => {
  try {
    return await ask();
  } catch (err) {
    // a broken fixture or a typing slip must never read as «refused»
    if (err instanceof TypeError || (err instanceof Error && /Prisma/.test(err.name))) throw err;
    return false;
  }
};
const ok = (res: { status: number }) => {
  if (res.status >= 500) throw new TypeError(`server error ${res.status}`);
  return res.status === 200;
};
const jar = () => (globalThis as { __zkCookieJar?: Map<string, string> }).__zkCookieJar!;
async function inSpace<T>(spaceId: string, ask: () => Promise<T>): Promise<T> {
  jar().set(SPACE_COOKIE, spaceId);
  try {
    return await ask();
  } finally {
    jar().delete(SPACE_COOKIE);
  }
}
const has = (value: unknown, text: string) => JSON.stringify(value ?? null).includes(text);

async function heardLive(w: World, who: Who, event: Omit<RtEvent, "id" | "orgId">): Promise<boolean> {
  resetHubForTests();
  setPolicyStubs({});
  const got: string[] = [];
  addClient({ userId: w.people[who].id, orgId: w.orgId, send: (s) => got.push(s), close: () => undefined });
  await deliverEvent({ id: "1", orgId: w.orgId, ...event });
  resetHubForTests();
  return got.some((s) => s.includes(`"kind":"${event.kind}"`));
}

// ───────────────────────────── the matrix: surface · who sees it in an ordinary space ─────────────────────────────
//                          primary partner partnerIn admin lead member keeper guest
const SEES_THE_SPACE = "1 1 1 0 0 1 1 0";
const OWNERS = "1 1 1 0 0 0 0 0";
const EVERYBODY = "1 1 1 1 1 1 1 1";

interface Surface {
  name: string;
  off: string;
  sees: (w: World, who: Who) => Promise<boolean>;
}

const SURFACES: Surface[] = [
  { name: "the spaces list (GET /api/workspaces)", off: SEES_THE_SPACE, sees: async (w, who) => { await signIn(w, who); const r = await call(spacesRoute.GET, { url: "http://localhost/api/workspaces" }); ok(r); return has(r.json, w.space.id); } },
  { name: "the current space (the cookie)", off: SEES_THE_SPACE, sees: async (w, who) => (await resolveCurrentSpace({ userId: w.people[who].id, orgId: w.orgId, role: RANK[who] }, w.space.id))?.id === w.space.id },
  { name: "accessibleWorkspaceIds", off: SEES_THE_SPACE, sees: async (w, who) => (await accessibleWorkspaceIds(w.people[who].id)).includes(w.space.id) },
  { name: "the space (GET /api/workspaces/[id])", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => { await signIn(w, who); return ok(await call(spaceRoute.GET, { params: { id: w.space.id } })); }) },
  { name: "its people (GET /api/workspaces/[id]/members)", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => { await signIn(w, who); return ok(await call(membersRoute.GET, { params: { id: w.space.id } })); }) },
  { name: "its projects (GET /api/projects)", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => { await signIn(w, who); const r = await call(projectsRoute.GET, { url: `http://localhost/api/projects?workspaceId=${w.space.id}` }); return ok(r) && has(r.json, w.project.id); }) },
  { name: "its tasks (GET /api/tasks)", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => { await signIn(w, who); const r = await call(tasksRoute.GET, { url: `http://localhost/api/tasks?workspaceId=${w.space.id}` }); return ok(r) && has(r.json, w.task.id); }) },
  { name: "one task (GET /api/tasks/[id])", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => { await signIn(w, who); return ok(await call(taskRoute.GET, { params: { id: w.task.id } })); }) },
  { name: "its comments", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => { await signIn(w, who); const r = await call(commentsRoute.GET, { params: { id: w.task.id } }); return ok(r) && has(r.json, WORD); }) },
  { name: "its board (GET /api/boards/[id])", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => { await signIn(w, who); return ok(await call(boardRoute.GET, { params: { id: w.board.id } })); }) },
  { name: "the search box, inside the space", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => { await signIn(w, who); return inSpace(w.space.id, async () => { const r = await call(searchRoute.GET, { url: `http://localhost/api/search?q=${encodeURIComponent(WORD)}` }); return ok(r) && has(r.json, w.task.id); }); }) },
  { name: "the calendar feed (.ics) of a person it names", off: SEES_THE_SPACE, sees: async (w, who) => (await buildFeedFor({ userId: w.people[who].id, orgId: w.orgId })).replace(/\r?\n[ \t]/g, "").includes(`task-${w.shared.id}@`) },
  { name: "a topic's door", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => { await signIn(w, who); return ok(await call(conversationRoute.GET, { params: { id: w.topic.id } })); }) },
  { name: "a topic's messages", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => { await signIn(w, who); const r = await call(messagesRoute.GET, { url: "http://localhost/x", params: { id: w.topic.id } }); return ok(r) && has(r.json, WORD); }) },
  { name: "the space's topics (forum view)", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => { await signIn(w, who); const r = await call(spaceTopicsRoute.GET, { params: { spaceId: w.space.id } }); return ok(r) && has(r.json, w.topic.id); }) },
  { name: "the one chat list", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => has((await chatList(ctxOf(w, who))).rows, w.space.id)) },
  { name: "the chat home", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => has((await chatHome(ctxOf(w, who))).spaces, w.topic.id)) },
  { name: "the chat search", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => (await searchChat(ctxOf(w, who), { id: w.space.id, isHq: false }, WORD)).messages.length > 0) },
  { name: "unread numbers of a topic they once opened", off: SEES_THE_SPACE, sees: async (w, who) => ((await unreadBySpace(ctxOf(w, who)))[w.space.id] ?? 0) > 0 },
  { name: "a private chat inside the space, read by oversight or as its person", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => { await signIn(w, who); return ok(await call(conversationRoute.GET, { params: { id: w.dm.id } })); }) },
  { name: "the owner's oversight list", off: OWNERS, sees: (w, who) => tried(async () => has((await listOversight(ctxOf(w, who), { limit: 100 })).items, w.dm.id)) },
  { name: "the archive (deleted messages)", off: OWNERS, sees: (w, who) => tried(async () => has((await readArchive(ctxOf(w, who), { type: "deleted" })).items, `محذوفة ${WORD}`)) },
  { name: "the archive's list of spaces", off: OWNERS, sees: (w, who) => tried(async () => has((await readArchiveFilterOptions(ctxOf(w, who))).spaces, w.space.id)) },
  { name: "the topic groups", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => has(await listGroups(ctxOf(w, who), w.space.id), w.group.id)) },
  { name: "listed among the space's people (the people dock)", off: "1 1 1 0 0 1 1 0", sees: async (w, who) => (await presenceRoster(w.orgId, w.people.member.id, { spaceId: w.space.id })).people.some((p) => p.userId === w.people[who].id) },
  { name: "can be written to inside the space (a private chat)", off: "1 1 1 0 0 0 1 0", sees: (w, who) => tried(async () => !!(await openDm(ctxOf(w, "member"), w.people[who].id, w.space.id)).id) },
  { name: "can be handed (or asked to take) a task of the space", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => !!(await createTask({ userId: w.people.member.id, orgId: w.orgId }, { workspaceId: w.space.id, projectId: w.project.id, boardId: w.board.id, title: "إسناد", assigneeId: w.people[who].id })).id) },
  { name: "the live line: a message of a topic", off: SEES_THE_SPACE, sees: (w, who) => heardLive(w, who, { kind: "message.created", ids: { conversationId: w.topic.id, spaceId: w.space.id } }) },
  { name: "the live line: an event about the space itself", off: EVERYBODY, sees: (w, who) => heardLive(w, who, { kind: "conversation.changed", ids: { spaceId: w.space.id } }) },
  { name: "the live line's replay: an event about the space itself", off: EVERYBODY, sees: async (w, who) => (await filterVisible(w.people[who].id, [{ id: "9", kind: "conversation.changed", ids: { spaceId: w.space.id } }])).length === 1 },
  { name: "a new notice about the space is written for them", off: EVERYBODY, sees: async (w, who) => { const title = `n-${uid()}`; await pushNotification({ userId: w.people[who].id, type: "task_assigned", title, workspaceId: w.space.id }); return (await db.notification.count({ where: { title } })) === 1; } },
  { name: "a notice that only links to a task of the space", off: EVERYBODY, sees: async (w, who) => { const title = `n-${uid()}`; await pushNotification({ userId: w.people[who].id, type: "task_assigned", title, linkUrl: `/tasks/${w.task.id}`, organizationId: w.orgId }); return (await db.notification.count({ where: { title } })) === 1; } },
  { name: "an old notice about the space in the bell", off: EVERYBODY, sees: async (w, who) => (await db.notification.count({ where: { AND: [bellWhere(w.people[who].id, w.space.id, w.orgId), { title: "قديم" }] } })) > 0 },
  { name: "the open-work number beside a colleague (company roster)", off: EVERYBODY, sees: async (w, who) => { const roster = await listOrgMembers({ userId: w.people[who].id, orgId: w.orgId, role: RANK[who], isOwner: RANK[who] === "OWNER", isPrimaryOwner: who === "primary" }); const n = roster.members.find((m) => m.id === w.people.member.id)?.openWork ?? 0; return n > 0; } },
  { name: "the space named in the company roster", off: SEES_THE_SPACE, sees: async (w, who) => has((await listOrgMembers({ userId: w.people[who].id, orgId: w.orgId, role: RANK[who], isOwner: RANK[who] === "OWNER", isPrimaryOwner: who === "primary" })).spaces, w.space.id) },
  { name: "shared spaces on a colleague's profile", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => has(await getProfileForViewer(w.people[who].id, w.people.member.id), w.space.id)) },
  { name: "«كل المساحات»", off: OWNERS, sees: (w, who) => tried(async () => has((await spacesScreenFor(await actorOf(w, who))).cards, w.space.id)) },
  { name: "a library file", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => { await signIn(w, who); return ok(await call(fileRoute.GET, { params: { id: w.fileId } })); }) },
  { name: "a card", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => !!(await readCard(await actorOf(w, who), w.card.id)).id) },
  { name: "a document", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => !!(await readDocument(await actorOf(w, who), w.doc.id)).id) },
  { name: "a goal", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => !!(await goalAccess(ctxOf(w, who), w.goal.id)).goal) },
  { name: "an idea the space shared with the company, in «الشركة»", off: "1 1 1 1 1 1 1 0", sees: (w, who) => tried(async () => has(await listIdeas(w.orgId, { viewerId: w.people[who].id, place: { spaceId: w.hq.id, isHq: true }, external: who === "guest" }), w.idea.id)) },
  { name: "an idea the space shared with the company, found by the search box in «الشركة»", off: "1 1 1 1 1 1 1 0", sees: (w, who) => tried(async () => { await signIn(w, who); return inSpace(w.hq.id, async () => { const r = await call(searchRoute.GET, { url: `http://localhost/api/search?q=${encodeURIComponent(WORD)}` }); return ok(r) && has(r.json?.["ideas"], w.idea.id); }); }) },
  { name: "an approval request", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => !!(await getApproval(await actorOf(w, who), w.approval.id)).id) },
  { name: "a meeting of the space", off: SEES_THE_SPACE, sees: async (w, who) => { const loaded = await loadCallFacts(w.people[who].id, w.meeting.id); return canJoinCall(loaded!.facts, loaded!.org); } },
  { name: "the owner's open reward totals", off: OWNERS, sees: async (w, who) => (await openRewardTotals({ orgId: w.orgId, userId: w.people[who].id })).some((r) => r.minor >= 700) },
  { name: "«لوحة المالك»: a colleague's page", off: "1 1 1 0 0 1 0 0", sees: (w, who) => tried(async () => has((await loadPerson(await boardAccess(await actorOf(w, who)), w.people.member.id, {})).open, w.task.id)) },
  { name: "the owner assistant's context", off: OWNERS, sees: (w, who) => tried(async () => { if (RANK[who] !== "OWNER") return false; const raw = await loadScope(await boardAccess(await actorOf(w, who)), { preset: "7" }); return has(raw.tasks, w.task.id) || has(raw.spaces, w.space.id); }) },
  { name: "the control panel's reports", off: OWNERS, sees: (w, who) => tried(async () => has((await loadPanelReports(await controlPanelAccess(await actorOf(w, who)))).spaces, w.space.id)) },
  { name: "«الشغل القديم»: a space they manage", off: "1 1 1 0 0 0 1 0", sees: async (w, who) => (await managedSpacesOf({ userId: w.people[who].id, orgId: w.orgId, role: RANK[who] })).some((s) => s.id === w.space.id) },
  { name: "the time report's spaces", off: SEES_THE_SPACE, sees: (w, who) => tried(async () => { await signIn(w, who); return has((await timeReport({} as never)).spaces, w.space.id); }) },
  { name: "the list of door keys", off: "1 1 1 1 0 0 0 0", sees: (w, who) => tried(async () => has((await listApiTokens(await actorOf(w, who))).tokens, w.token.item.id)) },
  { name: "the list of bots", off: "1 1 1 1 0 0 0 0", sees: (w, who) => tried(async () => has(await listBots(ctxOf(w, who)), w.space.id)) },
  { name: "the knowledge settings' list of spaces", off: OWNERS, sees: (w, who) => tried(async () => has((await getKnowledgeSettings(await actorOf(w, who))).spaces, w.space.id)) },
];

const row = (cells: string) => cells.split(" ").map((c) => c === "1");
const answers = async (w: World, s: Surface) => {
  const out: Record<string, boolean> = {};
  for (const who of WHO) out[who] = await s.sees(w, who);
  return out;
};
const expected = (s: Surface, on: boolean) => Object.fromEntries(WHO.map((who, i) => [who, row(s.off)[i]! && (!on || INSIDE[who])]));
const flip = (w: World, on: boolean) => db.workspace.update({ where: { id: w.space.id }, data: { isPrivate: on } });

afterAll(() => {
  resetHubForTests();
  setPolicyStubs({});
});

describe("private space matrix — the switch was never on: an ordinary space, as always", () => {
  it.each(SURFACES)("$name", async (s) => {
    const w = await getWorld();
    await flip(w, false);
    expect(await answers(w, s)).toEqual(expected(s, false));
  });
});

describe("private space matrix — the switch ON: only its members and the primary owner", () => {
  it.each(SURFACES)("$name", async (s) => {
    const w = await getWorld();
    await flip(w, true);
    expect(await answers(w, s)).toEqual(expected(s, true));
  });
});

describe("private space matrix — the switch OFF again: everything back as it was", () => {
  it.each(SURFACES)("$name", async (s) => {
    const w = await getWorld();
    await flip(w, false);
    expect(await answers(w, s)).toEqual(expected(s, false));
  });
});

describe("private space matrix — the other spaces of the company are untouched while one is private", () => {
  it("an ordinary space beside it still shows to every owner by rank, and to nobody new", async () => {
    const w = await getWorld();
    await flip(w, true);
    const other = await makeWorkspace(w.orgId, [{ userId: w.people.member.id }]);
    const seen: Record<string, boolean> = {};
    for (const who of WHO) seen[who] = (await accessibleWorkspaceIds(w.people[who].id)).includes(other.id);
    expect(seen).toEqual({ primary: true, partner: true, partnerIn: true, admin: false, lead: false, member: true, keeper: false, guest: false });
    await flip(w, false);
  });
});
