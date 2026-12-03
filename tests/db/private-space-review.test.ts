/**
 * «مساحة خاصة» — the findings of the independent security review of PR #404: ways around the switch that did not go through a
 * space's own door. Each one is asked with the switch ON (refused) and OFF (as it always was), against a real PostgreSQL.
 * (The search box is a row of tests/db/private-space-matrix.test.ts; the mailbox is in tests/db/mail-to-task.test.ts.)
 */
import { afterAll, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import type { Prisma } from "@prisma/client";
import * as messagesRoute from "@/app/api/chat/conversations/[id]/messages/route";
import { withFeature } from "@/lib/features";
import { setLocalTransportForTests, type LocalHttpRequest } from "@/server/ai/local-transport";
import { setCallsFetchForTests, roomOf } from "@/server/calls/livekit";
import { requireActor } from "@/server/policy/actor";
import { resetAccountPassword, setAccountStatus, updateAccount } from "@/server/services/accounts";
import { settleBotWebhooksForTests } from "@/server/services/bot-webhooks";
import { createBot, rotateBotToken, setBotWebhook } from "@/server/services/bots";
import { createDepartment, setMembers, updateDepartment } from "@/server/services/departments";
import { saveKnowledgeSettings } from "@/server/services/knowledge";
import { updateKeyResult } from "@/server/services/okr";
import { setSpacePrivacy } from "@/server/services/space-privacy";
import { call, db, loginAs, makeOrg, makeProject, makeUser, makeWorkspace, uid } from "./helpers";

const WHO = ["primary", "partner", "partnerIn", "admin", "lead", "member"] as const;
type Who = (typeof WHO)[number];
const RANK = { primary: "OWNER", partner: "OWNER", partnerIn: "OWNER", admin: "ADMIN", lead: "LEAD", member: "MEMBER" } as const;
const REFUSED = "accounts.private_member_owner_only";

const FEATURES = ["botFather", "apiDoor", "doorMessages", "autoTickets", "okr", "knowledgeCards", "calls"] as const;

async function world() {
  const org = await makeOrg();
  const orgId = org.id;
  let settings: unknown = {};
  for (const f of FEATURES) settings = withFeature(settings, f, true);
  await db.organization.update({ where: { id: orgId }, data: { settings: settings as Prisma.InputJsonValue } });
  const people = {} as Record<Who, { id: string }>;
  for (const who of WHO) people[who] = await makeUser({ orgId, role: RANK[who], name: `r-${who}` });
  await db.organizationMember.updateMany({ where: { organizationId: orgId, userId: { in: [people.partner.id, people.partnerIn.id] } }, data: { primaryOwner: false } });
  const space = await makeWorkspace(orgId, [{ userId: people.member.id }, { userId: people.partnerIn.id }], "مساحة المراجعة");
  const open = await makeWorkspace(orgId, [{ userId: people.member.id }, { userId: people.admin.id }], "مساحة عادية");
  const { project } = await makeProject(space.id, "مشروع سري");
  return { orgId, people, space, open, project };
}
type World = Awaited<ReturnType<typeof world>>;

const flip = (spaceId: string, on: boolean) => db.workspace.update({ where: { id: spaceId }, data: { isPrivate: on } });
const actorOf = async (w: World, who: Who) => {
  await loginAs(w.people[who].id);
  return requireActor();
};
const ctx = (w: World, who: Who) => ({ orgId: w.orgId, userId: w.people[who].id, orgRole: RANK[who] });
const handle = () => `b${uid().replace(/[^a-z0-9]/gi, "").toLowerCase().slice(0, 10)}_bot`;
const userOf = (id: string) => db.user.findUniqueOrThrow({ where: { id }, select: { passwordHash: true, username: true, email: true, name: true } });
const rowOf = (spaceId: string, userId: string) => db.workspaceMember.findUnique({ where: { workspaceId_userId: { workspaceId: spaceId, userId } } });

let sent: LocalHttpRequest[] = [];
const removed: string[] = [];
const rooms = new Map<string, string[]>();
const savedEnv: Record<string, string | undefined> = {};
const CALL_ENV = { LIVEKIT_URL: "wss://calls.test.local", LIVEKIT_API_KEY: "test-key", LIVEKIT_API_SECRET: "test-secret-0123456789-0123456789-abcd" };

beforeAll(() => {
  for (const [k, v] of Object.entries(CALL_ENV)) {
    savedEnv[k] = process.env[k];
    process.env[k] = v;
  }
});
afterAll(() => {
  for (const [k, v] of Object.entries(savedEnv)) {
    if (v === undefined) delete process.env[k];
    else process.env[k] = v;
  }
  setCallsFetchForTests(null);
});
beforeEach(() => {
  sent = [];
  removed.length = 0;
  rooms.clear();
  for (const m of ["log", "warn", "error"] as const) vi.spyOn(console, m).mockImplementation(() => undefined);
  setLocalTransportForTests(async (request) => {
    sent.push(request);
    return { status: 200, text: "{}" };
  });
  setCallsFetchForTests(async (input, init) => {
    const url = String(input);
    const body = JSON.parse(String(init?.body ?? "{}")) as { room: string; identity?: string };
    if (url.endsWith("/ListParticipants")) return Response.json({ participants: (rooms.get(body.room) ?? []).map((identity) => ({ identity, name: identity })) });
    if (url.endsWith("/RemoveParticipant")) removed.push(body.identity as string);
    return Response.json({});
  });
});

describe("a member of a private space cannot be signed in as: the credential doors are the primary owner's", () => {
  const attempts: Array<[string, (w: World, who: Who) => Promise<unknown>]> = [
    ["a password reset", async (w, who) => resetAccountPassword(await actorOf(w, who), w.people.member.id)],
    ["a password set on the account sheet", async (w, who) => updateAccount(await actorOf(w, who), w.people.member.id, { password: `Pw-${uid()}-Zz9!` })],
    ["a new username", async (w, who) => updateAccount(await actorOf(w, who), w.people.member.id, { username: `u${uid()}`.toLowerCase() })],
    ["a new e-mail", async (w, who) => updateAccount(await actorOf(w, who), w.people.member.id, { email: `${uid()}@example.com` })],
    [
      "a suspension undone (it hands out a new password)",
      async (w, who) => {
        await db.organizationMember.updateMany({ where: { organizationId: w.orgId, userId: w.people.member.id }, data: { status: "SUSPENDED" } });
        return setAccountStatus(await actorOf(w, who), w.people.member.id, { action: "reactivate" });
      },
    ],
  ];

  it.each(attempts)("ON: %s is refused to a partner, inside the space or not, and changes nothing; the primary owner does it", async (_name, attempt) => {
    const w = await world();
    await flip(w.space.id, true);
    const before = await userOf(w.people.member.id);
    for (const who of ["partner", "partnerIn"] as const) {
      await expect(attempt(w, who), who).rejects.toThrow(REFUSED);
      expect(await userOf(w.people.member.id), who).toEqual(before);
    }
    await expect(attempt(w, "primary")).resolves.toBeDefined();
    expect(await userOf(w.people.member.id)).not.toEqual(before);
  });

  it.each(attempts)("OFF (never on, and on then off): %s is a partner's to do as before", async (_name, attempt) => {
    const w = await world();
    await expect(attempt(w, "partner")).resolves.toBeDefined();
    await flip(w.space.id, true);
    await flip(w.space.id, false);
    await expect(attempt(w, "partner")).resolves.toBeDefined();
  });

  it("ON: what signs nobody in stays as before (a name), and so does a person who is in no private space", async () => {
    const w = await world();
    await flip(w.space.id, true);
    await expect(updateAccount(await actorOf(w, "partner"), w.people.member.id, { name: "اسم جديد" })).resolves.toBeDefined();
    await expect(resetAccountPassword(await actorOf(w, "partner"), w.people.lead.id)).resolves.toHaveProperty("temporaryPassword");
  });

  it("ON: a bot that is in it: its token and its address are the primary owner's alone; OFF they are as before", async () => {
    const w = await world();
    const inside = handle();
    const outside = handle();
    await createBot(ctx(w, "primary"), { name: "بوت داخلي", username: inside, workspaceId: w.space.id });
    const made = await createBot(ctx(w, "primary"), { name: "بوت خارجي", username: outside, workspaceId: w.open.id });
    const botUser = (await db.bot.findUniqueOrThrow({ where: { id: made.bot.id } })).userId;
    await db.workspaceMember.create({ data: { workspaceId: w.space.id, userId: botUser } });
    await flip(w.space.id, true);
    for (const [who, name] of [["partnerIn", inside], ["partnerIn", outside], ["partner", outside]] as const) {
      await expect(rotateBotToken(ctx(w, who), name), `${who} ${name}`).rejects.toThrow(REFUSED);
      await expect(setBotWebhook(ctx(w, who), name, "https://hooks.example.com/x"), `${who} ${name}`).rejects.toThrow(REFUSED);
    }
    await expect(rotateBotToken(ctx(w, "primary"), outside)).resolves.toHaveProperty("token");
    await expect(setBotWebhook(ctx(w, "primary"), inside, "https://hooks.example.com/x")).resolves.toBeDefined();
    await flip(w.space.id, false);
    await expect(rotateBotToken(ctx(w, "partner"), outside)).resolves.toHaveProperty("token");
    await expect(setBotWebhook(ctx(w, "partnerIn"), inside, "https://hooks.example.com/y")).resolves.toBeDefined();
  });
});

describe("a bot's webhook hears a private space only while the bot is in it", () => {
  it("ON: a bot taken out of the space hears nothing; a bot that is in it does; OFF the bot of the space hears as before", async () => {
    const w = await world();
    const username = handle();
    const made = await createBot(ctx(w, "primary"), { name: "بوت", username, workspaceId: w.space.id });
    await setBotWebhook(ctx(w, "primary"), username, "https://hooks.example.com/zaki");
    const botUser = (await db.bot.findUniqueOrThrow({ where: { id: made.bot.id } })).userId;
    const topic = await db.conversation.create({ data: { orgId: w.orgId, kind: "TOPIC", spaceId: w.space.id, title: "موضوع" } });
    const say = async () => {
      sent = [];
      await loginAs(w.people.member.id);
      const res = await call(messagesRoute.POST, { params: { id: topic.id }, body: { body: `@${username} سر` } });
      expect(res.status, res.text).toBeLessThan(300);
      await settleBotWebhooksForTests();
      return sent.length;
    };
    await flip(w.space.id, true);
    expect(await say()).toBe(1);
    await db.workspaceMember.deleteMany({ where: { workspaceId: w.space.id, userId: botUser } });
    expect(await say()).toBe(0);
    await flip(w.space.id, false);
    expect(await say()).toBe(1);
  });
});

describe("a department's edits and its private space", () => {
  async function dept() {
    const w = await world();
    const d = await createDepartment(ctx(w, "primary"), { name: "قسم أول", memberIds: [w.people.member.id] });
    const spaceId = (await db.workspace.findFirstOrThrow({ where: { departmentId: d.id } })).id;
    // somebody the space's own people added: in the space, never in the department
    await db.workspaceMember.create({ data: { workspaceId: spaceId, userId: w.people.lead.id } });
    const spaceName = async () => (await db.workspace.findUniqueOrThrow({ where: { id: spaceId } })).name;
    const lines = (action: string) => db.auditLog.findMany({ where: { orgId: w.orgId, workspaceId: spaceId, action } });
    return { ...w, deptId: d.id, spaceId, spaceName, lines };
  }

  it("ON: somebody else's edit changes the department and leaves the space exactly as it is", async () => {
    const w = await dept();
    await flip(w.spaceId, true);
    for (const who of ["admin", "partner"] as const) {
      await updateDepartment(ctx(w, who), w.deptId, { name: `اسم ${who}`, leadId: w.people.member.id });
      await setMembers(ctx(w, who), w.deptId, { addUserIds: [w.people.admin.id] });
      await setMembers(ctx(w, who), w.deptId, { removeUserIds: [w.people.lead.id, w.people.admin.id] });
    }
    await setMembers(ctx(w, "admin"), w.deptId, { removeUserIds: [w.people.member.id] });
    expect(await w.spaceName()).toBe("قسم أول");
    expect((await rowOf(w.spaceId, w.people.member.id))?.role).toBe("MEMBER");
    expect(await rowOf(w.spaceId, w.people.lead.id)).not.toBeNull();
    expect(await rowOf(w.spaceId, w.people.admin.id)).toBeNull();
    expect(await w.lines("workspace.private_members_changed")).toEqual([]);
  });

  it("ON: the primary owner's edit reaches it, and who did it is logged, the new name included", async () => {
    const w = await dept();
    await flip(w.spaceId, true);
    await updateDepartment(ctx(w, "primary"), w.deptId, { name: "اسم المالك" });
    await setMembers(ctx(w, "primary"), w.deptId, { removeUserIds: [w.people.member.id, w.people.lead.id] });
    expect(await w.spaceName()).toBe("اسم المالك");
    expect(await rowOf(w.spaceId, w.people.member.id)).toBeNull();
    // never in the department: not the department's to take out
    expect(await rowOf(w.spaceId, w.people.lead.id)).not.toBeNull();
    expect((await w.lines("workspace.private_members_changed")).map((l) => [l.actorId, l.meta])).toEqual([[w.people.primary.id, { removed: [w.people.member.id] }]]);
    expect((await w.lines("workspace.private_renamed")).map((l) => [l.actorId, l.meta])).toEqual([[w.people.primary.id, { from: "قسم أول", to: "اسم المالك" }]]);
  });

  it("OFF: an admin's edit moves the space as before, and still takes out nobody who was never in the department", async () => {
    const w = await dept();
    await flip(w.spaceId, true);
    await flip(w.spaceId, false);
    await updateDepartment(ctx(w, "admin"), w.deptId, { name: "اسم المدير" });
    await setMembers(ctx(w, "admin"), w.deptId, { removeUserIds: [w.people.member.id, w.people.lead.id] });
    expect(await w.spaceName()).toBe("اسم المدير");
    expect(await rowOf(w.spaceId, w.people.member.id)).toBeNull();
    expect(await rowOf(w.spaceId, w.people.lead.id)).not.toBeNull();
  });
});

describe("the automatic ticket rules and a private space", () => {
  it("ON: no message of it becomes a ticket by itself; OFF the rule makes it as before", async () => {
    const w = await world();
    const topic = await db.conversation.create({ data: { orgId: w.orgId, kind: "TOPIC", spaceId: w.space.id, title: "مشاكل" } });
    const org = await db.organization.findUniqueOrThrow({ where: { id: w.orgId } });
    await db.organization.update({
      where: { id: w.orgId },
      data: { settings: { ...(org.settings as object), autoTicketRules: [{ id: "r1", type: "topic", spaceId: w.space.id, conversationId: topic.id, kindKey: "other", mode: "auto", assigneeId: w.people.lead.id }] } as Prisma.InputJsonValue },
    });
    const say = async (text: string) => {
      await loginAs(w.people.member.id);
      const res = await call(messagesRoute.POST, { params: { id: topic.id }, body: { body: text } });
      expect(res.status, res.text).toBeLessThan(300);
      return db.ticket.count({ where: { orgId: w.orgId } });
    };
    await flip(w.space.id, true);
    expect(await say("كلام سري جدا")).toBe(0);
    await flip(w.space.id, false);
    expect(await say("كلام عادي")).toBe(1);
  });
});

describe("calls already running when the switch is turned on", () => {
  it("whoever is not of the space is taken out of its live calls at once; turning it off takes out nobody", async () => {
    const w = await world();
    const meeting = await db.call.create({ data: { orgId: w.orgId, spaceId: w.space.id, title: "اجتماع", startedById: w.people.member.id } });
    const ended = await db.call.create({ data: { orgId: w.orgId, spaceId: w.space.id, title: "خلص", startedById: w.people.member.id, endedAt: new Date() } });
    const elsewhere = await db.call.create({ data: { orgId: w.orgId, spaceId: w.open.id, title: "برّا", startedById: w.people.member.id } });
    for (const c of [meeting, ended, elsewhere]) await db.callPerson.create({ data: { callId: c.id, userId: w.people.partner.id, joinedAt: new Date() } });
    rooms.set(roomOf(meeting.id), [w.people.member.id, w.people.primary.id, w.people.partner.id, w.people.admin.id]);
    const out = async (callId: string, userId: string) => (await db.callPerson.findUnique({ where: { callId_userId: { callId, userId } } }))?.removedAt != null;

    await setSpacePrivacy(ctx(w, "primary"), w.space.id, true);
    expect([...removed].sort()).toEqual([w.people.partner.id, w.people.admin.id].sort());
    for (const who of ["partner", "admin"] as const) expect(await out(meeting.id, w.people[who].id), who).toBe(true);
    expect(await out(meeting.id, w.people.member.id)).toBe(false);
    expect(await out(ended.id, w.people.partner.id)).toBe(false);
    expect(await out(elsewhere.id, w.people.partner.id)).toBe(false);

    removed.length = 0;
    await setSpacePrivacy(ctx(w, "primary"), w.space.id, false);
    expect(removed).toEqual([]);
  });
});

describe("a company goal that links into a private space, written to by somebody outside it", () => {
  it("ON: the answer names no project and counts nothing of it; OFF it does as before", async () => {
    const w = await world();
    const goal = await db.goal.create({ data: { orgId: w.orgId, creatorId: w.people.partner.id, title: "هدف الشركة", period: "MONTHLY", periodStart: new Date(), periodEnd: new Date(Date.now() + 86_400_000) } });
    const kr = await db.keyResult.create({ data: { goalId: goal.id, title: "نتيجة", startValue: 0, currentValue: 0, targetValue: 10, linkedProjectId: w.project.id, position: 0 } });
    const edit = () => updateKeyResult(ctx(w, "partner"), kr.id, { title: "نتيجة معدلة" });
    await flip(w.space.id, true);
    const closed = await edit();
    expect(closed.linked).toBeNull();
    expect(JSON.stringify(closed)).not.toContain("مشروع سري");
    await flip(w.space.id, false);
    expect((await edit()).linked).toMatchObject({ kind: "project", projectName: "مشروع سري" });
  });
});

describe("the product sheets of a private space are not carried out of it by an outsider", () => {
  it("ON: somebody who cannot see the sheets' space cannot move them to another; the primary owner can; OFF as before", async () => {
    const w = await world();
    await saveKnowledgeSettings(await actorOf(w, "primary"), { spaceId: w.space.id });
    const sheet = await db.card.create({ data: { orgId: w.orgId, workspaceId: w.space.id, createdById: w.people.primary.id, kind: "PRODUCT", title: "منتج", data: {} } });
    const where = async () => (await db.card.findUniqueOrThrow({ where: { id: sheet.id } })).workspaceId;
    await flip(w.space.id, true);
    for (const spaceId of [w.open.id, null]) await expect(saveKnowledgeSettings(await actorOf(w, "partner"), { spaceId })).rejects.toThrow();
    expect(await where()).toBe(w.space.id);
    // the rest of the card of settings is still theirs to save
    await expect(saveKnowledgeSettings(await actorOf(w, "partner"), { deliveryLine: "توصيل" })).resolves.toBeDefined();
    await saveKnowledgeSettings(await actorOf(w, "primary"), { spaceId: w.open.id });
    expect(await where()).toBe(w.open.id);
    await flip(w.space.id, false);
    await saveKnowledgeSettings(await actorOf(w, "partner"), { spaceId: w.space.id });
    expect(await where()).toBe(w.space.id);
  });
});
