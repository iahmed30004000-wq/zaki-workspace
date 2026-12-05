import * as React from "react";
import { createElement, type FunctionComponent, type ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { readFileSync } from "node:fs";
import path from "node:path";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { describe, expect, it, vi } from "vitest";

(globalThis as { React?: typeof React }).React = React;

const where = vi.hoisted(() => ({ pathname: "/chat/s/s1" }));
vi.mock("next/navigation", () => ({
  usePathname: () => where.pathname,
  useRouter: () => ({ push: () => {}, replace: () => {}, refresh: () => {}, back: () => {} }),
  useSearchParams: () => new URLSearchParams(),
}));

import { ChatListColumn } from "@/components/chat/v2/list/chat-list-column";
import { TgPhoneProvider } from "@/components/shell/tg-phone";
import { chatKeys } from "@/lib/chat/cache/keys";
import { installChatDefaults } from "@/lib/chat/cache/share";
import type { ChatListDto, ChatRowDto, SpaceTopicsDto } from "@/lib/chat/cache/types";
import { backTargetFor, createNavTrail } from "@/lib/chat/v2/phone/nav-trail";
import { TG_MOTION, TG_TOPICS_EASE } from "@/lib/chat/v2/phone/motion";
import { flyFrom, groupSwipe, lineDirection, stripNeighbour, stripRows, swapWay, TOPICS_SIZE } from "@/lib/chat/v2/phone/topics";
import { topicsViewAfter, type TopicsView } from "@/lib/chat/v2/phone/topics-view";
import { chatRouteOf } from "@/lib/chat/v2/routes";
import { I18nProvider } from "@/lib/i18n";
import { AR } from "@/lib/i18n/dict";

/** «شاشة المواضيع» (the owner's addendum of 2026-11-28): the phone's forum, its strip of spaces and its sideways movements. */
const ROOT = path.resolve(__dirname, "..");
const read = (rel: string) => readFileSync(path.join(ROOT, rel), "utf8").replace(/\r\n/g, "\n");
const Translations = I18nProvider as unknown as FunctionComponent<{ initial: "ar"; children?: ReactNode }>;
const Queries = QueryClientProvider as unknown as FunctionComponent<{ client: QueryClient; children?: ReactNode }>;
const Tg = TgPhoneProvider as unknown as FunctionComponent<{ on: boolean; children?: ReactNode }>;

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
const space = (id: string, over: Partial<ChatRowDto> = {}) => row(id, { kind: "SPACE", title: `مساحة ${id}`, topicCount: 3, ...over });

describe("the sizes and the timings of the addendum", () => {
  it("the strip is 64 wide like Android's left tabs, its pictures 30 with a 12 name, 56 apart; a row is 64, the header's picture 45, the badge 16, the bar 4", () => {
    expect(TOPICS_SIZE).toMatchObject({ stripPx: 64, marginPx: 7, avatarPx: 30, avatarRadiusPx: 15, labelPx: 12, pitchPx: 56, rowPx: 64, headerAvatarPx: 45, badgePx: 16, barPx: 4 });
  });
  it("300 ms for the collapse on its curve, 200 for the bar, 220 and 24 px for another space, 150 for the rows", () => {
    expect(TG_MOTION).toMatchObject({ topicsCollapseMs: 300, topicsBarMs: 200, topicsSwapMs: 220, topicsSwapShiftPx: 24, topicsRowsFadeMs: 150 });
    expect(TG_TOPICS_EASE).toBe("cubic-bezier(.33,1,.68,1)");
    expect(TG_MOTION.backCommitShare).toBe(0.5);
    // a topic's chat opens as every chat does
    expect(TG_MOTION).toMatchObject({ openMs: 220, openShiftPx: 24 });
  });
});

describe("the strip", () => {
  const list = [space("s2", { unread: 5, muted: true }), row("dm", { kind: "DM" }), space("s1"), space("empty", { topicCount: 0, topicChips: [] }), row("t")];
  it("holds the spaces that have topics, in the list's order: no private chat, no space without topics", () => {
    expect(stripRows(list, "s1", null)).toEqual([
      { id: "s2", title: "مساحة s2", unread: 5, muted: true },
      { id: "s1", title: "مساحة s1", unread: 0, muted: false },
    ]);
  });
  it("always holds the open space: one without topics, and one the list does not show", () => {
    expect(stripRows(list, "empty", null).map((s) => s.id)).toEqual(["s2", "s1", "empty"]);
    expect(stripRows(list, "gone", { id: "gone", name: "المؤرشفة" }).map((s) => s.id)).toEqual(["gone", "s2", "s1"]);
  });
  it("the one before and after, and which side another space comes from", () => {
    const ids = ["a", "b", "c"];
    expect([stripNeighbour(ids, "b", "next"), stripNeighbour(ids, "b", "prev")]).toEqual(["c", "a"]);
    expect([stripNeighbour(ids, "c", "next"), stripNeighbour(ids, "a", "prev"), stripNeighbour(ids, "x", "next")]).toEqual([null, null, null]);
    expect([swapWay(ids, "a", "c"), swapWay(ids, "c", "a")]).toEqual(["next", "prev"]);
  });
  it("a picture flies from the list's circle to the strip's square", () => {
    expect(flyFrom({ left: 320, top: 200, width: 56, height: 56 }, { left: 12, top: 70, width: 56, height: 56 })).toBe("translate(308px, 130px) scale(1, 1)");
  });
});

describe("the sideways fingers", () => {
  const swipe = (fromX: number, dx: number, dy = 0) => groupSwipe({ fromX, dx, dy, minPx: TG_MOTION.topicsSwipePx });
  it("on the topics: left asks for the next space, right for the previous one", () => {
    expect([swipe(250, -90), swipe(150, 90)]).toEqual(["next", "prev"]);
  });
  it("not a short one, not a diagonal one, and never the one from the left edge (that one goes back)", () => {
    expect([swipe(250, -40), swipe(250, -90, 80), swipe(10, 200)]).toEqual([null, null, null]);
  });
});

describe("which way a line runs", () => {
  it("by its first letter: Arabic from the right (its icon at its right), Latin from the left; numbers, signs and nothing: Arabic", () => {
    expect([lineDirection("فريق الردود"), lineDirection("📞 فريق"), lineDirection("@Mkory18"), lineDirection("Manar"), lineDirection("12 قطعة"), lineDirection("🙂"), lineDirection(null)]).toEqual(["rtl", "rtl", "ltr", "ltr", "rtl", "rtl", "rtl"]);
  });
});

describe("when the collapse plays", () => {
  const start: TopicsView = { path: "/chat", kind: "list", forum: null, arrival: 0, leaving: null };
  const walk = (...paths: string[]) => paths.reduce((view, at) => topicsViewAfter(view, at, chatRouteOf(at)), start);
  it("from the list to a space it arrives, and back to the list it leaves with that space", () => {
    expect(walk("/chat/s/s1")).toMatchObject({ arrival: 1, leaving: null });
    expect(walk("/chat/s/s1", "/chat")).toMatchObject({ leaving: "s1" });
    expect(walk("/chat/s/s1", "/chat", "/chat/s/s2")).toMatchObject({ arrival: 2, leaving: null });
  });
  it("another space in the strip keeps the screen; a topic's chat and the way back from it play nothing", () => {
    expect(walk("/chat/s/s1", "/chat/s/s2")).toMatchObject({ arrival: 1, forum: "s2", leaving: null });
    expect(walk("/chat/s/s1", "/chat/a")).toMatchObject({ arrival: 0, leaving: null });
    expect(walk("/chat/s/s1", "/chat/a", "/chat/s/s1")).toMatchObject({ arrival: 0, leaving: null });
    expect(walk("/chat/s/s1", "/chat/a", "/chat")).toMatchObject({ leaving: null });
  });
});

describe("«back» lands on the screen the person came from", () => {
  const trail = (...paths: string[]) => {
    const t = createNavTrail();
    for (const at of paths) t.visit(at);
    return t;
  };
  it("from a topic's chat: its topics, with that space", () => {
    expect(backTargetFor(trail("/chat", "/chat/s/s1", "/chat/a"), "/chat")).toBe("/chat/s/s1");
    // after a look at the chat's information and back
    expect(backTargetFor(trail("/chat", "/chat/s/s1", "/chat/a", "/chat/a/info", "/chat/a"), "/chat")).toBe("/chat/s/s1");
  });
  it("from a chat opened out of the list, and from the topics themselves: the list", () => {
    expect(backTargetFor(trail("/chat", "/chat/a"), "/chat")).toBe("/chat");
    expect(backTargetFor(trail("/chat", "/chat/s/s1", "/chat/a", "/chat/s/s1"), "/chat")).toBe("/chat");
    expect(backTargetFor(trail("/chat/a/info"), "/chat/a")).toBe("/chat/a");
  });
  it("choosing other spaces in the strip does not stack them: the screen before is still the list", () => {
    const t = trail("/chat", "/chat/s/s1");
    t.replacing();
    t.visit("/chat/s/s2");
    expect([t.current(), t.previous()]).toEqual(["/chat/s/s2", "/chat"]);
    t.visit("/chat/b");
    t.visit("/chat/s/s2");
    expect(t.previous()).toBe("/chat");
  });
});

/* ───────── the screen, as a phone with Telegram's look draws it ───────── */
function seeded(over: Partial<SpaceTopicsDto["space"]> = {}, withTopics = true) {
  const client = new QueryClient();
  installChatDefaults(client);
  const list: ChatListDto = { scope: "all", spaceId: null, canOversee: false, rows: [space("s1", { unread: 11 }), row("dm", { kind: "DM", title: "محمد" }), space("s2")] };
  client.setQueryData(chatKeys.list(), list);
  if (withTopics) {
    const data: SpaceTopicsDto = {
      space: { id: "s1", name: "مساحة s1", emoji: "🛒", canModerate: false, canCreateTopic: false, ...over },
      rows: [row("a", { unread: 2 }), row("b", { emoji: "📦", muted: true, unread: 5 }), row("g", { title: "عام", system: true })],
    };
    client.setQueryData(chatKeys.space("s1"), data);
  }
  return client;
}
function draw(on: boolean, variant: "screen" | "column", client = seeded()): string {
  const column = createElement(ChatListColumn, { variant, userId: "u1", guest: false, canMeet: false, rowMenu: true, canPurge: false });
  return renderToStaticMarkup(createElement(Translations, { initial: "ar" }, createElement(Queries, { client }, createElement(Tg, { on }, column))));
}

describe("the screen", () => {
  const html = draw(true, "screen");
  it("is drawn on a phone with the Telegram look, and only there", () => {
    expect(html).toContain("data-topics-screen");
    expect(draw(true, "column")).not.toContain("data-topics-screen");
    expect(draw(false, "screen")).not.toContain("data-topics-screen");
    expect(draw(false, "screen")).toContain("data-chat-forum");
  });
  it("a strip of the two spaces (not the private chat), the open one marked and wearing its unread number, the bar beside it", () => {
    expect(html).toContain('data-strip-item="s1"');
    expect(html).toContain('data-strip-item="s2"');
    expect(html).not.toContain('data-strip-item="dm"');
    expect(html).toMatch(/data-strip-item="s1"[^>]*aria-current="page"/);
    expect(html).toMatch(/data-strip-badge[^>]*>11</);
    expect(html).toContain("data-topics-bar");
  });
  it("64 px rows: the topic's emoji or a coloured «#», «المرسل: آخر رسالة», a blue number, a grey one when muted; «عام» keeps a plain «#»", () => {
    expect(html.match(/data-topic-row=""/g)).toHaveLength(3);
    expect(html).toContain("height:64px");
    expect(html).toContain('href="/chat/a"');
    expect(html).toContain("📦");
    expect(html).toContain("سلمى: ");
    expect(html).toMatch(/data-unread-pill="" class="[^"]*bg-accent [^"]*"/);
    expect(html).toMatch(/data-unread-pill="" class="[^"]*bg-fg-muted\/60[^"]*"/);
    expect(html).toMatch(/data-topic-icon="g" class="[^"]*text-fg-muted[^"]*"[^>]*>#</);
  });
  it("«موضوع جديد» floats only for whoever may open a topic", () => {
    expect(html).not.toContain("data-topics-fab");
    expect(draw(true, "screen", seeded({ canCreateTopic: true }))).toContain("data-topics-fab");
  });
  it("grey rows while the topics are on their way: never an empty screen", () => {
    const waiting = draw(true, "screen", seeded({}, false));
    expect(waiting).toContain("data-topics-skeleton");
    expect(waiting).toContain('data-strip-item="s2"');
    expect(waiting).toContain("<bdi>مساحة s1</bdi>");
  });
});

describe("what keeps it to the phone and to the effects choice", () => {
  it("the topic names under a space's row stop being links only under the phone's Telegram mark, below md", () => {
    const css = read("src/app/tg-phone.css");
    const at = css.indexOf("[data-tg-phone] [data-chat-list] [data-row-chips]");
    expect(at).toBeGreaterThan(css.indexOf("@media not all and (min-width: 768px)"));
    expect(css.slice(at, at + 160)).toContain("pointer-events: none");
  });
  it("every movement of the stylesheet asks for no less motion and the «transitions» choice; the script asks it too", () => {
    const css = read("src/components/chat/v2/tg-sheets.css");
    for (const mark of ["[data-topics-bar]", '[data-topics-swap="next"]', '[data-topics-swap="prev"]', "[data-topics-title][data-way]", "[data-topics-rows][data-fresh]"]) {
      expect(css).toContain(`html:not([data-fx-off~="transitions"]) ${mark}`);
    }
    expect(read("src/components/chat/v2/topics/phone-topics-screen.tsx")).toContain('effectOn("transitions")');
    expect(read("src/lib/chat/v2/phone/topics-gestures.ts")).toContain('effectOn("transitions")');
  });
  it("the collapse moves transforms and opacities only", () => {
    const keys = [...read("src/lib/chat/v2/phone/topics-collapse.ts").matchAll(/\{ (\w+):[^{}]*\}, \{ \1:/g)].map((m) => m[1]);
    expect(keys.length).toBeGreaterThan(3);
    for (const key of keys) expect(["transform", "opacity"]).toContain(key);
  });
  it("«جارٍ تحميل المحادثة…» is grey bubbles on the phone, the words left for a screen reader", () => {
    expect(read("src/components/chat/v2/pane/chat-skeleton.tsx")).toContain('className="sr-only"');
    expect(read("src/components/chat/v2/pane/message-viewport.tsx")).toContain("<ChatSkeleton");
    expect(AR["chatc.loading"]).toBeTruthy();
  });
});

describe("one group's topics", () => {
  const screen = readFileSync(path.resolve(__dirname, "../src/components/chat/v2/topics/phone-topics-screen.tsx"), "utf8").replace(/\r\n/g, "\n");

  it("open inside the panel, beside the strip, with the screen's own rows, and come and go from its side", () => {
    const panel = screen.indexOf('data-topics-panel=""');
    const sheets = screen.indexOf("{/* the sheets read right to left, as everywhere */}");
    const pane = screen.indexOf("<GroupTopicsPane");
    expect(pane).toBeGreaterThan(panel);
    expect(pane).toBeLessThan(sheets);
    expect(screen).toContain('data-topics-group={groupLeaving ? "out" : "in"}');
    expect(screen).toContain("rowPx={TOPICS_SIZE.rowPx} renderRow={renderGroupRow}");
    const css = readFileSync(path.resolve(__dirname, "../src/components/chat/v2/tg-sheets.css"), "utf8").replace(/\r\n/g, "\n");
    const calm = css.indexOf("@media (prefers-reduced-motion: no-preference)", css.indexOf("«شاشة المواضيع»"));
    expect(css.indexOf('[data-topics-group="in"]')).toBeGreaterThan(calm);
    expect(css).toContain("@keyframes zk-topics-group-back {");
  });
});

describe("the strip as Android's left tabs", () => {
  const SRC = (p: string) => readFileSync(path.join(__dirname, "..", "src", ...p.split("/")), "utf8");
  const strip = SRC("components/chat/v2/topics/topic-strip.tsx");
  const screen = SRC("components/chat/v2/topics/phone-topics-screen.tsx");
  it("each tab is a 30 picture with its name at 12 under it, in the colour the person's avatar has everywhere", () => {
    expect(strip).toContain("data-strip-label");
    expect(strip).toContain("fontSize: TOPICS_SIZE.labelPx");
    expect(strip).toContain("colorKey={space.id}");
    expect(strip).toContain("rounded-full");
  });
  it("the strip stands in a rounded pill 7 from the screen's side, top and bottom", () => {
    expect(screen).toContain("data-topics-pill");
    expect(screen).toContain("inset-y-[7px] rounded-2xl");
    expect(screen).toContain("insetInline: TOPICS_SIZE.marginPx");
  });
});

describe("a topic's row as the real Android app draws it (the owner's reference screens, 2026-12-05)", () => {
  const SRC2 = (p: string) => readFileSync(path.join(__dirname, "..", "src", ...p.split("/")), "utf8");
  const row = SRC2("components/chat/v2/topics/topic-row.tsx");
  it("the 28 round icon stands first, then the bold name over «المرسل: النص», the time at the far end", () => {
    expect(row).toContain('className="grid size-7 shrink-0 place-items-center text-2xl leading-none"');
    expect(row).toContain("grid size-7 shrink-0 place-items-center rounded-full");
    expect(row.indexOf("<TopicIcon row={row} />")).toBeLessThan(row.indexOf("data-row-link"));
    expect(row).toContain("text-base font-bold leading-6");
    expect(row).toContain('dir="rtl" className={cn(ROW_BOX');
    expect(row).toContain('"ms-auto shrink-0 ps-2 text-xs tabular-nums"');
  });
  it("the line under the name starts at the icon's side whichever way its words run", () => {
    expect(row).toContain('<p dir="rtl" data-row-preview');
    expect(row).toContain("text-[15px] leading-6 text-start");
  });
});
