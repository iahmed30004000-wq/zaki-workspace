/**
 * A private chat that never got its key (an old row) is THE chat of the pair: opening it again finds it, gives it the key, and writes no twin beside it.
 * The report lists the twins that already exist and writes nothing.
 */
import { describe, expect, it } from "vitest";
import { openDm } from "@/server/chat/dm";
import { reportDmTwins } from "@/server/chat/dm-twins";
import { db, makeTeam, makeUser } from "./helpers";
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
