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
import * as topicsModule from "@/lib/chat/v2/phone/topics";
import { lineDirection, TOPICS_SIZE } from "@/lib/chat/v2/phone/topics";
import { topicsViewAfter, type TopicsView } from "@/lib/chat/v2/phone/topics-view";
import { chatRouteOf } from "@/lib/chat/v2/routes";
import { I18nProvider } from "@/lib/i18n";
import { AR } from "@/lib/i18n/dict";

/** «شاشة المواضيع» (the owner's addendum of 2026-11-28): the phone's forum. Since 2026-12-05 it is Android's own: a plain list of rows, no strip of spaces beside it. */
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
  it("a row is 64 high, the header 56 with a 45 picture, and nothing of a strip is left in the sizes", () => {
    expect(TOPICS_SIZE).toEqual({ headerPx: 56, headerAvatarPx: 45, rowPx: 64 });
  });
  it("300 ms for the collapse on its curve, 200 for the bar, 220 and 24 px for another space, 150 for the rows", () => {
    expect(TG_MOTION).toMatchObject({ topicsCollapseMs: 300, topicsBarMs: 200, topicsSwapMs: 220, topicsSwapShiftPx: 24, topicsRowsFadeMs: 150 });
    expect(TG_TOPICS_EASE).toBe("cubic-bezier(.33,1,.68,1)");
    expect(TG_MOTION.backCommitShare).toBe(0.5);
    // a topic's chat opens as every chat does
    expect(TG_MOTION).toMatchObject({ openMs: 220, openShiftPx: 24 });
  });
});

describe("no strip of spaces (the owner, 2026-12-05: the real app has none)", () => {
  it("the pure part keeps no strip: no rows of spaces, no neighbour, no side to come from, no sideways swipe, no flying picture", () => {
    for (const gone of ["stripRows", "stripNeighbour", "swapWay", "groupSwipe", "flyFrom"]) expect(topicsModule).not.toHaveProperty(gone);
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
  it("the topics are the whole width under the header: no strip of spaces, no ground, no bar beside them", () => {
    expect(html).toContain("data-topics-panel");
    for (const mark of ["data-strip-item", "data-topics-strip", "data-topics-ground", "data-topics-pill", "data-topics-bar"]) expect(html).not.toContain(mark);
    expect(html).toMatch(/data-topics-panel="" class="absolute inset-x-0 bottom-0/);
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
    for (const mark of ["[data-topics-rows][data-fresh]"]) {
      expect(css).toContain(`html:not([data-fx-off~="transitions"]) ${mark}`);
    }
    expect(read("src/components/chat/v2/topics/phone-topics-screen.tsx")).toContain('effectOn("transitions")');
    expect(read("src/lib/chat/v2/phone/topics-gestures.ts")).toContain('effectOn("transitions")');
  });
  it("the collapse moves transforms and opacities only", () => {
    const keys = [...read("src/lib/chat/v2/phone/topics-collapse.ts").matchAll(/\{ (\w+):[^{}]*\}, \{ \1:/g)].map((m) => m[1]);
    expect(keys.length).toBeGreaterThan(2);
    for (const key of keys) expect(["transform", "opacity"]).toContain(key);
  });
  it("«جارٍ تحميل المحادثة…» is one small spinner (A4: no grey bubbles that pulse), the words left for a screen reader", () => {
    expect(read("src/components/chat/v2/pane/chat-skeleton.tsx")).toContain("<LoadingSpot");
    expect(read("src/components/chat/v2/pane/chat-skeleton.tsx")).not.toContain("animate-pulse");
    expect(read("src/components/ui/loading-spot.tsx")).toContain('className="sr-only"');
    expect(read("src/components/chat/v2/pane/message-viewport.tsx")).toContain("<ChatSkeleton");
    expect(AR["chatc.loading"]).toBeTruthy();
  });
});

describe("one group's topics", () => {
  const screen = readFileSync(path.resolve(__dirname, "../src/components/chat/v2/topics/phone-topics-screen.tsx"), "utf8").replace(/\r\n/g, "\n");

  it("open inside the panel, with the screen's own rows, and come and go from its side", () => {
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

describe("what is gone with the strip", () => {
  const SRC = (p: string) => readFileSync(path.join(__dirname, "..", "src", ...p.split("/")), "utf8");
  const screen = SRC("components/chat/v2/topics/phone-topics-screen.tsx");
  it("the screen draws no strip, no ground and no pill, and no longer turns to another space by a sideways swipe", () => {
    for (const gone of ["TopicStrip", "topic-strip", "data-topics-ground", "data-topics-pill", "stripRows", "stripNeighbour", "swapWay", "goTo"]) expect(screen).not.toContain(gone);
    const gestures = SRC("lib/chat/v2/phone/topics-gestures.ts");
    expect(gestures).not.toContain("onSwipe");
    expect(gestures).not.toContain("groupSwipe");
    expect(gestures).not.toContain("stripPx");
  });
  it("the strip's component and the collapse's flying pictures are gone", () => {
    expect(() => SRC("components/chat/v2/topics/topic-strip.tsx")).toThrow();
    const collapse = SRC("lib/chat/v2/phone/topics-collapse.ts");
    for (const gone of ["data-strip-item", "data-strip-face", "data-topics-ground", "data-topics-bar", "flyFrom"]) expect(collapse).not.toContain(gone);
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
  it("a group's row has the same shape: its picture first, the bold name over the newest line, the time at the far end", () => {
    const at = row.indexOf("export function TopicGroupRow");
    const group = row.slice(at, row.indexOf("export function TopicsSkeleton"));
    expect(group).toContain('type="button" dir="rtl" data-group-row=');
    expect(group.indexOf("<GroupFace")).toBeLessThan(group.indexOf("<bdi>{group.name}"));
    expect(group).toContain("text-base font-bold leading-6");
    expect(group).toContain('className="size-7 text-xl"');
    expect(group).not.toContain("dir={lineDirection(");
  });
  it("the line under the name starts at the icon's side whichever way its words run", () => {
    expect(row).toContain('<p dir="rtl" data-row-preview');
    expect(row).toContain("text-[15px] leading-6 text-start");
  });
});
