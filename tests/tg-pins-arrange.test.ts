import { describe, expect, it } from "vitest";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import type { ChatRowDto } from "@/lib/chat/cache/types";
import { pinnedInOrder } from "@/lib/chat/v2/pins-arrange";
import { AR } from "@/lib/i18n/dict";

/** «ترتيب المثبّتات»: the person's pins can be dragged into an order, and the list already shows that order (G1 P-06, G4 GE-40). */
const SRC = (p: string) => readFileSync(join(__dirname, "..", "src", ...p.split("/")), "utf8");

const row = (id: string, over: Partial<ChatRowDto> = {}): ChatRowDto => ({
  id,
  kind: "TOPIC",
  title: `موضوع ${id}`,
  emoji: "💬",
  space: null,
  lastMessage: { id: `m-${id}`, authorName: "سلمى", preview: `رد في ${id}`, kind: "TEXT", at: "2026-11-17T09:05:00.000Z", mine: false },
  unread: 0,
  mentionsUnread: 0,
  muted: false,
  pinnedByMe: false,
  archivedByMe: false,
  markedUnread: false,
  restricted: false,
  ...over,
});

const shape = { scope: "all", spaceId: null } as const;

describe("the pinned chats in the order a drag gave them", () => {
  const rows = [row("a", { pinnedByMe: true }), row("b", { pinnedByMe: true }), row("c"), row("d", { pinnedByMe: true })];
  it("only the person's own pins, in the saved `pins` order", () => {
    expect(pinnedInOrder(rows, shape, { pins: ["d", "a", "b"] }).map((r) => r.id)).toEqual(["d", "a", "b"]);
    expect(pinnedInOrder(rows, shape, {}).map((r) => r.id)).toEqual(["a", "b", "d"]);
  });
  it("a pin the saved order does not know follows the known ones", () => {
    expect(pinnedInOrder(rows, shape, { pins: ["b"] }).map((r) => r.id)).toEqual(["b", "a", "d"]);
  });
});

describe("the arrangement is reachable", () => {
  it("a pinned row's menu offers «ترتيب المثبّتات», and the list hosts the dialog that saves the `pins` scope", () => {
    expect(AR["chatps.arrange_pins"]).toBe("ترتيب المثبّتات");
    expect(SRC("components/chat/v2/row-menu.tsx")).toContain('offers.pin === "unpin" ? (');
    expect(SRC("components/chat/v2/row-menu.tsx")).toContain("askArrangePins");
    expect(SRC("components/chat/v2/list/chat-list-column.tsx")).toContain("<PinsArrangeHost");
    const host = SRC("components/chat/v2/list/pins-arrange.tsx");
    expect(host).toContain("PINS_ORDER_SCOPE");
    expect(host).toContain("ArrangeRows");
  });
});
