import * as React from "react";
import { createElement, type FunctionComponent, type ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { readFileSync } from "node:fs";
import path from "node:path";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { describe, expect, it, vi } from "vitest";

(globalThis as { React?: typeof React }).React = React;

vi.mock("next/navigation", () => ({
  usePathname: () => "/chat/c1",
  useRouter: () => ({ push: () => {}, replace: () => {}, refresh: () => {} }),
  useSearchParams: () => new URLSearchParams(),
}));

import { InfoTabs } from "@/components/chat/v2/info/info-tabs";
import { activeTabOf, counterKeyOf, emptyKeyOf, INFO_TAB_ORDER, isPagedTab, mediaPageUrl, TAB_KIND, tabCountsOf, tabLabelKey, tabsOf, type InfoTabId, type TabCounts } from "@/lib/chat/v2/info/info-tabs";
import { mediaCountsKey, mediaPagesKey } from "@/lib/chat/v2/info/use-info-tabs";
import { I18nProvider } from "@/lib/i18n";
import { AR } from "@/lib/i18n/dict";
import type { MediaItemDto, MediaPageDto } from "@/server/chat/media";
import { makeHeader } from "./chat-v2-pane-fixtures.test";

/**
 * «الموسيقى» and «الصور المتحركة» — the two tabs the computer's reference has and the panel did not.
 *
 * They are lists of the SAME media route (`?kind=MUSIC`, `?kind=GIF`), so nothing new reads a conversation: a GIF is a picture whose sniffed type is a GIF, the
 * music is every sound that is not a recorded voice note. They are drawn only when they hold something (the four old tabs stay exactly as they were), the voice tab
 * stops counting the songs once the route says how many there are, and an answer of an older server (no `parts`) draws the panel exactly as before.
 */
const Translations = I18nProvider as unknown as FunctionComponent<{ initial: "ar"; children?: ReactNode }>;
const Queries = QueryClientProvider as unknown as FunctionComponent<{ client: QueryClient; children?: ReactNode }>;
const none: TabCounts = { IMAGE: 0, VIDEO: 0, FILE: 0, AUDIO: 0, LINK: 0 };
const ids = (counts: TabCounts | null) => tabsOf({ counts, work: null, pinned: 0, members: null }).map((t) => [t.id, t.count]);
const tabIds = (html: string) => [...html.matchAll(/data-info-tab="([a-z]+)"/g)].map((m) => m[1]);

const item = (id: string, attachment: Partial<MediaItemDto["attachment"]>): MediaItemDto => ({
  id,
  messageId: `m-${id}`,
  at: "2026-11-02T09:00:00.000Z",
  position: 0,
  authorName: "سلمى",
  caption: null,
  attachment: { id, kind: "IMAGE", name: `${id}.bin`, mime: "image/png", size: 2048, url: `/api/chat/attachments/${id}`, ...attachment },
});
const page = (items: MediaItemDto[]): MediaPageDto => ({ items, links: [], next: null });

function draw(counts: TabCounts, pages: Partial<Record<"music" | "gifs" | "voice" | "media", MediaPageDto>>, initialTab: InfoTabId | null, header = makeHeader(), extra: Record<string, unknown> = {}): string {
  const client = new QueryClient();
  client.setQueryData(mediaCountsKey("c1"), counts);
  for (const [tab, data] of Object.entries(pages)) client.setQueryData(mediaPagesKey("c1", tab as "music"), { pages: [data], pageParams: [null] });
  return renderToStaticMarkup(
    createElement(Translations, { initial: "ar" }, createElement(Queries, { client }, createElement(InfoTabs as unknown as FunctionComponent<Record<string, unknown>>, { header, people: null, ...(initialTab ? { initialTab } : {}), ...extra }))),
  );
}

describe("the tabs: «الموسيقى» and «الصور المتحركة» are drawn only when they hold something", () => {
  it("nothing known, or none of either: the four tabs exactly as before", () => {
    expect(ids(null).map((t) => t[0])).toEqual(["media", "files", "links", "voice"]);
    expect(ids(none).map((t) => t[0])).toEqual(["media", "files", "links", "voice"]);
    expect(ids({ ...none, GIF: 0, MUSIC: 0 }).map((t) => t[0])).toEqual(["media", "files", "links", "voice"]);
  });

  it("an older server (no `parts`) changes nothing: every sound is still under «الصوتيات»", () => {
    expect(tabCountsOf({ counts: { ...none, IMAGE: 4, AUDIO: 3 } })).toEqual({ ...none, IMAGE: 4, AUDIO: 3 });
    expect(ids(tabCountsOf({ counts: { ...none, IMAGE: 4, AUDIO: 3 } }))).toEqual([["media", 4], ["files", 0], ["links", 0], ["voice", 3]]);
  });

  it("the music is a part of the sounds and leaves the voice tab; the GIFs are a part of the pictures and stay among the media too", () => {
    const counts = tabCountsOf({ counts: { IMAGE: 5, VIDEO: 1, FILE: 0, AUDIO: 7, LINK: 0 }, parts: { GIF: 2, MUSIC: 3 } });
    expect(ids(counts)).toEqual([["media", 6], ["files", 0], ["links", 0], ["music", 3], ["voice", 4], ["gifs", 2]]);
    // only songs: the voice tab is still drawn (it is one of the four), and it says none
    expect(ids({ ...none, AUDIO: 2, MUSIC: 2 })).toEqual([["media", 0], ["files", 0], ["links", 0], ["music", 2], ["voice", 0]]);
  });

  it("a number that cannot be right never draws a negative count", () => {
    expect(ids({ ...none, AUDIO: 1, MUSIC: 9, GIF: -3 })).toEqual([["media", 0], ["files", 0], ["links", 0], ["music", 1], ["voice", 0]]);
  });

  it("their place, their route kind, their names, their empty sentences and their counters", () => {
    expect(INFO_TAB_ORDER.indexOf("music")).toBe(INFO_TAB_ORDER.indexOf("links") + 1);
    expect(INFO_TAB_ORDER.indexOf("gifs")).toBe(INFO_TAB_ORDER.indexOf("voice") + 1);
    expect(isPagedTab("music") && isPagedTab("gifs")).toBe(true);
    expect([TAB_KIND.music, TAB_KIND.gifs, TAB_KIND.voice]).toEqual(["MUSIC", "GIF", "VOICE"]);
    expect(mediaPageUrl("c1", TAB_KIND.gifs, "a1")).toBe("/api/chat/conversations/c1/media?kind=GIF&before=a1");
    expect(AR[tabLabelKey("music")]).toBe("الموسيقى");
    expect(AR[tabLabelKey("gifs")]).toBe("الصور المتحركة");
    for (const tab of ["music", "gifs"] as const) {
      expect(AR[emptyKeyOf(tab)], tab).toMatch(/[؀-ۿ]/);
      for (const n of [0, 1, 2, 5, 20]) expect(AR[counterKeyOf(tab, n)], `${tab} ${n}`).toMatch(/[؀-ۿ]/);
    }
  });

  it("a conversation that holds only songs opens on them", () => {
    const tabs = tabsOf({ counts: { ...none, AUDIO: 2, MUSIC: 2 }, work: null, pinned: 0, members: null });
    expect(activeTabOf(tabs, null)).toBe("music");
  });
});

describe("the two tabs, drawn", () => {
  const counts: TabCounts = { ...none, IMAGE: 2, AUDIO: 3, GIF: 1, MUSIC: 2 };

  it("the panel shows both tabs after the old ones, each with its number", () => {
    const html = draw(counts, {}, null);
    expect(tabIds(html)).toEqual(["media", "files", "links", "music", "voice", "gifs", "members"]);
    expect(html).toContain("الموسيقى");
    expect(html).toContain("الصور المتحركة");
    // the voice tab's number is the voice notes alone
    expect(/data-info-tab="voice"[^>]*>(?:(?!<\/button>)[\s\S])*>1<\/span>/.test(html)).toBe(true);
    expect(/data-info-tab="music"[^>]*>(?:(?!<\/button>)[\s\S])*>2<\/span>/.test(html)).toBe(true);
  });

  it("a song is listed under its own name, with who sent it, a player and «اعرض بالمحادثة»", () => {
    const song = item("s1", { kind: "AUDIO", name: "أغنية الصباح.mp3", mime: "audio/mpeg", size: 3 * 1024 * 1024, durationMs: 185_000 });
    const html = draw(counts, { music: page([song]) }, "music");
    expect(html).toContain('data-info-tab-panel="music"');
    expect(html).toContain('data-info-list="music"');
    expect(html).toContain('data-info-music-row="s1"');
    expect(html).toContain("أغنية الصباح.mp3");
    expect(html).toContain("سلمى");
    expect(html).toContain("3:05");
    expect(html).toMatch(/<audio[^>]*src="\/api\/chat\/attachments\/s1"/);
    // nothing is fetched until the person presses play
    expect(html).toMatch(/<audio[^>]*preload="none"/);
    expect(html).toContain('data-info-show="m-s1"');
  });

  it("a song whose address is not one of ours is listed but never played", () => {
    const song = item("s2", { kind: "AUDIO", name: "x.mp3", mime: "audio/mpeg", url: "https://evil.example/x.mp3" });
    const html = draw(counts, { music: page([song]) }, "music");
    expect(html).toContain('data-info-music-row="s2"');
    expect(html).not.toContain("<audio");
    expect(html).not.toContain("evil.example");
  });

  it("the GIFs are the media grid (a tap opens the same viewer), and an empty answer says so in its own words", () => {
    const gif = item("g1", { name: "dance.gif", mime: "image/gif" });
    const html = draw(counts, { gifs: page([gif]) }, "gifs");
    expect(html).toContain('data-info-tab-panel="gifs"');
    expect(html).toContain('data-info-list="gifs"');
    expect(html).toContain("data-info-media-grid");
    expect(html).toContain('data-info-media-item="g1"');
    const empty = draw(counts, { gifs: page([]) }, "gifs");
    expect(empty).toContain('data-info-empty="gifs"');
    expect(empty).toContain(AR["chatprof.empty.gifs"]!);
    const noSongs = draw(counts, { music: page([]) }, "music");
    expect(noSongs).toContain(AR["chatprof.empty.music"]!);
  });

  it("the phone's page and the computer's panel draw them too", () => {
    const song = item("s1", { kind: "AUDIO", name: "a.mp3", mime: "audio/mpeg" });
    expect(draw(counts, { music: page([song]) }, "music", makeHeader(), { phone: true })).toContain('data-info-music-row="s1"');
    expect(draw(counts, { music: page([song]) }, "music", makeHeader(), { desk: true })).toContain('data-info-music-row="s1"');
  });
});

describe("the computer's stylesheet", () => {
  const css = readFileSync(path.resolve(__dirname, "../src/app/desktop.css"), "utf8");
  it("the GIF grid reaches the card's edges like the pictures, inside the computer's own media query and before the settings", () => {
    const at = css.indexOf('[data-info-tab-panel="gifs"]');
    expect(at).toBeGreaterThan(0);
    expect(at).toBeLessThan(css.indexOf("the settings on a computer"));
    // the rule sits inside a `min-width: 768px` block: the last media query opened before it is the computer's
    const before = css.slice(0, at);
    expect(before.slice(before.lastIndexOf("@media")).startsWith("@media (min-width: 768px)")).toBe(true);
  });

  it("a GIF that plays by itself is drawn in the grid: the fade-in waits for «loaded», which that picture never says", () => {
    // (a checkout on Windows may hold the sheet with CRLF line ends)
    const sheet = css.replace(/\r\n/g, "\n");
    // the grid hides every picture until it is marked loaded …
    const hidden = sheet.indexOf("[data-info-desk] [data-info-media-grid] img {\n    opacity: 0;");
    expect(hidden).toBeGreaterThan(0);
    // … and `GifThumb`'s moving picture carries `data-gif` and no load mark, so a later, more specific rule shows it
    const shown = sheet.indexOf("[data-info-desk] [data-info-media-grid] img[data-gif] {\n    opacity: 1;");
    expect(shown).toBeGreaterThan(hidden);
  });
});
