import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { dmTwinReport, type DmRow } from "@/server/chat/dm-twins";

const at = (day: number) => new Date(Date.UTC(2026, 10, day));
const row = (id: string, o: Partial<DmRow> = {}): DmRow => ({ id, orgId: "o1", dmKey: null, spaceId: null, hq: false, createdAt: at(1), messages: 1, lastMessageAt: null, memberIds: ["a", "b"], ...o });

describe("the report of private-chat twins", () => {
  it("two chats of one pair with no space are a twin, the oldest first", () => {
    const { twins, byDesign } = dmTwinReport([row("late", { createdAt: at(9) }), row("old", { createdAt: at(2), dmKey: "a|b" })]);
    expect(byDesign).toEqual([]);
    expect(twins).toHaveLength(1);
    expect(twins[0]!.pair).toEqual(["a", "b"]);
    expect(twins[0]!.rows.map((r) => r.id)).toEqual(["old", "late"]);
  });

  it("«الشركة» and no space are one place; the pair's order does not matter", () => {
    const { twins } = dmTwinReport([row("x", { spaceId: "hq1", hq: true }), row("y", { memberIds: ["b", "a"] })]);
    expect(twins).toHaveLength(1);
    expect(twins[0]!.place).toBe("hq");
  });

  it("the same pair in two spaces is on purpose: no twin, listed apart", () => {
    const { twins, byDesign } = dmTwinReport([row("x", { spaceId: "s1" }), row("y", { spaceId: "s2" })]);
    expect(twins).toEqual([]);
    expect(byDesign).toEqual([{ orgId: "o1", pair: ["a", "b"], places: ["s1", "s2"] }]);
  });

  it("lists EVERY pair with more than one chat, the oldest first, and says whether two are in one place", () => {
    const { pairs } = dmTwinReport([row("x", { spaceId: "s1", createdAt: at(5) }), row("y", { spaceId: "s2", createdAt: at(3) }), row("z", { memberIds: ["a", "c"] })]);
    expect(pairs).toHaveLength(1);
    expect(pairs[0]!.rows.map((r) => r.id)).toEqual(["y", "x"]);
    expect(pairs[0]!.samePlace).toBe(false);
    expect(dmTwinReport([row("1"), row("2")]).pairs[0]!.samePlace).toBe(true);
  });

  it("another company, another pair, the saved chat and a one-person row are never twins", () => {
    const { twins } = dmTwinReport([row("1"), row("2", { orgId: "o2" }), row("3", { memberIds: ["a", "c"] }), row("4", { memberIds: ["a"] }), row("5", { memberIds: ["a"] })]);
    expect(twins).toEqual([]);
  });
});

describe("the door and the script", () => {
  it("openDm looks by the pair before it writes, and a lost race reads the winner", () => {
    const src = readFileSync("src/server/chat/dm.ts", "utf8");
    expect(src).toContain("adoptKey(");
    expect(src).toContain("findDmOfPair(");
    expect(src.indexOf("adoptKey(ctx.orgId")).toBeLessThan(src.indexOf("tx.conversation.create"));
    expect(src).toMatch(/err\.code === "P2002"[\s\S]{0,200}dmKey/);
  });
  it("the owner's report door is the owner's alone and reads only", () => {
    const route = readFileSync("src/app/api/chat/dm-twins/route.ts", "utf8");
    expect(route).not.toMatch(/export async function (POST|PUT|PATCH|DELETE)/);
    const service = readFileSync("src/server/chat/dm-twins.ts", "utf8");
    expect(service).toMatch(/orgRole !== "OWNER"\) throw new NotFoundError/);
    expect(service).not.toMatch(/\.(create|update|updateMany|delete|deleteMany|upsert)\(/);
  });
  it("the report script writes nothing", () => {
    const script = readFileSync("scripts/report-dm-twins.ts", "utf8");
    expect(script).not.toMatch(/\.(create|update|updateMany|delete|deleteMany|upsert|\$executeRaw)\b/);
    expect(script).toContain("nothing was changed");
  });
});
