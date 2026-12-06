/**
 * «دمج المحادثات الخاصة المكررة»: two chats of one pair become the oldest one, on a real database. Every rule of `src/server/chat/dm-merge.ts`:
 * nothing deleted, everything time-ordered, each person's own state merged without hiding a message, the way back exact, and a second run finding nothing.
 */
import { describe, expect, it } from "vitest";
import { applyDmMerge, planDmMerges, undoDmMerge } from "@/server/chat/dm-merge";
import { openDm } from "@/server/chat/dm";
import { dmTwinOverview, reportDmTwins } from "@/server/chat/dm-twins";
import { db, makeTeam, makeUser, makeWorkspace, uid } from "./helpers";
import { ctxOf } from "./active-helpers";

const day = (n: number, h = 10) => new Date(Date.UTC(2026, 10, n, h));

async function world(opts: { three?: boolean } = {}) {
  const t = await makeTeam();
  const orgId = t.org.id;
  const a = t.member;
  const b = await makeUser({ orgId, role: "MEMBER", name: "Bee" });
  const sa = await makeWorkspace(orgId, [{ userId: a.id }, { userId: b.id }], "Alpha");
  const sb = await makeWorkspace(orgId, [{ userId: a.id }, { userId: b.id }], "Beta");
  const sc = opts.three ? await makeWorkspace(orgId, [{ userId: a.id }, { userId: b.id }], "Gamma") : null;
  const [x, y] = [a.id, b.id].sort() as [string, string];
  const chat = (spaceId: string, createdAt: Date) =>
    db.conversation.create({ data: { orgId, kind: "DM", spaceId, dmKey: `${x}|${y}@${spaceId}`, createdAt, members: { create: [{ userId: a.id, lastReadAt: createdAt }, { userId: b.id, lastReadAt: createdAt }] } } });
  const keeper = await chat(sa.id, day(1));
  const twin = await chat(sb.id, day(5));
  const third = sc ? await chat(sc.id, day(9)) : null;
  const msg = (conversationId: string, authorId: string, at: Date, body = "m", extra: Record<string, unknown> = {}) =>
    db.chatMessage.create({ data: { orgId, conversationId, authorId, body, createdAt: at, ...extra } });
  return { t, orgId, a, b, sa, sb, keeper, twin, third, msg, x, y };
}

describe("the plan is a dry run", () => {
  it("lists the twin with the counts and writes nothing", async () => {
    const w = await world();
    await w.msg(w.keeper.id, w.a.id, day(2));
    await w.msg(w.twin.id, w.b.id, day(6));
    await w.msg(w.twin.id, w.a.id, day(7));
    const before = await db.chatMessage.count({ where: { orgId: w.orgId } });
    const plans = await planDmMerges({ orgId: w.orgId });
    expect(plans).toHaveLength(1);
    expect(plans[0]!.keeper.id).toBe(w.keeper.id);
    expect(plans[0]!.twin.id).toBe(w.twin.id);
    expect(plans[0]!.keeper.messages).toBe(1);
    expect(plans[0]!.twin.messages).toBe(2);
    expect(plans[0]!.blockers).toEqual([]);
    expect(await db.chatMessage.count({ where: { orgId: w.orgId } })).toBe(before);
    expect((await db.conversation.findUniqueOrThrow({ where: { id: w.twin.id } })).archivedAt).toBeNull();
  });
});

describe("the merge", () => {
  it("one chat with every message in time order; nothing deleted; the twin stays out of every list", async () => {
    const w = await world();
    const k1 = await w.msg(w.keeper.id, w.a.id, day(2), "k1");
    const t1 = await w.msg(w.twin.id, w.b.id, day(3), "t1");
    const k2 = await w.msg(w.keeper.id, w.b.id, day(4), "k2");
    const t2 = await w.msg(w.twin.id, w.a.id, day(6), "t2");
    const file = await db.storedFile.create({ data: { orgId: w.orgId, uploaderId: w.a.id, familyId: `f_${uid()}`, name: "p.png", mimeType: "image/png", size: 10, path: `p_${uid()}`, purpose: "CHAT" } });
    const att = await db.messageAttachment.create({ data: { messageId: t1.id, fileId: file.id, kind: "IMAGE", name: "p.png" } });
    const react = await db.chatReaction.create({ data: { messageId: t2.id, userId: w.b.id, emoji: "👍" } });
    const call = await db.call.create({ data: { orgId: w.orgId, spaceId: w.sb.id, conversationId: w.twin.id, startedById: w.a.id, startedAt: day(5), endedAt: day(5, 11) } });
    const [plan] = await planDmMerges({ orgId: w.orgId });
    const done = await applyDmMerge(plan!);
    expect(done.moved).toBe(2);

    const merged = await db.chatMessage.findMany({ where: { conversationId: w.keeper.id }, orderBy: [{ createdAt: "asc" }, { id: "asc" }], select: { id: true, body: true } });
    expect(merged.map((m) => m.body)).toEqual(["k1", "t1", "k2", "t2"]);
    expect(merged.map((m) => m.id).sort()).toEqual([k1.id, t1.id, k2.id, t2.id].sort());
    expect(await db.chatMessage.count({ where: { conversationId: w.twin.id } })).toBe(0);
    // what hangs on a message came with it; the call is the keeper's now
    expect((await db.messageAttachment.findUniqueOrThrow({ where: { id: att.id } })).messageId).toBe(t1.id);
    expect((await db.chatReaction.findUniqueOrThrow({ where: { id: react.id } })).messageId).toBe(t2.id);
    expect((await db.call.findUniqueOrThrow({ where: { id: call.id } })).conversationId).toBe(w.keeper.id);
    expect((await db.conversation.findUniqueOrThrow({ where: { id: w.keeper.id } })).lastMessageAt?.toISOString()).toBe(day(6).toISOString());

    // the twin is kept, archived, with no key and no people: nothing lists it, nothing opens it
    const twin = await db.conversation.findUniqueOrThrow({ where: { id: w.twin.id } });
    expect(twin.dmKey).toBeNull();
    expect(twin.archivedAt).not.toBeNull();
    expect(await db.conversationMember.count({ where: { conversationId: w.twin.id } })).toBe(0);
    expect(await db.conversationMember.count({ where: { conversationId: w.keeper.id } })).toBe(2);

    // the report finds nothing, and opening the chat from either space gives the keeper
    expect((await reportDmTwins(w.orgId)).pairs).toEqual([]);
    expect((await dmTwinOverview({ orgId: w.orgId, orgRole: "OWNER", userId: w.t.owner.id })).pairs).toEqual([]);
    expect((await openDm(ctxOf(w.orgId, w.a.id), w.b.id, w.sb.id)).id).toBe(w.keeper.id);
    expect((await openDm(ctxOf(w.orgId, w.b.id), w.a.id, w.sa.id)).id).toBe(w.keeper.id);
    // a second run finds nothing to do
    expect(await planDmMerges({ orgId: w.orgId })).toEqual([]);
  });

  it("each person's own state: no unread message is hidden; a pin or a mute of either holds; an archive holds only when both had it", async () => {
    const w = await world();
    // Bee wrote in both; the person (a) read the keeper to day 4 (read all), but has day-7 unread in the twin
    await w.msg(w.keeper.id, w.b.id, day(2));
    await w.msg(w.keeper.id, w.b.id, day(3));
    await w.msg(w.twin.id, w.b.id, day(6));
    await w.msg(w.twin.id, w.b.id, day(7));
    await db.conversationMember.update({ where: { conversationId_userId: { conversationId: w.keeper.id, userId: w.a.id } }, data: { lastReadAt: day(4), pinnedAt: day(8), archivedAt: day(8) } });
    await db.conversationMember.update({ where: { conversationId_userId: { conversationId: w.twin.id, userId: w.a.id } }, data: { lastReadAt: day(6, 12), mutedUntil: new Date(Date.now() + 86400000), markedUnread: true } });
    // Bee read everything of both
    await db.conversationMember.updateMany({ where: { userId: w.b.id, conversationId: { in: [w.keeper.id, w.twin.id] } }, data: { lastReadAt: day(9) } });
    const [plan] = await planDmMerges({ orgId: w.orgId });
    const forA = plan!.people.find((p) => p.userId === w.a.id)!;
    expect(forA.unreadKeeper).toBe(0);
    expect(forA.unreadTwin).toBe(1);
    expect(forA.unreadAfter).toBe(1);
    await applyDmMerge(plan!);

    const unreadOf = (userId: string, mark: Date) => db.chatMessage.count({ where: { conversationId: w.keeper.id, authorId: { not: userId }, deletedAt: null, kind: { not: "SYSTEM" }, createdAt: { gt: mark } } });
    const rowA = await db.conversationMember.findUniqueOrThrow({ where: { conversationId_userId: { conversationId: w.keeper.id, userId: w.a.id } } });
    expect(await unreadOf(w.a.id, rowA.lastReadAt)).toBe(1); // the day-7 message is still unread
    expect(rowA.pinnedAt?.toISOString()).toBe(day(8).toISOString());
    expect(rowA.mutedUntil).not.toBeNull();
    expect(rowA.markedUnread).toBe(true);
    expect(rowA.archivedAt).toBeNull(); // archived in one chat only: it stays visible
    // Bee had read everything in both: nothing unread after the merge
    const rowB = await db.conversationMember.findUniqueOrThrow({ where: { conversationId_userId: { conversationId: w.keeper.id, userId: w.b.id } } });
    expect(await unreadOf(w.b.id, rowB.lastReadAt)).toBe(0);
    expect(rowB.lastReadAt.toISOString()).toBe(day(9).toISOString());
  });

  it("what names the twin by its id is pointed at the keeper: list order, folders, notification links", async () => {
    const w = await world();
    await w.msg(w.twin.id, w.b.id, day(6));
    await db.userChatOrder.create({ data: { userId: w.a.id, orgId: w.orgId, scope: "pins", order: ["x1", w.twin.id, "x2", w.keeper.id] } });
    await db.user.update({ where: { id: w.a.id }, data: { chatPrefs: { folders: { [w.orgId]: [{ id: "f1", name: "F", include: { conversationIds: [w.twin.id, "x9"] } }] } } } });
    const n = await db.notification.create({ data: { userId: w.a.id, type: "mentioned", title: "t", linkUrl: `/chat/${w.twin.id}?m=abc` } });
    const other = await db.notification.create({ data: { userId: w.a.id, type: "mentioned", title: "t", linkUrl: `/chat/${w.twin.id}zzz` } });
    const [plan] = await planDmMerges({ orgId: w.orgId });
    expect(plan!.rewrites).toEqual({ orders: 1, prefs: 1, notifications: 1 });
    await applyDmMerge(plan!);
    expect((await db.userChatOrder.findFirstOrThrow({ where: { userId: w.a.id } })).order).toEqual(["x1", w.keeper.id, "x2"]);
    const prefs = (await db.user.findUniqueOrThrow({ where: { id: w.a.id } })).chatPrefs as { folders: Record<string, Array<{ include: { conversationIds: string[] } }>> };
    expect(prefs.folders[w.orgId]![0]!.include.conversationIds).toEqual([w.keeper.id, "x9"]);
    expect((await db.notification.findUniqueOrThrow({ where: { id: n.id } })).linkUrl).toBe(`/chat/${w.keeper.id}?m=abc`);
    expect((await db.notification.findUniqueOrThrow({ where: { id: other.id } })).linkUrl).toBe(`/chat/${w.twin.id}zzz`);
  });

  it("three chats of a pair all go into the oldest", async () => {
    const w = await world({ three: true });
    await w.msg(w.keeper.id, w.a.id, day(2));
    await w.msg(w.twin.id, w.a.id, day(6));
    await w.msg(w.third!.id, w.b.id, day(10));
    const plans = await planDmMerges({ orgId: w.orgId });
    expect(plans.map((p) => p.keeper.id)).toEqual([w.keeper.id, w.keeper.id]);
    for (const p of plans) await applyDmMerge(p);
    expect(await db.chatMessage.count({ where: { conversationId: w.keeper.id } })).toBe(3);
    expect(await planDmMerges({ orgId: w.orgId })).toEqual([]);
  });
});

describe("what stops a merge", () => {
  it("a call going on: refused, nothing changes", async () => {
    const w = await world();
    await w.msg(w.twin.id, w.a.id, day(6));
    await db.call.create({ data: { orgId: w.orgId, spaceId: w.sb.id, conversationId: w.twin.id, startedById: w.a.id } });
    const [plan] = await planDmMerges({ orgId: w.orgId });
    expect(plan!.blockers).toContain("dm_merge.b.live_call");
    await expect(applyDmMerge(plan!)).rejects.toMatchObject({ issues: [{ message: "dm_merge.b.live_call" }] });
    expect(await db.chatMessage.count({ where: { conversationId: w.twin.id } })).toBe(1);
    expect((await db.conversation.findUniqueOrThrow({ where: { id: w.twin.id } })).archivedAt).toBeNull();
  });

  it("a chat that does not hold exactly the two people: refused", async () => {
    const w = await world();
    const third = await makeUser({ orgId: w.orgId, role: "MEMBER", name: "Third" });
    await db.conversationMember.create({ data: { conversationId: w.twin.id, userId: third.id } });
    const plans = await planDmMerges({ orgId: w.orgId });
    // three people in a "DM" is not a pair: the report does not even list it
    expect(plans).toEqual([]);
  });

  it("another company is never touched", async () => {
    const w = await world();
    const other = await world();
    await w.msg(w.twin.id, w.a.id, day(6));
    await other.msg(other.twin.id, other.a.id, day(6));
    for (const p of await planDmMerges({ orgId: w.orgId })) await applyDmMerge(p);
    expect(await db.chatMessage.count({ where: { conversationId: other.twin.id } })).toBe(1);
    expect((await db.conversation.findUniqueOrThrow({ where: { id: other.twin.id } })).archivedAt).toBeNull();
  });
});

describe("the way back", () => {
  it("puts everything back as it was; a message sent after the merge stays in the keeper", async () => {
    const w = await world();
    const k1 = await w.msg(w.keeper.id, w.a.id, day(2));
    const t1 = await w.msg(w.twin.id, w.b.id, day(6));
    const call = await db.call.create({ data: { orgId: w.orgId, spaceId: w.sb.id, conversationId: w.twin.id, startedById: w.a.id, startedAt: day(5), endedAt: day(5, 11) } });
    await db.conversationMember.update({ where: { conversationId_userId: { conversationId: w.twin.id, userId: w.a.id } }, data: { pinnedAt: day(8), mutedUntil: day(20) } });
    await db.userChatOrder.create({ data: { userId: w.a.id, orgId: w.orgId, scope: "pins", order: [w.twin.id, "x"] } });
    const [plan] = await planDmMerges({ orgId: w.orgId });
    const before = { keeper: await db.conversation.findUniqueOrThrow({ where: { id: w.keeper.id } }), twin: await db.conversation.findUniqueOrThrow({ where: { id: w.twin.id } }) };
    const { auditId } = await applyDmMerge(plan!);
    const later = await w.msg(w.keeper.id, w.b.id, day(12), "after");

    await undoDmMerge(auditId);
    expect((await db.chatMessage.findUniqueOrThrow({ where: { id: t1.id } })).conversationId).toBe(w.twin.id);
    expect((await db.chatMessage.findUniqueOrThrow({ where: { id: k1.id } })).conversationId).toBe(w.keeper.id);
    expect((await db.chatMessage.findUniqueOrThrow({ where: { id: later.id } })).conversationId).toBe(w.keeper.id);
    expect((await db.call.findUniqueOrThrow({ where: { id: call.id } })).conversationId).toBe(w.twin.id);
    const twin = await db.conversation.findUniqueOrThrow({ where: { id: w.twin.id } });
    expect(twin.dmKey).toBe(before.twin.dmKey);
    expect(twin.archivedAt).toBeNull();
    const rowA = await db.conversationMember.findUniqueOrThrow({ where: { conversationId_userId: { conversationId: w.twin.id, userId: w.a.id } } });
    expect(rowA.pinnedAt?.toISOString()).toBe(day(8).toISOString());
    expect(rowA.mutedUntil?.toISOString()).toBe(day(20).toISOString());
    expect((await db.userChatOrder.findFirstOrThrow({ where: { userId: w.a.id } })).order).toEqual([w.twin.id, "x"]);
    expect(await db.conversationMember.count({ where: { conversationId: w.keeper.id } })).toBe(2);
    expect((await reportDmTwins(w.orgId)).pairs).toHaveLength(1);
    // it can be undone once only
    await expect(undoDmMerge(auditId)).rejects.toMatchObject({ issues: [{ message: "dm_merge.already_undone" }] });
  });
});
