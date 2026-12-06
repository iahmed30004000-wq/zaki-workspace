/**
 * «دمج المحادثات المكررة» — the OWNER's screen, through the real routes and a real database: the owner merges a pair from the screen's calls (one chat, every
 * message in time order), «رجّع» puts it back exactly, and a person who is not the OWNER rank gets 403 on every one of them and changes nothing.
 */
import { describe, expect, it } from "vitest";
import { db, loginAs, makeTeam, makeUser, makeWorkspace, call } from "./helpers";
import { reportDmTwins } from "@/server/chat/dm-twins";
import * as overviewRoute from "@/app/api/chat/dm-merge/route";
import * as tryRoute from "@/app/api/chat/dm-merge/try/route";
import * as applyRoute from "@/app/api/chat/dm-merge/apply/route";
import * as undoRoute from "@/app/api/chat/dm-merge/undo/route";

const day = (n: number, h = 10) => new Date(Date.UTC(2026, 10, n, h));
const SECRET = "نص-سرّي-لا-يطلع-بأي-تقرير";

async function world() {
  const t = await makeTeam();
  const orgId = t.org.id;
  const a = t.member;
  const b = t.admin;
  const sa = await makeWorkspace(orgId, [{ userId: a.id }, { userId: b.id }], "Alpha");
  const sb = await makeWorkspace(orgId, [{ userId: a.id }, { userId: b.id }], "Beta");
  const [x, y] = [a.id, b.id].sort() as [string, string];
  const chat = (spaceId: string, createdAt: Date, key: string | null) =>
    db.conversation.create({ data: { orgId, kind: "DM", spaceId, dmKey: key, createdAt, members: { create: [{ userId: a.id, lastReadAt: createdAt }, { userId: b.id, lastReadAt: createdAt }] } } });
  const keeper = await chat(sa.id, day(1), `${x}|${y}@${sa.id}`);
  const twin = await chat(sb.id, day(5), null);
  const msg = (conversationId: string, authorId: string, at: Date, body: string) => db.chatMessage.create({ data: { orgId, conversationId, authorId, body, createdAt: at } });
  const k1 = await msg(keeper.id, a.id, day(2), SECRET);
  const t1 = await msg(twin.id, b.id, day(3), SECRET);
  const k2 = await msg(keeper.id, b.id, day(4), SECRET);
  const t2 = await msg(twin.id, a.id, day(6), SECRET);
  return { t, orgId, a, b, keeper, twin, ids: { k1: k1.id, t1: t1.id, k2: k2.id, t2: t2.id }, pair: { keeperId: keeper.id, twinId: twin.id } };
}

const inOrder = async (conversationId: string) => (await db.chatMessage.findMany({ where: { conversationId }, orderBy: { createdAt: "asc" }, select: { id: true } })).map((m) => m.id);

describe("the owner merges a pair from the screen, then puts it back", () => {
  it("overview → try (writes nothing) → apply (one chat, time order) → undo (exactly as it was)", async () => {
    const w = await world();
    await loginAs(w.t.owner.id);

    const seen = await call(overviewRoute.GET);
    expect(seen.status).toBe(200);
    const overview = seen.json as { items: Array<{ keeper: { id: string; liveMessages: number }; twin: { id: string; liveMessages: number } }>; done: unknown[] };
    expect(overview.items).toHaveLength(1);
    expect(overview.items[0]!.keeper).toMatchObject({ id: w.keeper.id, liveMessages: 2 });
    expect(overview.items[0]!.twin).toMatchObject({ id: w.twin.id, liveMessages: 2 });
    // numbers only: no message text reaches the screen
    expect(seen.text).not.toContain(SECRET);

    const tried = await call(tryRoute.POST, { body: w.pair });
    expect(tried.status).toBe(200);
    expect(tried.text).not.toContain(SECRET);
    expect(await db.chatMessage.count({ where: { conversationId: w.twin.id } })).toBe(2);
    expect((await db.conversation.findUniqueOrThrow({ where: { id: w.twin.id } })).archivedAt).toBeNull();
    expect(await db.auditLog.count({ where: { orgId: w.orgId, action: "chat.dm_merged" } })).toBe(0);

    const merged = await call(applyRoute.POST, { body: w.pair });
    expect(merged.status).toBe(200);
    expect((merged.json as { moved: number }).moved).toBe(2);
    // one chat with every message, oldest first
    expect(await inOrder(w.keeper.id)).toEqual([w.ids.k1, w.ids.t1, w.ids.k2, w.ids.t2]);
    expect(await db.chatMessage.count({ where: { conversationId: w.twin.id } })).toBe(0);
    expect((await db.conversation.findUniqueOrThrow({ where: { id: w.twin.id } })).archivedAt).not.toBeNull();
    expect((await reportDmTwins(w.orgId)).pairs).toEqual([]);

    const after = (await call(overviewRoute.GET)).json as { items: unknown[]; done: Array<{ auditId: string; undone: boolean; by: string | null; moved: { messages: number } }> };
    expect(after.items).toHaveLength(0);
    expect(after.done).toHaveLength(1);
    expect(after.done[0]).toMatchObject({ undone: false, by: "Owner", moved: { messages: 2 } });
    const row = await db.auditLog.findUniqueOrThrow({ where: { id: after.done[0]!.auditId } });
    expect(row.actorId).toBe(w.t.owner.id);
    expect(JSON.stringify(row.meta)).not.toContain(SECRET);

    const back = await call(undoRoute.POST, { body: { auditId: after.done[0]!.auditId } });
    expect(back.status).toBe(200);
    expect(await inOrder(w.keeper.id)).toEqual([w.ids.k1, w.ids.k2]);
    expect(await inOrder(w.twin.id)).toEqual([w.ids.t1, w.ids.t2]);
    const twinAfter = await db.conversation.findUniqueOrThrow({ where: { id: w.twin.id }, include: { members: true } });
    expect(twinAfter.archivedAt).toBeNull();
    expect(twinAfter.members).toHaveLength(2);
    expect((await call(overviewRoute.GET)).json).toMatchObject({ items: [{ twin: { id: w.twin.id } }], done: [{ undone: true }] });

    // once only
    const again = await call(undoRoute.POST, { body: { auditId: after.done[0]!.auditId } });
    expect(again.status).toBe(422);
    expect(JSON.stringify(again.json)).toContain("dm_merge.already_undone");
  });

  it("a pair with a live call is refused with the reason, and nothing changes", async () => {
    const w = await world();
    await db.call.create({ data: { orgId: w.orgId, spaceId: (await db.workspace.findFirstOrThrow({ where: { organizationId: w.orgId } })).id, conversationId: w.twin.id, startedById: w.a.id } });
    await loginAs(w.t.owner.id);
    const shown = (await call(overviewRoute.GET)).json as { items: Array<{ blockers: string[] }> };
    expect(shown.items[0]!.blockers).toEqual(["dm_merge.b.live_call"]);
    const refused = await call(applyRoute.POST, { body: w.pair });
    expect(refused.status).toBe(422);
    expect(JSON.stringify(refused.json)).toContain("dm_merge.b.live_call");
    expect(await db.chatMessage.count({ where: { conversationId: w.twin.id } })).toBe(2);
  });

  it("a pair that is not a twin of this company reads as not found; a chat of three people is refused", async () => {
    const w = await world();
    const other = await world();
    await loginAs(w.t.owner.id);
    expect((await call(applyRoute.POST, { body: other.pair })).status).toBe(404);
    expect((await call(tryRoute.POST, { body: { keeperId: w.keeper.id, twinId: w.keeper.id } })).status).toBe(404);
    // a third person in the twin: no longer a pair of two
    const c = await makeUser({ orgId: w.orgId, role: "MEMBER" });
    await db.conversationMember.create({ data: { conversationId: w.twin.id, userId: c.id } });
    const shown = (await call(overviewRoute.GET)).json as { items: unknown[] };
    expect(shown.items).toHaveLength(0);
    expect(await db.chatMessage.count({ where: { conversationId: w.twin.id } })).toBe(2);
  });

  it("an undo record of another company is «no such merge»", async () => {
    const w = await world();
    const other = await world();
    await loginAs(other.t.owner.id);
    const done = await call(applyRoute.POST, { body: other.pair });
    expect(done.status).toBe(200);
    const log = await db.auditLog.findFirstOrThrow({ where: { orgId: other.orgId, action: "chat.dm_merged" } });
    await loginAs(w.t.owner.id);
    const refused = await call(undoRoute.POST, { body: { auditId: log.id } });
    expect(refused.status).toBe(422);
    expect(JSON.stringify(refused.json)).toContain("dm_merge.no_such_merge");
    expect(await db.chatMessage.count({ where: { conversationId: other.twin.id } })).toBe(0);
  });
});

describe("who is not the OWNER rank gets 403 on every button", () => {
  it("an admin, a member and a guest are refused by all four calls and nothing is written", async () => {
    const w = await world();
    for (const who of [w.t.admin, w.t.member, w.t.guest]) {
      await loginAs(who.id);
      for (const res of [await call(overviewRoute.GET), await call(tryRoute.POST, { body: w.pair }), await call(applyRoute.POST, { body: w.pair }), await call(undoRoute.POST, { body: { auditId: "x" } })]) {
        expect(res.status).toBe(403);
        expect(res.text).not.toContain(SECRET);
      }
    }
    expect(await db.chatMessage.count({ where: { conversationId: w.twin.id } })).toBe(2);
    expect(await db.auditLog.count({ where: { orgId: w.orgId, action: "chat.dm_merged" } })).toBe(0);
  });
});
