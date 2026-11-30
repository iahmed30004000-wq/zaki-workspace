import * as React from "react";
import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

(globalThis as { React?: typeof React }).React = React;

import { RECENT_MAX, addRecent, parseRecent } from "@/lib/chat/v2/desktop/recent-search";
import { DK_SEARCH_TABS, dkRecentPeople, dkTabData } from "@/lib/chat/v2/desktop/search-tabs";
import { AR } from "@/lib/i18n/dict";
import type { ChatListSearchDto } from "@/server/chat/search";

const read = (rel: string) => readFileSync(path.resolve(__dirname, "..", rel), "utf8").replace(/\r\n/g, "\n");

/** The computer's search as a page (the reference 5.3), with the tabs our one search can answer. */
describe("the search's tabs", () => {
  const data = { chats: [{ id: "c" }], people: [{ id: "p" }], messages: [{ id: "m" }] } as unknown as ChatListSearchDto;

  it("are the three kinds the search answers, and all of them together", () => {
    expect([...DK_SEARCH_TABS]).toEqual(["all", "chats", "people", "messages"]);
    for (const key of DK_SEARCH_TABS) expect(AR[`chatls.tab.${key}`], key).toBeTruthy();
  });

  it("cut the answer to one kind without changing its shape", () => {
    expect(dkTabData(data, "all")).toBe(data);
    expect(dkTabData(data, "people")).toEqual({ chats: [], people: data.people, messages: [] });
    expect(dkTabData(data, "messages")).toEqual({ chats: [], people: [], messages: data.messages });
  });

  it("show the people last written with, newest first, private chats only", () => {
    const row = (id: string, kind: "DM" | "TOPIC", at: string | null, peerId = "p-" + id) => ({ id, kind, peerId, lastMessage: at ? ({ at } as never) : null });
    const rows = [row("a", "DM", "2026-01-01T10:00:00Z"), row("t", "TOPIC", "2026-01-03T10:00:00Z"), row("b", "DM", "2026-01-02T10:00:00Z"), row("n", "DM", null), row("s", "DM", "2026-01-04T10:00:00Z", "me")];
    expect(dkRecentPeople(rows, "me").map((r) => r.id)).toEqual(["b", "a"]);
  });
});

describe("«الأخيرة» stays on the device", () => {
  it("keeps the newest first, each once, and no more than its share", () => {
    let list = addRecent([], { href: "/chat/a", title: "أ" });
    list = addRecent(list, { href: "/chat/b", title: "ب" });
    list = addRecent(list, { href: "/chat/a", title: "أ" });
    expect(list.map((r) => r.href)).toEqual(["/chat/a", "/chat/b"]);
    for (let i = 0; i < 20; i++) list = addRecent(list, { href: `/chat/${i}`, title: "x" });
    expect(list).toHaveLength(RECENT_MAX);
  });

  it("believes only this app's chat addresses, whatever the memory holds", () => {
    expect(parseRecent(null)).toEqual([]);
    expect(parseRecent("{oops")).toEqual([]);
    expect(parseRecent(JSON.stringify([{ href: "https://elsewhere.test/x", title: "x" }, { href: "javascript:alert(1)", title: "x" }, { href: "/chatter", title: "x" }, { href: "/chat/ok", title: "تمام", extra: 1 }]))).toEqual([{ href: "/chat/ok", title: "تمام" }]);
  });
});

describe("where the page reaches the screen", () => {
  const column = read("src/components/chat/v2/list/chat-list-column.tsx");

  it("is the computer's alone, and the little overlay stays away while it is up", () => {
    expect(column).toContain("const searchPage = useTgPhoneOn() && dkSearching;");
    expect(column).toContain("{searchPage ? <DkSearchPanel query={query} userId={userId} rows={list.rows}");
    expect(column).toContain("panel={!searchPage} />");
    // `dkSearching` is never true below 768
    expect(column).toContain('const dkSearching = !tall && !rail && (searchOpen || query !== "");');
  });

  it("steps aside for a single letter, and asks the server for nothing new", () => {
    const panel = read("src/components/chat/v2/desktop/dk-search-panel.tsx");
    expect(panel).toContain("if (typed && !asked) return null;");
    // it asks through the one search the list always asked (`useListSearch`): no call of its own
    expect(panel).not.toMatch(/\bapiGet\b|\bfetch\(/);
    expect(panel).toContain("useListSearch(query)");
  });
});
