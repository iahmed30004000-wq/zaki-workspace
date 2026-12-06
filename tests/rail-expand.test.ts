import * as React from "react";
import { createElement, type FunctionComponent, type ReactElement, type ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it, vi } from "vitest";

(globalThis as { React?: typeof React }).React = React;

vi.mock("next/navigation", () => ({
  usePathname: () => "/my-work",
  useRouter: () => ({ push: () => {}, replace: () => {}, refresh: () => {} }),
  useSearchParams: () => new URLSearchParams(),
}));

import { Rail } from "@/components/shell/rail";
import { RAIL, clampRailWidth, railOpensAt } from "@/components/shell/rail-metrics";
import { parseRailCookie, readRailOpen, writeRailCookie, writeRailOpen } from "@/components/shell/rail-state";
import { ToastProvider } from "@/components/ui/toast";
import { I18nProvider } from "@/lib/i18n";
import { AR } from "@/lib/i18n/dict";
import { buildNav, type NavRole, type NavSubject, type PlaceKey } from "@/lib/nav/places";
import { effectiveCapabilities } from "@/server/policy/capabilities";

/**
 * A5 — «الشريط الجانبي» that opens and closes: the names of the places beside their icons, a button at the top and the edge to drag, the width and the
 * time from ONE constants file, the memory a cookie (the server reads it, so there is no flash), and the company's Arabic name — a key of the dictionary — beside the logo
 * only while it is open. The pointer's drag itself is proven in a real browser (the PR's recording); here the pure parts and the markup.
 */
const ROOT = path.resolve(__dirname, "..");
const read = (rel: string): string => readFileSync(path.join(ROOT, rel), "utf8");

const Translations = I18nProvider as unknown as FunctionComponent<{ initial: "ar"; children?: ReactNode }>;
const Queries = QueryClientProvider as unknown as FunctionComponent<{ client: QueryClient; children?: ReactNode }>;
const Toasts = ToastProvider as unknown as FunctionComponent<{ children?: ReactNode }>;
const USER = { name: "أحمد الكوري", username: "ahmad", email: "ahmad@example.test", avatarUrl: null };
const who = (role: NavRole): NavSubject => ({ role, caps: [...effectiveCapabilities({ role })], navV2: true });

function rail(extra: Record<string, unknown> = {}): string {
  const client = new QueryClient();
  client.setQueryData(["notifications"], { items: [], unreadCount: 0 });
  const element: ReactElement = createElement(Rail, { nav: buildNav(who("MEMBER")), current: "work" as PlaceKey, pathname: "/my-work", user: USER, rank: "MEMBER" as NavRole, isGuest: false, ...extra });
  return renderToStaticMarkup(createElement(Translations, { initial: "ar" }, createElement(Queries, { client }, createElement(Toasts, null, element))));
}
const aside = (html: string): string => /<aside\b[^>]*data-shell="rail"[^>]*>/.exec(html)?.[0] ?? "";

describe("the measures: one file, and the class and the number agree", () => {
  it("closed is 72 and open is wider; the time is 200 ms", () => {
    expect(RAIL.CLOSED_PX).toBe(72);
    expect(RAIL.OPEN_PX).toBeGreaterThan(RAIL.CLOSED_PX);
    expect(RAIL.MS).toBe(200);
  });

  it("the stylesheet-free classes in rail.tsx say the same numbers as the constants", () => {
    const source = read("src/components/shell/rail.tsx");
    expect(source).toContain(`w-[${RAIL.CLOSED_PX}px]`);
    expect(source).toContain(`duration-${RAIL.MS}`);
    expect(source).toContain("motion-reduce:transition-none");
    // no width of its own is written next to the constants
    expect(source).not.toMatch(/width:\s*\d{3}/);
  });

  it("a drag is held between closed and open, and lets go on the side it was pulled past the middle of", () => {
    expect(clampRailWidth(10)).toBe(RAIL.CLOSED_PX);
    expect(clampRailWidth(10_000)).toBe(RAIL.OPEN_PX);
    expect(clampRailWidth(NaN)).toBe(RAIL.CLOSED_PX);
    expect(clampRailWidth(150.4)).toBe(150);
    const middle = RAIL.CLOSED_PX + (RAIL.OPEN_PX - RAIL.CLOSED_PX) * RAIL.DRAG_SNAP;
    expect(railOpensAt(middle - 1)).toBe(false);
    expect(railOpensAt(middle)).toBe(true);
    expect(railOpensAt(0)).toBe(false);
    expect(railOpensAt(9999)).toBe(true);
  });
});

describe("the memory: a cookie the server reads, localStorage as the second", () => {
  it("only «1» reads as open; anything else is closed, as the rail always was", () => {
    expect(parseRailCookie("1")).toBe(true);
    for (const raw of ["0", "", "true", "yes", undefined, null]) expect(parseRailCookie(raw as string | undefined), String(raw)).toBe(false);
  });

  it("writes the cookie for a year on the whole site, and survives a blocked document", () => {
    const doc = { cookie: "" };
    writeRailCookie(true, doc);
    expect(doc.cookie).toBe(`zk-rail=1; path=/; max-age=${60 * 60 * 24 * 365}; SameSite=Lax`);
    writeRailCookie(false, doc);
    expect(doc.cookie).toContain("zk-rail=0");
    expect(() => writeRailCookie(true, null)).not.toThrow();
    const blocked = Object.defineProperty({}, "cookie", { set() { throw new Error("blocked"); } }) as Pick<Document, "cookie">;
    expect(() => writeRailCookie(true, blocked)).not.toThrow();
  });

  it("the store is read forgivingly: missing, odd or throwing reads as «no memory»", () => {
    const mem = new Map<string, string>();
    const store = { getItem: (k: string) => mem.get(k) ?? null, setItem: (k: string, v: string) => void mem.set(k, v), removeItem: (k: string) => void mem.delete(k) };
    expect(readRailOpen(store)).toBeNull();
    writeRailOpen(store, true);
    expect(readRailOpen(store)).toBe(true);
    writeRailOpen(store, false);
    expect(readRailOpen(store)).toBe(false);
    mem.set(RAIL.STORAGE_KEY, "maybe");
    expect(readRailOpen(store)).toBeNull();
    expect(readRailOpen(null)).toBeNull();
    const throwing = { getItem: () => { throw new Error("x"); }, setItem: () => { throw new Error("x"); }, removeItem: () => {} };
    expect(readRailOpen(throwing)).toBeNull();
    expect(() => writeRailOpen(throwing, true)).not.toThrow();
  });

  it("the app layout reads the cookie on the server and hands it to the frame, which writes it back", () => {
    expect(read("src/app/(app)/layout.tsx")).toContain("RAIL.COOKIE");
    expect(read("src/app/(app)/layout.tsx")).toContain("defaultRailOpen={railOpen}");
    const shell = read("src/components/app-shell.tsx");
    expect(shell).toContain("writeRailCookie(next, document)");
    expect(shell).toContain("open={railOpen}");
    expect(shell).toContain("onOpenChange={setRailOpen}");
  });
});

describe("the rail, closed and open", () => {
  it("closed: 72 px, no name beside the logo, the button says «وسّع» and is not expanded", () => {
    const html = rail({ onOpenChange: () => {} });
    expect(aside(html)).toContain('data-rail-open="false"');
    // the closed rail carries only the measures (--rail-cell …), never a width: the class is the 72 px
    expect(aside(html)).toContain("--rail-cell:44px");
    expect(aside(html)).not.toMatch(/style="[^"]*(?:^|;)width:/);
    expect(html).not.toContain("data-rail-name");
    expect(html).toMatch(/<button[^>]*data-rail-toggle=""[^>]*aria-expanded="false"/);
    expect(html).toContain(`aria-label="${AR["rail.expand"]}"`);
  });

  it("open: 248 px from the constant, the Arabic name of the team (a dictionary key) beside the logo, the button says «ضيّق» and is expanded", () => {
    const html = rail({ open: true, onOpenChange: () => {} });
    expect(aside(html)).toContain('data-rail-open="true"');
    expect(aside(html)).toContain(`width:${RAIL.OPEN_PX}px`);
    expect(html).toMatch(/data-rail-name=""[^>]*>[\s\S]*تيم ذكي/);
    expect(html).toMatch(/<button[^>]*data-rail-toggle=""[^>]*aria-expanded="true"/);
    expect(html).toContain(`aria-label="${AR["rail.collapse"]}"`);
    // the foot wears its row variants while open: the avatar shows the person's name
    expect(html).toContain("أحمد الكوري");
  });

  it("the Arabic name is a key of the dictionary, written nowhere in the component", () => {
    expect(AR["app.nameAr"]).toBe("تيم ذكي");
    expect(read("src/components/shell/rail.tsx")).toContain('t("app.nameAr")');
    expect(read("src/components/shell/rail.tsx")).not.toContain("تيم ذكي");
  });

  it("the edge is a separator the keyboard can reach (Enter or Space toggles); without a handler the rail cannot be opened and draws neither the button nor the edge", () => {
    const html = rail({ onOpenChange: () => {} });
    expect(html).toMatch(/role="separator"[^>]*aria-orientation="vertical"[^>]*tabindex="0"|role="separator"[^>]*tabindex="0"[^>]*aria-orientation="vertical"/);
    expect(html).toContain(`aria-label="${AR["rail.resize"]}"`);
    const fixed = rail();
    expect(fixed).not.toContain("data-rail-toggle");
    expect(fixed).not.toContain("data-rail-edge");
    expect(aside(fixed)).toContain('data-rail-open="false"');
  });

  it("the edge keeps to the START side's free edge with logical properties (so it follows the page's direction), and the drag reads the direction", () => {
    const source = read("src/components/shell/rail.tsx");
    expect(source).toContain("inset-y-0 end-0");
    expect(source).toContain('getComputedStyle(aside.current).direction === "rtl"');
    expect(source).toContain("setPointerCapture");
  });
});

describe("the movement: short, and none when less movement is asked for", () => {
  const css = read("src/app/desktop.css");

  it("the open rail lays every cell as a row with its name; a short window does not take the names away", () => {
    expect(css).toContain('[data-shell="rail"][data-rail-open="true"] nav a');
    expect(css).toContain("flex-direction: row;");
    expect(css).toMatch(/\[data-rail-open="true"\] nav a > span:last-child[^{]*\{[^}]*clip-path: none;/);
    // the rules for the open rail come after the short-screen steps they undo
    expect(css.indexOf('[data-rail-open="true"] nav a > span:last-child')).toBeGreaterThan(css.indexOf("@media (max-height: 579px)"));
  });

  it("under the device's «less movement», the person's transitions switch and the movements at «min» the width changes at once", () => {
    expect(css).toMatch(/@media \(prefers-reduced-motion: reduce\) \{\s*\[data-shell="rail"\] \{\s*transition: none;/);
    expect(css).toMatch(/html\[data-fx-off~="transitions"\] \[data-shell="rail"\],\s*html\[data-dk-motion="min"\] \[data-shell="rail"\] \{\s*transition: none;/);
  });
});
