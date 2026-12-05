import { describe, expect, it } from "vitest";
import type { ChatRowDto } from "@/lib/chat/cache/types";
import { expandSpaces, type GroupMeta, type SpaceGroups } from "@/lib/chat/v2/groups";
import { rowItems, type ListItem } from "@/lib/chat/list-folders";

/**
 * The owner's report of 2026-12-05: «تكرار المحادثات بالقائمة». In a folder of the person's own that holds a whole space AND a topic of it ticked by hand («أضف لمجلد» on the
 * topic's menu), the topic stood twice: inside its group (the space is drawn as its groups) and again as a loose row beside them. A conversation is drawn once in a list.
 */
const topic = (id: string, groupId: string | null, over: Partial<ChatRowDto> = {}): ChatRowDto => ({
  id,
  kind: "TOPIC",
  title: `موضوع ${id}`,
  emoji: "💬",
  space: { id: "s1", name: "العمل" },
  lastMessage: null,
  unread: 0,
  mentionsUnread: 0,
  muted: false,
  pinnedByMe: false,
  archivedByMe: false,
  markedUnread: false,
  restricted: false,
  topicType: "DISCUSSION",
  groupId,
  ...over,
});
const space = (id: string): ChatRowDto => ({ ...topic(id, null), kind: "SPACE", title: `مساحة ${id}`, space: null, topicChips: [] });
const dm = (id: string): ChatRowDto => ({ ...topic(id, null), kind: "DM", title: `خاص ${id}`, space: null });
const ads: GroupMeta = { id: "g-ads", name: "التسويق", emoji: null, position: 0, restricted: false };

const keyOf = (item: ListItem): string => item.key;
const known = (topics: ChatRowDto[]): Map<string, SpaceGroups> => new Map([["s1", { groups: [ads], topics, canManage: false }]]);

describe("a folder never draws a conversation twice", () => {
  it("a topic ticked by hand in a space the folder holds whole is drawn inside its group only", () => {
    const inGroup = topic("a", "g-ads");
    const loose = topic("b", null);
    // the folder's rows: the space, then the two topics the person ticked (the list of one list holds none of them by itself)
    const items = expandSpaces([space("s1"), inGroup, loose, dm("x")], known([inGroup, loose]), "عام");
    const ids = items.map((i) => (i.type === "row" ? i.id : i.type === "group" ? i.group.key : i.key));
    expect(ids).toEqual(["group:s1:g-ads", "group:s1:general", "x"]);
  });

  it("a topic the group does not hold (archived by the person) is still drawn, on its own, so it is never lost", () => {
    const archived = topic("c", "g-ads", { archivedByMe: true });
    const items = expandSpaces([space("s1"), archived], known([topic("a", "g-ads"), archived]), "عام");
    expect(items.some((i) => i.type === "row" && i.id === "c")).toBe(true);
  });

  it("a topic of a space the folder does not expand (no groups there) keeps its row", () => {
    const other = topic("o", null, { space: { id: "s2", name: "ثانية" } });
    const items = expandSpaces([space("s1"), other], known([topic("a", "g-ads")]), "عام");
    expect(items.some((i) => i.type === "row" && i.id === "o")).toBe(true);
  });

  it("whatever the rows are, no two items of the list share a key", () => {
    const a = topic("a", "g-ads");
    const rows = [space("s1"), a, a, dm("x"), dm("x")];
    const keys = expandSpaces(rows, known([a]), "عام").map(keyOf);
    expect(new Set(keys).size).toBe(keys.length);
    const flat = rowItems(rows).map(keyOf);
    expect(new Set(flat).size).toBe(flat.length);
  });
});
