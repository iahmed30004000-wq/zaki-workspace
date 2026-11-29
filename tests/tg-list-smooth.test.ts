import * as React from "react";
import { readFileSync } from "node:fs";
import path from "node:path";
import { afterEach, describe, expect, it, vi } from "vitest";

(globalThis as { React?: typeof React }).React = React;

import { PhoneSearchPill } from "@/components/chat/v2/phone/list-bar";
import { StoriesStack, stackFaces } from "@/components/chat/v2/stories/stories-stack";
import { attachFolderPager, pagerCommits, pagerIntent, pagerOffset, pagerWay, type PagerBox, type PagerEnv, type PagerWay } from "@/lib/chat/v2/phone/folder-pager";
import { ringsOf } from "@/lib/chat/v2/stories/model";
import type { StoriesFeedDto, StoryDto, StoryPersonDto } from "@/lib/chat/v2/stories/types";
import { AR } from "@/lib/i18n/dict";
import { render } from "./ui-render";

/** The owner, 2026-11-29: the stories left the top of the list («معوقة الشاشة»), and the list moves like the app's («حركة لفوق وتحت ويمين ويسار مش سلسة»). */
const read = (rel: string) => readFileSync(path.resolve(__dirname, "..", rel), "utf8").replace(/\r\n/g, "\n");
const WIDTH = 390;

describe("a finger drags the folder's chats", () => {
  it("takes a sideways move and leaves a vertical one to the list", () => {
    expect(pagerIntent(5, 4)).toBe("undecided");
    expect(pagerIntent(-30, 6)).toBe("drag");
    expect(pagerIntent(12, 30)).toBe("scroll");
    expect(pagerIntent(20, 18)).toBe("scroll");
  });

  it("brings the next folder with a finger going left, and holds at the ends", () => {
    expect(pagerWay(-10)).toBe("next");
    expect(pagerWay(10)).toBe("prev");
    expect(pagerOffset(-200, true)).toBe(-200);
    expect(pagerOffset(-100, false)).toBe(-30);
    expect(pagerOffset(900, false)).toBe(72);
  });

  it("turns on a long drag or a flick, never on a finger that was coming back or where there is no folder", () => {
    expect(pagerCommits({ dx: -150, vx: -0.1, width: WIDTH, there: true })).toBe(true);
    expect(pagerCommits({ dx: -100, vx: -0.1, width: WIDTH, there: true })).toBe(false);
    expect(pagerCommits({ dx: -60, vx: -0.9, width: WIDTH, there: true })).toBe(true);
    expect(pagerCommits({ dx: -200, vx: 0.6, width: WIDTH, there: true })).toBe(false);
    expect(pagerCommits({ dx: -300, vx: -1, width: WIDTH, there: false })).toBe(false);
  });

  afterEach(() => vi.useRealTimers());

  const world = (over: Partial<{ still: boolean; rowOpen: boolean; has: (way: PagerWay) => boolean }> = {}) => {
    vi.useFakeTimers();
    const listeners = new Map<string, ((event: unknown) => void)[]>();
    const page = { style: { transform: "", transition: "" } };
    const said: string[] = [];
    const box = {
      addEventListener: (type: string, listener: (event: unknown) => void) => void listeners.set(type, [...(listeners.get(type) ?? []), listener]),
      removeEventListener: (type: string, listener: (event: unknown) => void) => void listeners.set(type, (listeners.get(type) ?? []).filter((l) => l !== listener)),
      setPointerCapture: () => undefined,
    };
    const env: PagerEnv = {
      page: () => page,
      width: () => WIDTH,
      rtl: () => true,
      still: () => over.still ?? false,
      has: over.has ?? (() => true),
      rowOpen: () => over.rowOpen ?? false,
      onPeek: (way) => void said.push(`peek ${way}`),
      onTurn: (way) => void said.push(`turn ${way} at "${page.style.transform}"`),
    };
    const detach = attachFolderPager(box as unknown as PagerBox, env);
    const fire = (type: string, event: unknown) => (listeners.get(type) ?? []).forEach((l) => l(event));
    const target = (within: string[]) => ({ closest: (selector: string) => (within.some((w) => selector.includes(w)) ? {} : null) });
    const finger = (type: string, x: number, y: number, at: number, within = ["[data-chat-rows]"]) => fire(type, { pointerId: 1, pointerType: "touch", isPrimary: true, clientX: x, clientY: y, timeStamp: at, target: target(within) });
    return { page, said, finger, fire, detach, listeners };
  };

  it("the page follows the finger, the folder beside it is asked for, and past the share it turns once the page has left", () => {
    const w = world();
    w.finger("pointerdown", 300, 400, 0);
    w.finger("pointermove", 270, 402, 50);
    w.finger("pointermove", 120, 405, 400);
    expect(w.page.style.transform).toBe("translate3d(-180px, 0, 0)");
    expect(w.said).toEqual(["peek next"]);
    w.finger("pointerup", 120, 405, 600);
    expect(w.page.style.transform).toBe(`translate3d(-${WIDTH}px, 0, 0)`);
    expect(w.said).toEqual(["peek next"]);
    vi.advanceTimersByTime(200);
    // the folder changes while the old page is still away: it never jumps back for a frame
    expect(w.said).toEqual(["peek next", `turn next at "translate3d(-${WIDTH}px, 0, 0)"`, "peek null"]);
    expect(w.page.style.transform).toBe("");
  });

  it("a short slow pull goes back, and the click that follows is swallowed", () => {
    const w = world();
    w.finger("pointerdown", 100, 400, 0);
    w.finger("pointermove", 140, 400, 300);
    w.finger("pointerup", 150, 400, 900);
    expect(w.page.style.transform).toBe("translate3d(0px, 0, 0)");
    const click = { preventDefault: vi.fn(), stopPropagation: vi.fn() };
    w.fire("click", click);
    expect(click.preventDefault).toHaveBeenCalled();
    vi.advanceTimersByTime(500);
    expect(w.said.some((s) => s.startsWith("turn"))).toBe(false);
    expect(w.listeners.get("click")).toEqual([]);
  });

  it("leaves alone the folders' strip, the edge of the swipe back, an open row, a vertical scroll and a row's own buttons", () => {
    const quiet = (act: (w: ReturnType<typeof world>) => void, over: Parameters<typeof world>[0] = {}) => {
      const w = world(over);
      act(w);
      expect(w.page.style.transform).toBe("");
      expect(w.said).toEqual([]);
    };
    const drag = (w: ReturnType<typeof world>, from: number, to: number, within?: string[]) => {
      w.finger("pointerdown", from, 400, 0, within);
      w.finger("pointermove", to, 400, 100, within);
    };
    quiet((w) => drag(w, 200, 80, ["[data-chat-rows]", "[data-tg-stick]"]));
    quiet((w) => drag(w, 200, 80, ["[data-chat-phone-bar]"]));
    quiet((w) => drag(w, 10, 200));
    quiet((w) => drag(w, 200, 80), { rowOpen: true });
    quiet((w) => {
      w.finger("pointerdown", 200, 400, 0);
      w.finger("pointermove", 204, 440, 40);
      w.finger("pointermove", 80, 460, 200);
    });
    // rightwards on a row with buttons uncovers them (the page reads right to left) where no folder stands that way
    quiet((w) => drag(w, 100, 220, ["[data-chat-rows]", "[data-row-swipe]"]), { has: (way) => way === "next" });
    const back = world();
    drag(back, 100, 220, ["[data-chat-rows]", "[data-row-swipe]"]);
    expect(back.said).toEqual(["peek prev"]);
    const w = world();
    drag(w, 220, 100, ["[data-chat-rows]", "[data-row-swipe]"]);
    expect(w.said).toEqual(["peek next"]);
  });

  it("where movement is asked to be still it turns at once", () => {
    const w = world({ still: true });
    w.finger("pointerdown", 300, 400, 0);
    w.finger("pointermove", 90, 400, 100);
    w.finger("pointerup", 90, 400, 120);
    expect(w.said.at(-2)).toMatch(/^turn next/);
    expect(w.page.style.transform).toBe("");
  });
});

describe("the list's top scrolls with the chats, by the browser alone", () => {
  const css = read("src/app/tg-phone.css");
  const column = read("src/components/chat/v2/list/chat-list-column.tsx");
  const rows = read("src/components/chat/v2/list/virtual-rows.tsx");

  it("the pill and the folders are inside the rows' scroller, the folders held at its top", () => {
    expect(column).toContain('<div data-tg-pill-wrap="" className="flex shrink-0 flex-col">');
    expect(column).toContain('<div data-tg-stick="">{tabs}</div>');
    expect(rows).toContain("{head}");
    expect(css).toContain("[data-tg-phone] [data-tg-stick] {\n    position: sticky;\n    top: 0;");
    // no script moves them as the list is scrolled
    expect(column + css).not.toContain("--fold-");
    expect(read("src/components/chat/v2/list/tg-list-motion.tsx")).not.toContain("setProperty");
  });

  it("holds the places of the owner's video: the buttons at the right, the chats under the bar at the foot", () => {
    expect(css).toContain("[data-tg-phone] [data-chat-list] :is([data-chat-fab], [data-forum-fab]) {\n    right: 1rem;");
    expect(css).toContain('#zk-main:has([data-chat-screen="list"]):not(:has([data-chat-forum-screen])) {\n    padding-bottom: 0;');
    expect(css).toContain("[data-chat-theme] > button > span,");
    expect(css).toContain("scale: 0.82;");
  });

  it("a row keeps its buttons' swipe only where no folder stands that way", () => {
    expect(read("src/components/chat/v2/list/chat-row.tsx")).toContain('enabled: () => box.getAttribute("data-row-swipe-open") === "true" || !box.closest("[data-tg-pager-prev]"),');
    expect(column).toContain('...(nextTab(folders, folder, "prev") ? { "data-tg-pager-prev": "" } : {})');
  });

  it("the bar's search picture waits for the pill to leave", () => {
    expect(css).toContain("[data-tg-phone] [data-folder-swipe]:not([data-tg-pill-gone]) [data-chat-phone-search-open] {\n    display: none;");
    expect(render(React.createElement(PhoneSearchPill, { onOpen: () => undefined }))).toContain("data-tg-search-pill");
  });
});

describe("the stories keep out of the chats' way", () => {
  const later = new Date(Date.now() + 3_600_000).toISOString();
  const story = (id: string, seen: boolean): StoryDto => ({ id, kind: "IMAGE", url: `/api/stories/${id}/media`, caption: "", createdAt: new Date().toISOString(), expiresAt: later, seen });
  const person = (userId: string, name: string, stories: StoryDto[], mine = false): StoryPersonDto => ({ userId, name, avatarUrl: null, mine, stories });
  const me = { userId: "me", name: "أحمد", avatarUrl: null };
  const stack = (people: StoryPersonDto[], open = false) => {
    const feed: StoriesFeedDto = { me, people };
    return render(React.createElement(StoriesStack, { me, rings: ringsOf(feed, Date.now()), seen: new Set<string>(), open, onToggle: () => undefined }));
  };

  it("on a phone they are a stack of three faces at most in the bar, the unseen on top", () => {
    const people = [person("me", "أحمد", [story("m", true)], true), person("a", "سامر", [story("1", true)]), person("b", "ليلى", [story("2", false)]), person("c", "رنا", [story("3", true)])];
    const faces = stackFaces(ringsOf({ me, people }, Date.now()));
    expect(faces).toHaveLength(3);
    expect(faces[0]!.userId).toBe("b");
    const html = stack(people);
    expect(html).toContain('data-stories-stack=""');
    expect(html).toContain(`aria-label="${AR["tgstories.row.label"]}"`);
    expect(html).toContain('aria-expanded="false"');
    expect(html.match(/data-story-ring="unseen"/g)).toHaveLength(1);
    expect(stack(people, true)).toContain('aria-expanded="true"');
  });

  it("the list asks for the stack only under Telegram's look on a phone; everywhere else the row stands as before", () => {
    expect(column()).toContain("camera: storyCamera === true, tuck: tg });");
    expect(read("src/components/chat/v2/stories/use-stories.tsx")).toContain("row: showRow && !tuck ? rowOf(open) : null,");
  });
  const column = () => read("src/components/chat/v2/list/chat-list-column.tsx");
});
