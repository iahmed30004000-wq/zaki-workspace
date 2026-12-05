/**
 * A private chat that never got its key (an old row) is THE chat of the pair: opening it again finds it, gives it the key, and writes no twin beside it.
 * The report lists the twins that already exist and writes nothing.
 */
import { describe, expect, it } from "vitest";
import { openDm } from "@/server/chat/dm";
import { dmTwinOverview, reportDmTwins } from "@/server/chat/dm-twins";
import { db, makeTeam, makeUser, makeWorkspace } from "./helpers";
import { ctxOf } from "./active-helpers";

describe("openDm finds an old chat of the pair", () => {
  it("reuses a chat with no key, gives it the key, and writes no second chat", async () => {
    const t = await makeTeam();
    const other = await makeUser({ orgId: t.org.id, role: "MEMBER", name: "Other" });
    const old = await db.conversation.create({ data: { orgId: t.org.id, kind: "DM", dmKey: null, members: { create: [{ userId: t.member.id }, { userId: other.id }] } } });
    const opened = await openDm(ctxOf(t.org.id, t.member.id), other.id);
    expect(opened).toEqual({ id: old.id, created: false });
    expect(await db.conversation.count({ where: { orgId: t.org.id, kind: "DM" } })).toBe(1);
    const [a, b] = [t.member.id, other.id].sort();
    expect((await db.conversation.findUniqueOrThrow({ where: { id: old.id } })).dmKey).toBe(`${a}|${b}`);
    // the second person, later, lands on the same one
    expect((await openDm(ctxOf(t.org.id, other.id), t.member.id)).id).toBe(old.id);
  });

  it("two opens at once end at one chat", async () => {
    const t = await makeTeam();
    const other = await makeUser({ orgId: t.org.id, role: "MEMBER", name: "Other" });
    const both = await Promise.all([openDm(ctxOf(t.org.id, t.member.id), other.id), openDm(ctxOf(t.org.id, other.id), t.member.id)]);
    expect(both[0].id).toBe(both[1].id);
    expect(await db.conversation.count({ where: { orgId: t.org.id, kind: "DM" } })).toBe(1);
  });
});

describe("two people, one chat — across spaces", () => {
  it("opening from another space gives the chat the pair already has, and writes no second one", async () => {
    const t = await makeTeam();
    const other = await makeUser({ orgId: t.org.id, role: "MEMBER", name: "Other" });
    const a = await makeWorkspace(t.org.id, [{ userId: t.member.id }, { userId: other.id }], "A");
    const b = await makeWorkspace(t.org.id, [{ userId: t.member.id }, { userId: other.id }], "B");
    const first = await openDm(ctxOf(t.org.id, t.member.id), other.id, a.id);
    expect(first.created).toBe(true);
    const again = await openDm(ctxOf(t.org.id, t.member.id), other.id, b.id);
    expect(again).toEqual({ id: first.id, created: false });
    const fromHim = await openDm(ctxOf(t.org.id, other.id), t.member.id, null);
    expect(fromHim.id).toBe(first.id);
    expect(await db.conversation.count({ where: { orgId: t.org.id, kind: "DM" } })).toBe(1);
  });

  it("a different pair still gets its own chat", async () => {
    const t = await makeTeam();
    const one = await makeUser({ orgId: t.org.id, role: "MEMBER" });
    const two = await makeUser({ orgId: t.org.id, role: "MEMBER" });
    const x = await openDm(ctxOf(t.org.id, t.member.id), one.id);
    const y = await openDm(ctxOf(t.org.id, t.member.id), two.id);
    expect(x.id).not.toBe(y.id);
  });
});

describe("the owner's report door", () => {
  it("lists the doubles by name and space for the owner, 404 for everybody else, and writes nothing", async () => {
    const t = await makeTeam();
    const other = await makeUser({ orgId: t.org.id, role: "MEMBER", name: "Other" });
    const a = await makeWorkspace(t.org.id, [{ userId: t.member.id }, { userId: other.id }], "Alpha");
    const b = await makeWorkspace(t.org.id, [{ userId: t.member.id }, { userId: other.id }], "Beta");
    const make = (spaceId: string, day: string) => db.conversation.create({ data: { orgId: t.org.id, kind: "DM", spaceId, dmKey: `${[t.member.id, other.id].sort().join("|")}@${spaceId}`, createdAt: new Date(day), members: { create: [{ userId: t.member.id }, { userId: other.id }] } } });
    const first = await make(a.id, "2026-11-20");
    await make(b.id, "2026-11-25");
    const before = await db.conversation.count();
    const owner = await dmTwinOverview({ orgId: t.org.id, orgRole: "OWNER", userId: t.owner.id });
    expect(owner.pairs).toHaveLength(1);
    expect(owner.pairs[0]!.chats.map((c) => c.space)).toEqual(["Alpha", "Beta"]);
    expect(owner.pairs[0]!.chats[0]!.id).toBe(first.id);
    expect(owner.pairs[0]!.samePlace).toBe(false);
    await expect(dmTwinOverview({ orgId: t.org.id, orgRole: "ADMIN", userId: t.admin.id })).rejects.toMatchObject({ name: "NotFoundError" });
    await expect(dmTwinOverview({ orgId: t.org.id, orgRole: "MEMBER", userId: t.member.id })).rejects.toMatchObject({ name: "NotFoundError" });
    expect(await db.conversation.count()).toBe(before);
  });
});

describe("the report", () => {
  it("lists an existing twin and changes nothing", async () => {
    const t = await makeTeam();
    const other = await makeUser({ orgId: t.org.id, role: "MEMBER", name: "Other" });
    const members = { create: [{ userId: t.member.id }, { userId: other.id }] };
    const [a, b] = [t.member.id, other.id].sort();
    const old = await db.conversation.create({ data: { orgId: t.org.id, kind: "DM", dmKey: `${a}|${b}`, createdAt: new Date("2026-11-20"), members } });
    const twin = await db.conversation.create({ data: { orgId: t.org.id, kind: "DM", dmKey: null, createdAt: new Date("2026-11-25"), members: { create: [{ userId: t.member.id }, { userId: other.id }] } } });
    const before = await db.conversation.count();
    const report = await reportDmTwins(t.org.id);
    expect(report.twins).toHaveLength(1);
    expect(report.twins[0]!.rows.map((r) => r.id)).toEqual([old.id, twin.id]);
    expect(await db.conversation.count()).toBe(before);
  });
});
