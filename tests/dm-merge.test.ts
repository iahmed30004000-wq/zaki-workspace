import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { mergeMemberState, pickReadMark, swapId, swapLink } from "@/server/chat/dm-merge";

const d = (n: number) => new Date(Date.UTC(2026, 10, n));
const empty = { lastReadAt: d(1), lastDeliveredAt: null, mutedUntil: null, pinnedAt: null, archivedAt: null, markedUnread: false };

describe("the read mark of a merged chat never hides an unread message", () => {
  it("takes the later mark when it loses nothing, the earlier one when it would", () => {
    // 0 unread in both: the later mark hides nothing
    expect(pickReadMark(d(4), d(6), 0, () => 0)).toEqual(d(6));
    // one unread in the chat with the earlier mark: the later mark would count fewer
    expect(pickReadMark(d(4), d(6), 1, (mark) => (mark.getTime() === d(6).getTime() ? 0 : 1))).toEqual(d(4));
  });
});

describe("a person's two rows as one", () => {
  it("a pin or a mute of either holds, an archive only when both had it, delivery is the newest", () => {
    const a = { ...empty, pinnedAt: d(8), archivedAt: d(8), lastDeliveredAt: d(3) };
    const b = { ...empty, mutedUntil: d(20), markedUnread: true, lastDeliveredAt: d(5) };
    const m = mergeMemberState(a, b, d(2));
    expect(m).toEqual({ lastReadAt: d(2), lastDeliveredAt: d(5), mutedUntil: d(20), pinnedAt: d(8), archivedAt: null, markedUnread: true });
    expect(mergeMemberState({ ...empty, archivedAt: d(9) }, { ...empty, archivedAt: d(7) }, d(1)).archivedAt).toEqual(d(7));
  });
});

describe("the twin's id becomes the keeper's wherever a list names it", () => {
  it("in an array of ids: the first place kept, no duplicate; nested in folders; everything else as it was", () => {
    expect(swapId(["a", "T", "b", "K"], "T", "K")).toEqual(["a", "K", "b"]);
    expect(swapId({ folders: { org: [{ include: { conversationIds: ["T", "x"] } }] }, name: "T" }, "T", "K")).toEqual({ folders: { org: [{ include: { conversationIds: ["K", "x"] } }] }, name: "T" });
    expect(swapId(["a", "b"], "T", "K")).toEqual(["a", "b"]);
    expect(swapId(null, "T", "K")).toBeNull();
  });
  it("a notification link: the chat's own address, with its anchor; never a longer id that only starts the same", () => {
    expect(swapLink("/chat/T", "T", "K")).toBe("/chat/K");
    expect(swapLink("/chat/T?m=1", "T", "K")).toBe("/chat/K?m=1");
    expect(swapLink("/chat/T#x", "T", "K")).toBe("/chat/K#x");
    expect(swapLink("/chat/Tzzz", "T", "K")).toBe("/chat/Tzzz");
    expect(swapLink("/tasks/T", "T", "K")).toBe("/tasks/T");
  });
});

describe("the script", () => {
  const script = readFileSync("scripts/merge-dm-twins.ts", "utf8");
  it("is a dry run unless told with --apply, and --apply must name the pairs (or --all)", () => {
    expect(script).toContain('const apply = flag("apply")');
    expect(script).toContain("refused: --apply needs --pair=");
    expect(script.indexOf("if (!apply)")).toBeLessThan(script.indexOf("applyDmMerge(p)"));
  });
  it("never prints a message text", () => {
    expect(script).not.toMatch(/\.body\b/);
    const service = readFileSync("src/server/chat/dm-merge.ts", "utf8");
    expect(service).not.toMatch(/body: true|\bbody\b.*select/);
  });
  it("the merge writes its own way back in the same transaction, and deletes no row of a chat", () => {
    const service = readFileSync("src/server/chat/dm-merge.ts", "utf8");
    expect(service).toContain('action: "chat.dm_merged"');
    expect(service).not.toMatch(/\.delete\(/);
    expect(service).not.toMatch(/chatMessage\.deleteMany|conversation\.delete/);
  });
});
