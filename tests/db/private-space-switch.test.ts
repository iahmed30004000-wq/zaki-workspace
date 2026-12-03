/**
 * «مساحة خاصة» — the switch itself and every way a person (or a program) could get INTO a private space, over a real database:
 * who may flip it, who may add people while it is on, that both are written to the activity log, and that switching it off
 * brings the ordinary rules back. What a private space SHOWS is tests/db/private-space-matrix.test.ts.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import * as privacyRoute from "@/app/api/workspaces/[id]/privacy/route";
import * as spaceRoute from "@/app/api/workspaces/[id]/route";
import * as membersRoute from "@/app/api/workspaces/[id]/members/route";
import * as accountsRoute from "@/app/api/organizations/[id]/members/route";
import * as accountRoute from "@/app/api/organizations/[id]/members/[userId]/route";
import * as doorBoardsRoute from "@/app/api/v1/boards/route";
import { requireActor } from "@/server/policy/actor";
import { createApiToken } from "@/server/services/api-tokens";
import { createBot } from "@/server/services/bots";
import { alignDepartmentSpace, syncDepartmentSpace, ensureDepartmentSpace } from "@/server/services/department-space";
import { spaceSettingsFor } from "@/server/services/space-settings";
import { spacesScreenFor } from "@/server/services/space-manage";
import { setSpaceArchived } from "@/server/services/space-manage";
import { spaceContents } from "@/server/services/space-delete";
import { dispatchEvent } from "@/server/services/n8n";
import { pushNotification, pushNotificationInTx } from "@/server/notify";
import { createTask, updateTask } from "@/server/services/tasks";
import { eligibleApprovers } from "@/server/services/approval-access";
import { loadAssistantWork } from "@/server/services/assistant-work";
import { keyResultsOf } from "@/server/services/okr";
import { addPersonToHq, ensureHqSpace } from "@/server/chat/hq";
import { notifyMessageToAudience } from "@/server/chat/notify";
import { audienceOfSpace, sealedSpaceIds } from "@/server/policy/private-space";
import { call, db, loginAs, makeOrg, makeProject, makeTask, makeUser, makeWorkspace, uid } from "./helpers";
import { connectN8nDirect, stubFetch } from "./integrations-helpers";

const WHO = ["primary", "partner", "partnerIn", "admin", "lead", "member", "keeper", "guest"] as const;
type Who = (typeof WHO)[number];
const RANK = { primary: "OWNER", partner: "OWNER", partnerIn: "OWNER", admin: "ADMIN", lead: "LEAD", member: "MEMBER", keeper: "MEMBER", guest: "GUEST" } as const;
const WORD = "سرالمفتاح";

async function world() {
  const org = await makeOrg();
  const orgId = org.id;
  await db.organization.update({ where: { id: orgId }, data: { settings: { features: { apiDoor: true, doorMessages: true, botFather: true, okr: true, ownerBoard: true, assistantWorkData: true, approvals: true } } } });
  const people = {} as Record<Who, { id: string }>;
  for (const who of WHO) people[who] = await makeUser({ orgId, role: RANK[who], name: `s-${who}` });
  await db.organizationMember.updateMany({ where: { organizationId: orgId, userId: { in: [people.partner.id, people.partnerIn.id] } }, data: { primaryOwner: false } });
  const space = await makeWorkspace(orgId, [{ userId: people.member.id }, { userId: people.keeper.id, role: "ADMIN" }, { userId: people.partnerIn.id }], `مساحة ${WORD}`);
  const { project, board, todo } = await makeProject(space.id);
  const task = await makeTask({ orgId, workspaceId: space.id, projectId: project.id, boardId: board.id, columnId: todo.id, creatorId: people.member.id, assigneeId: people.member.id, title: `مهمة ${WORD}`, dueDate: new Date(Date.now() + 86_400_000) });
  return { orgId, people, space, project, board, todo, task };
}
type World = Awaited<ReturnType<typeof world>>;

const as = (w: World, who: Who) => loginAs(w.people[who].id);
const ctx = (w: World, who: Who) => ({ orgId: w.orgId, userId: w.people[who].id, orgRole: RANK[who] });
const actorOf = async (w: World, who: Who) => {
  await as(w, who);
  return requireActor();
};
async function flip(w: World, who: Who, on: boolean) {
  await as(w, who);
  return call(privacyRoute.PUT, { method: "PUT", params: { id: w.space.id }, body: { private: on } });
}
const isPrivate = async (w: World) => (await db.workspace.findUniqueOrThrow({ where: { id: w.space.id }, select: { isPrivate: true } })).isPrivate;
const logged = (w: World, action: string) => db.auditLog.findMany({ where: { orgId: w.orgId, workspaceId: w.space.id, action }, orderBy: { createdAt: "asc" } });
async function add(w: World, who: Who, userId: string) {
  await as(w, who);
  return call(membersRoute.POST, { params: { id: w.space.id }, body: { addUserIds: [userId] } });
}
const rowOf = (w: World, userId: string, spaceId = w.space.id) => db.workspaceMember.findUnique({ where: { workspaceId_userId: { workspaceId: spaceId, userId } } });
const errorOf = (r: { json: Record<string, unknown> | null }) => JSON.stringify(r.json);

describe("the switch «مساحة خاصة»", () => {
  it("is off on every new space", async () => {
    const w = await world();
    expect(await isPrivate(w)).toBe(false);
  });

  it("is the primary owner's alone: a partner, the space's own admin, a member, an ADMIN, a LEAD and a guest are refused", async () => {
    const w = await world();
    for (const who of ["partner", "partnerIn", "keeper", "member", "admin", "lead", "guest"] as const) {
      const r = await flip(w, who, true);
      expect([403, 404], who).toContain(r.status);
      expect(await isPrivate(w), who).toBe(false);
    }
    expect((await flip(w, "primary", true)).status).toBe(200);
    expect(await isPrivate(w)).toBe(true);
    // and nobody else turns it off either, not even somebody inside it
    for (const who of ["partner", "partnerIn", "keeper", "member", "admin", "lead", "guest"] as const) {
      const r = await flip(w, who, false);
      expect([403, 404], who).toContain(r.status);
      expect(await isPrivate(w), who).toBe(true);
    }
    // the space's other door cannot carry it: an extra field is not read
    await as(w, "keeper");
    expect((await call(spaceRoute.PATCH, { method: "PATCH", params: { id: w.space.id }, body: { name: "اسم جديد", isPrivate: false, private: false } })).status).toBe(200);
    expect(await isPrivate(w)).toBe(true);
  });

  it("writes who, which space and on or off to the activity log; asking for what it already is writes nothing", async () => {
    const w = await world();
    await flip(w, "primary", true);
    await flip(w, "primary", true);
    await flip(w, "primary", false);
    const on = await logged(w, "workspace.private_on");
    const off = await logged(w, "workspace.private_off");
    expect(on.map((l) => [l.actorId, l.target])).toEqual([[w.people.primary.id, w.space.id]]);
    expect(off.map((l) => [l.actorId, l.target])).toEqual([[w.people.primary.id, w.space.id]]);
  });

  it("tells every open screen that its person's access changed", async () => {
    const w = await world();
    await flip(w, "primary", true);
    const events = await db.realtimeEvent.findMany({ where: { orgId: w.orgId, kind: "membership.changed" } });
    const told = new Set(events.map((e) => (e.ids as { targetUserId?: string }).targetUserId));
    for (const who of WHO) expect(told.has(w.people[who].id), who).toBe(true);
  });

  it("is drawn for the primary owner only", async () => {
    const w = await world();
    await db.organization.update({ where: { id: w.orgId }, data: { settings: { features: { controlPanelV2: true, ownerBoard: true } } } });
    expect((await spaceSettingsFor(await actorOf(w, "primary"), w.space.id)).privacy).toEqual({ on: false });
    for (const who of ["partner", "partnerIn", "keeper", "member"] as const) {
      expect((await spaceSettingsFor(await actorOf(w, who), w.space.id)).privacy, who).toBeUndefined();
    }
    await flip(w, "primary", true);
    expect((await spaceSettingsFor(await actorOf(w, "primary"), w.space.id)).privacy).toEqual({ on: true });
    const inside = await spaceSettingsFor(await actorOf(w, "keeper"), w.space.id);
    expect([inside.privacy, inside.isPrivate]).toEqual([undefined, true]);
    await expect(spaceSettingsFor(await actorOf(w, "partner"), w.space.id)).rejects.toThrow("workspace.not_found");
    // «كل المساحات» marks it for the people who see it
    const cards = (await spacesScreenFor(await actorOf(w, "partnerIn"))).cards;
    expect(cards.find((c) => c.id === w.space.id)?.isPrivate).toBe(true);
  });
});

describe("adding a person to a private space is the primary owner's alone", () => {
  it("ON: the space's admin and a partner inside it are refused, a partner outside cannot even open the door; the primary owner adds, and it is logged", async () => {
    const w = await world();
    await flip(w, "primary", true);
    const target = w.people.lead.id;
    for (const who of ["keeper", "partnerIn"] as const) {
      const r = await add(w, who, target);
      expect(r.status, who).toBe(403);
      expect(errorOf(r)).toContain("spaces.private_add_owner_only");
    }
    for (const who of ["partner", "admin", "member", "lead"] as const) expect((await add(w, who, target)).status, who).toBe(403);
    expect(await rowOf(w, target)).toBeNull();
    expect((await add(w, "primary", target)).status).toBe(200);
    expect(await rowOf(w, target)).not.toBeNull();
    const lines = await logged(w, "workspace.private_members_changed");
    expect(lines.map((l) => [l.actorId, l.meta])).toEqual([[w.people.primary.id, { added: [target] }]]);
  });

  it("ON: the members' door says who may add; taking somebody out is as before, and logged", async () => {
    const w = await world();
    await flip(w, "primary", true);
    await as(w, "keeper");
    expect((await call(membersRoute.GET, { params: { id: w.space.id } })).json).toMatchObject({ private: true, canAdd: false, canManage: true });
    expect((await call(membersRoute.DELETE, { method: "DELETE", url: `http://localhost/x?userId=${w.people.member.id}`, params: { id: w.space.id } })).status).toBe(200);
    await as(w, "primary");
    expect((await call(membersRoute.GET, { params: { id: w.space.id } })).json).toMatchObject({ private: true, canAdd: true });
    const lines = await logged(w, "workspace.private_members_changed");
    expect(lines.at(-1)?.meta).toEqual({ removed: [w.people.member.id] });
    // taken out: the space is closed to them at once
    expect(await sealedSpaceIds(w.people.member.id, w.orgId)).toEqual([w.space.id]);
  });

  it("OFF (never on, and on then off): the space's admin and a partner add people as always, and no private line is written", async () => {
    const w = await world();
    expect((await add(w, "keeper", w.people.lead.id)).status).toBe(200);
    await as(w, "keeper");
    expect((await call(membersRoute.GET, { params: { id: w.space.id } })).json).not.toHaveProperty("canAdd");
    await flip(w, "primary", true);
    expect((await add(w, "keeper", w.people.admin.id)).status).toBe(403);
    await flip(w, "primary", false);
    expect((await add(w, "keeper", w.people.admin.id)).status).toBe(200);
    expect((await add(w, "partner", w.people.guest.id)).status).toBe(200);
    expect(await logged(w, "workspace.private_members_changed")).toEqual([]);
  });

  it("ON: a new account is not put in it by anybody but the primary owner", async () => {
    const w = await world();
    await flip(w, "primary", true);
    const body = () => ({ name: "حساب جديد", username: `u${uid()}`, role: "MEMBER", workspaceIds: [w.space.id] });
    for (const who of ["partnerIn", "partner"] as const) {
      await as(w, who);
      const r = await call(accountsRoute.POST, { params: { id: w.orgId }, body: body() });
      expect([403, 422], who).toContain(r.status);
    }
    expect(await db.workspaceMember.count({ where: { workspaceId: w.space.id } })).toBe(3);
    await as(w, "primary");
    expect((await call(accountsRoute.POST, { params: { id: w.orgId }, body: body() })).status).toBe(201);
    expect(await db.workspaceMember.count({ where: { workspaceId: w.space.id } })).toBe(4);
    expect(await logged(w, "workspace.private_members_changed")).toHaveLength(1);
    // switched off: a partner puts a new account in it again
    await flip(w, "primary", false);
    await as(w, "partner");
    expect((await call(accountsRoute.POST, { params: { id: w.orgId }, body: body() })).status).toBe(201);
  });

  it("ON: handing a leaver's work to somebody outside never lets them in, unless the primary owner does it", async () => {
    const w = await world();
    await flip(w, "primary", true);
    const offboard = (userId: string, to: string) => call(accountRoute.DELETE, { method: "DELETE", url: `http://localhost/x?transferTo=${to}`, params: { id: w.orgId, userId } });
    // a partner (owner rank, outside the space) as the receiver, asked for by another partner
    await as(w, "partnerIn");
    const refused = await offboard(w.people.member.id, w.people.partner.id);
    expect(refused.status).toBe(403);
    expect(errorOf(refused)).toContain("accounts.transfer_needs_space_access");
    expect(await rowOf(w, w.people.partner.id)).toBeNull();
    await as(w, "primary");
    expect((await offboard(w.people.member.id, w.people.partner.id)).status).toBe(200);
    expect(await rowOf(w, w.people.partner.id)).not.toBeNull();
    const lines = await logged(w, "workspace.private_members_changed");
    expect(lines.map((l) => l.meta)).toEqual(expect.arrayContaining([{ added: [w.people.partner.id] }, { removed: [w.people.member.id] }]));
  });

  it("ON: a change of somebody's role inside it is logged too, whoever moves it (a rank change, a department's lead)", async () => {
    const w = await world();
    await flip(w, "primary", true);
    await as(w, "primary");
    expect((await call(accountRoute.PATCH, { method: "PATCH", params: { id: w.orgId, userId: w.people.keeper.id }, body: { role: "GUEST" } })).status).toBe(200);
    const lines = await logged(w, "workspace.private_members_changed");
    expect(lines.map((l) => [l.actorId, l.meta])).toEqual([[w.people.primary.id, { demoted: [w.people.keeper.id] }]]);

    const dept = await db.department.create({ data: { orgId: w.orgId, name: "قسم", leadId: w.people.member.id } });
    const spaceId = await ensureDepartmentSpace(w.orgId, { id: dept.id, name: dept.name, emoji: null });
    await db.workspace.update({ where: { id: spaceId }, data: { isPrivate: true } });
    await db.workspaceMember.upsert({ where: { workspaceId_userId: { workspaceId: spaceId, userId: w.people.member.id } }, create: { workspaceId: spaceId, userId: w.people.member.id }, update: { role: "MEMBER" } });
    await alignDepartmentSpace(w.orgId, dept.id, w.people.primary.id);
    const promoted = await db.auditLog.findMany({ where: { orgId: w.orgId, workspaceId: spaceId, action: "workspace.private_members_changed" } });
    expect(promoted.map((l) => l.meta)).toEqual([{ promoted: [w.people.member.id] }]);
  });

  it("ON: a bot is a new account in the space, so only the primary owner makes one there", async () => {
    const w = await world();
    await flip(w, "primary", true);
    const make = (who: Who) => createBot(ctx(w, who), { name: "بوت", username: `b${uid()}_bot`, workspaceId: w.space.id });
    await expect(make("partnerIn")).rejects.toThrow("spaces.private_add_owner_only");
    await expect(make("partner")).rejects.toThrow("bots.space_not_found");
    const made = await make("primary");
    expect(made.bot.workspaceId).toBe(w.space.id);
    await flip(w, "primary", false);
    await expect(make("partnerIn")).resolves.toBeTruthy();
  });

  it("ON: a department's list puts nobody into its private space; OFF it does, as before", async () => {
    const w = await world();
    const dept = await db.department.create({ data: { orgId: w.orgId, name: "قسم" } });
    const spaceId = await ensureDepartmentSpace(w.orgId, { id: dept.id, name: dept.name, emoji: null });
    await db.workspace.update({ where: { id: spaceId }, data: { isPrivate: true } });
    await syncDepartmentSpace(w.orgId, dept.id, { add: [w.people.member.id] });
    expect(await rowOf(w, w.people.member.id, spaceId)).toBeNull();
    await db.workspace.update({ where: { id: spaceId }, data: { isPrivate: false } });
    await syncDepartmentSpace(w.orgId, dept.id, { add: [w.people.member.id] });
    expect(await rowOf(w, w.people.member.id, spaceId)).not.toBeNull();
  });

  it("ON for «الشركة»: nobody new is put in it by itself", async () => {
    const w = await world();
    const hq = await db.workspace.create({ data: { organizationId: w.orgId, name: "الشركة", slug: `hq-${uid()}`, kind: "HQ", systemKey: "hq", isPrivate: true } });
    await addPersonToHq(w.orgId, w.people.member.id, "MEMBER");
    expect(await rowOf(w, w.people.member.id, hq.id)).toBeNull();
    await db.workspace.update({ where: { id: hq.id }, data: { isPrivate: false } });
    await addPersonToHq(w.orgId, w.people.member.id, "MEMBER");
    expect(await rowOf(w, w.people.member.id, hq.id)).not.toBeNull();
  });
});

describe("doors that write, act or send for somebody outside a private space", () => {
  it("ON for «الشركة»: an old private chat with no space of its own still tells its person, as a personal notice", async () => {
    const w = await world();
    const hq = await ensureHqSpace(w.orgId, "الشركة");
    await db.workspace.update({ where: { id: hq }, data: { isPrivate: true } });
    const dm = await db.conversation.create({ data: { orgId: w.orgId, kind: "DM", dmKey: `dm-${uid()}`, members: { create: [{ userId: w.people.admin.id }, { userId: w.people.lead.id }] } } });
    await notifyMessageToAudience({ conversationId: dm.id, authorId: w.people.admin.id, audienceIds: [w.people.lead.id], kind: "DM", title: "s-admin", preview: "مرحبا", messageId: uid() });
    const notices = await db.notification.findMany({ where: { userId: w.people.lead.id, type: "chat_message" } });
    expect(notices.map((n) => [n.workspaceId, n.organizationId])).toEqual([[null, w.orgId]]);
  });

  afterEach(() => vi.unstubAllGlobals());

  it("an owner-rank outsider cannot archive it, read what deleting it would take, make or move its cards by a service call", async () => {
    const w = await world();
    await flip(w, "primary", true);
    const partner = await actorOf(w, "partner");
    await expect(setSpaceArchived(partner, w.space.id, true)).rejects.toThrow("workspace.not_found");
    await expect(spaceContents(partner, w.space.id)).rejects.toThrow("workspace.not_found");
    await expect(createTask({ userId: partner.userId, orgId: w.orgId }, { workspaceId: w.space.id, projectId: w.project.id, boardId: w.board.id, title: "دخيل" })).rejects.toThrow("project.not_found");
    await expect(updateTask({ userId: partner.userId, orgId: w.orgId }, w.task.id, { title: "دخيل" })).rejects.toThrow("task.not_found");
    await flip(w, "primary", false);
    await expect(updateTask({ userId: partner.userId, orgId: w.orgId }, w.task.id, { title: "عادي" })).resolves.toBeTruthy();
  });

  it("a door key an outsider made stops working while it is private, and works again when it is not", async () => {
    const w = await world();
    const made = await createApiToken(await actorOf(w, "partner"), { name: "مفتاح", permissions: ["tasks.read"], workspaceId: w.space.id, expiresInDays: null });
    const knock = async () => (await call(doorBoardsRoute.GET, { headers: { authorization: `Bearer ${made.token}` } })).status;
    expect(await knock()).toBe(200);
    await flip(w, "primary", true);
    expect(await knock()).not.toBe(200);
    await flip(w, "primary", false);
    expect(await knock()).toBe(200);
  });

  it("nothing about it leaves for the company's outside automation", async () => {
    const w = await world();
    await connectN8nDirect(w.orgId, { url: "https://93.184.216.34/hook" });
    const { calls } = stubFetch();
    await flip(w, "primary", true);
    await dispatchEvent(w.orgId, "task.created", { taskId: w.task.id, number: w.task.number, title: w.task.title });
    expect(calls).toHaveLength(0);
    await flip(w, "primary", false);
    await dispatchEvent(w.orgId, "task.created", { taskId: w.task.id, number: w.task.number, title: w.task.title });
    expect(calls).toHaveLength(1);
  });

  it("notices: none is written for an outsider, on the ordinary writer and on a job's own transaction alike", async () => {
    const w = await world();
    await flip(w, "primary", true);
    for (const who of WHO) await pushNotification({ userId: w.people[who].id, type: "task_assigned", title: "على", workspaceId: w.space.id });
    for (const who of WHO) await db.$transaction(async (tx) => void (await pushNotificationInTx(tx, { userId: w.people[who].id, type: "task_assigned", title: "داخل", workspaceId: w.space.id, organizationId: w.orgId })));
    const inside = ["primary", "partnerIn", "member", "keeper"].map((who) => w.people[who as Who].id).sort();
    for (const title of ["على", "داخل"]) {
      expect((await db.notification.findMany({ where: { title, workspaceId: w.space.id } })).map((n) => n.userId).sort()).toEqual(inside);
    }
    expect((await audienceOfSpace(w.space.id, WHO.map((who) => w.people[who].id))).sort()).toEqual(inside);
  });

  it("an owner-rank outsider is not offered as an approver, and a company goal does not name what it links to inside", async () => {
    const w = await world();
    const goal = await db.goal.create({ data: { orgId: w.orgId, creatorId: w.people.member.id, title: "هدف الشركة", period: "MONTHLY", periodStart: new Date(), periodEnd: new Date(Date.now() + 86_400_000) } });
    await db.keyResult.create({ data: { goalId: goal.id, title: "نتيجة", startValue: 0, targetValue: 10, currentValue: 0, position: 0, linkedProjectId: w.project.id } });
    const linkedFor = async (who: Who) => (await keyResultsOf([goal.id], { userId: w.people[who].id, orgId: w.orgId })).get(goal.id)?.[0]?.linked?.kind ?? null;
    const approvers = async () => (await eligibleApprovers(w.orgId, w.space.id)).map((c) => c.id);
    expect([await linkedFor("partner"), (await approvers()).includes(w.people.partner.id)]).toEqual(["project", true]);
    await flip(w, "primary", true);
    expect([await linkedFor("partner"), (await approvers()).includes(w.people.partner.id)]).toEqual([null, false]);
    expect([await linkedFor("primary"), (await approvers()).includes(w.people.primary.id)]).toEqual(["project", true]);
  });

  it("the assistant's picture written into a conversation holds no private space but the conversation's own", async () => {
    const w = await world();
    const picture = async (readIn: string | null) => JSON.stringify(await loadAssistantWork({ orgId: w.orgId, userId: w.people.primary.id, role: "OWNER" }, { allowNames: false, allowTitles: true, local: false, readIn }));
    expect(await picture(null)).toContain(WORD);
    await flip(w, "primary", true);
    expect(await picture(null)).not.toContain(WORD);
    expect(await picture(w.space.id)).toContain(WORD);
  });
});
