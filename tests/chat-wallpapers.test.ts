import * as React from "react";
import { createElement, type FunctionComponent, type ReactNode } from "react";
import { readFileSync, readdirSync, existsSync } from "node:fs";
import path from "node:path";
import vm from "node:vm";
import { renderToStaticMarkup } from "react-dom/server";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { describe, expect, it, vi } from "vitest";
import { DEFAULT_WALLPAPER, DOODLE, WALLPAPER_DIR, WALLPAPER_OPTIONS, WALLPAPER_TILE_PX, type WallpaperOption } from "@/lib/chat/wallpaper-config";
import { WALLPAPER_ATTR, WALLPAPER_COOKIE, WALLPAPER_KEYS, WALLPAPER_STORAGE_KEY, chooseWallpaper, currentWallpaper, effectiveWallpaper, parseWallpaperCookie, wallpaperCss, wallpaperKeyOf } from "@/lib/chat/wallpaper";
import { bootScript } from "@/lib/themes/boot";
import { I18nProvider } from "@/lib/i18n";
import { ToastProvider } from "@/components/ui/toast";
import { WallpaperBlock } from "@/components/settings-me/wallpaper-block";

// The components are TSX; under vitest their JSX compiles to React.createElement, which needs a global React.
(globalThis as { React?: typeof React }).React = React;

vi.mock("next/navigation", () => ({ useRouter: () => ({ push() {}, replace() {}, refresh() {} }), usePathname: () => "/", useSearchParams: () => new URLSearchParams() }));

const root = path.resolve(__dirname, "..");
const read = (file: string) => readFileSync(path.join(root, file), "utf8");
const Translations = I18nProvider as unknown as FunctionComponent<{ initial: "ar"; children?: ReactNode }>;
const Queries = QueryClientProvider as unknown as FunctionComponent<{ client: QueryClient; children?: ReactNode }>;
const Toasts = ToastProvider as unknown as FunctionComponent<{ children?: ReactNode }>;

function memory() {
  const data = new Map<string, string>();
  return { getItem: (k: string) => data.get(k) ?? null, setItem: (k: string, v: string) => void data.set(k, v), removeItem: (k: string) => void data.delete(k), data };
}

/** Every source file of the app (so "nobody else holds a wallpaper's file, colour or number" is a search, not a promise). */
function sources(dir: string, out: string[] = []): string[] {
  for (const entry of readdirSync(path.join(root, dir), { withFileTypes: true })) {
    const rel = path.join(dir, entry.name);
    if (entry.isDirectory()) sources(rel, out);
    else if (/\.(tsx?|css)$/.test(entry.name)) out.push(rel);
  }
  return out;
}

describe("the old wallpapers are gone", () => {
  it("public/brand/wallpapers holds the four files of the library and nothing else (no patterns, no photo/ folder, no doodles.svg)", () => {
    expect(readdirSync(path.join(root, "public/brand/wallpapers")).sort()).toEqual(["doodle-lines.webp", "zaki-blue.webp", "zaki-dark.webp", "zaki-green.webp"]);
    expect(existsSync(path.join(root, "public/brand/tg"))).toBe(false);
  });
  it("no source file draws, lists or styles an old one", () => {
    for (const file of sources("src")) {
      const text = read(file);
      expect(text, file).not.toMatch(/wallpapers\/photo|doodles\.svg|PHOTO_WALLPAPERS|PATTERN_WALLPAPERS|data-chat-wallpaper|--chat-wallpaper-image|tintSvg/);
    }
  });
  it("the choice is not an account field: the prefs schema has no wallpaper and the device mirror keeps none", () => {
    expect(read("src/lib/chat/prefs.ts")).not.toMatch(/wallpaper/i);
    expect(read("src/lib/device-prefs.ts")).not.toMatch(/wallpaper/i);
  });
});

describe("the library: five kinds, all in one config file", () => {
  const byKind = (kind: WallpaperOption["kind"]) => WALLPAPER_OPTIONS.filter((o) => o.kind === kind);
  it("three Zaki tiles (blue, green, dark), the Telegram style and a set of plain colours (light, calm green, calm blue, night)", () => {
    expect(byKind("tile").map((o) => o.key)).toEqual(["zaki-blue", "zaki-green", "zaki-dark"]);
    expect(byKind("doodle").map((o) => o.key)).toEqual(["telegram"]);
    expect(byKind("plain").map((o) => o.key)).toEqual(["plain-light", "plain-green", "plain-blue", "plain-night"]);
    expect(new Set(WALLPAPER_KEYS).size).toBe(WALLPAPER_OPTIONS.length);
    for (const option of WALLPAPER_OPTIONS) expect(option.name, option.key).toMatch(/[؀-ۿ]/);
  });
  it("every file the list names exists, and the tile is 300 px wide while the drawing shows at 0.2", () => {
    for (const option of byKind("tile")) expect(existsSync(path.join(root, "public", WALLPAPER_DIR, (option as Extract<WallpaperOption, { kind: "tile" }>).tile)), option.key).toBe(true);
    expect(existsSync(path.join(root, "public", WALLPAPER_DIR, DOODLE.file))).toBe(true);
    expect(WALLPAPER_TILE_PX).toBe(300);
    expect(DOODLE.opacity).toBe(0.2);
    expect(wallpaperCss()).toContain("--wp-size:300px");
  });
  it("the defaults: the blue tile for the light looks, the dark one for the dark looks", () => {
    expect(DEFAULT_WALLPAPER).toEqual({ light: "zaki-blue", dark: "zaki-dark" });
    const css = wallpaperCss();
    expect(css).toMatch(/html:not\(\[data-chat-wp\]\)\{[^}]*zaki-blue\.webp/);
    expect(css).toMatch(/html\.dark:not\(\[data-chat-wp\]\)\{[^}]*zaki-dark\.webp/);
  });
  it("the Telegram style is a CSS gradient under the transparent drawing at 0.2, black on the light looks and white on the dark ones over a darker gradient", () => {
    const css = wallpaperCss();
    const light = /html\[data-chat-wp="telegram"\]\{([^}]*)\}/.exec(css)?.[1] ?? "";
    const dark = /html\.dark\[data-chat-wp="telegram"\]\{([^}]*)\}/.exec(css)?.[1] ?? "";
    for (const rule of [light, dark]) {
      expect(rule).toContain("linear-gradient(");
      expect(rule).toContain(`--wp-mask:url(${WALLPAPER_DIR}${DOODLE.file})`);
      expect(rule).toContain("--wp-opacity:0.2");
    }
    expect(light).toContain("--wp-ink:#000000");
    expect(dark).toContain("--wp-ink:#ffffff");
    expect(light).not.toEqual(dark);
  });
  it("adding a wallpaper is one line: a new option in the list gets its own rule and nothing else changes", () => {
    const extra: WallpaperOption = { key: "plain-rose", name: "سادة وردي", kind: "plain", color: "#f1d9e0" };
    const before = wallpaperCss().split("\n");
    const after = wallpaperCss([...WALLPAPER_OPTIONS, extra]).split("\n");
    expect(after.length).toBe(before.length + 1);
    expect(after.filter((line) => !before.includes(line))).toEqual([`html[${WALLPAPER_ATTR}="plain-rose"]{--wp-base:#f1d9e0;--wp-img:none;--wp-mask:none;--wp-ink:transparent;--wp-opacity:1}`]);
  });
  it("nobody else holds a wallpaper's file, colour, opacity or size: the only files that name a .webp of the library or a hex colour of it are the config", () => {
    const hexes = WALLPAPER_OPTIONS.flatMap((o) => (o.kind === "tile" ? [o.base] : o.kind === "plain" ? [o.color] : [...o.light, ...o.dark])).map((h) => h.toLowerCase());
    for (const file of sources("src")) {
      if (file.endsWith(path.join("chat", "wallpaper-config.ts"))) continue;
      const text = read(file).toLowerCase();
      for (const name of ["zaki-blue", "zaki-green", "zaki-dark", "doodle-lines"]) expect(text, `${file} ${name}`).not.toContain(`${name}.webp`);
    }
    // the colours: in every file that handles the wallpaper (the theme palettes are another system and may share a hex by chance)
    for (const file of ["src/lib/chat/wallpaper.ts", "src/components/settings-me/wallpaper-block.tsx", "src/app/layout.tsx", "src/lib/themes/boot.ts", "src/app/globals.css", "src/app/desktop.css", "src/app/tg-phone.css"]) {
      const text = read(file).toLowerCase();
      for (const hex of hexes) expect(text, `${file} ${hex}`).not.toContain(hex);
    }
    for (const file of ["src/app/globals.css", "src/app/desktop.css", "src/app/tg-phone.css"]) expect(read(file), file).not.toMatch(/--wp-size:\s*\d/);
  });
});

describe("the choice belongs to this browser", () => {
  it("picking sets the page's attribute at once and is remembered by a cookie and by the device storage; an unknown key is refused", () => {
    const attrs: Record<string, string> = {};
    const doc = { cookie: "" };
    const store = memory();
    const env = { html: { setAttribute: (k: string, v: string) => void (attrs[k] = v) }, doc, store };
    expect(chooseWallpaper("telegram", env)).toBe(true);
    expect(attrs[WALLPAPER_ATTR]).toBe("telegram");
    expect(doc.cookie).toContain(`${WALLPAPER_COOKIE}=telegram`);
    expect(doc.cookie).toContain("max-age=31536000");
    expect(store.data.get(WALLPAPER_STORAGE_KEY)).toBe("telegram");
    expect(chooseWallpaper("../../etc", env)).toBe(false);
    expect(attrs[WALLPAPER_ATTR]).toBe("telegram");
    expect(parseWallpaperCookie("zaki-green")).toBe("zaki-green");
    expect(parseWallpaperCookie("x")).toBeUndefined();
    expect(wallpaperKeyOf(undefined)).toBeUndefined();
  });
  it("a browser that never chose gets the look's default; a stored choice is read back when the page has none", () => {
    expect(effectiveWallpaper(undefined, "light")?.key).toBe("zaki-blue");
    expect(effectiveWallpaper(undefined, "dark")?.key).toBe("zaki-dark");
    expect(effectiveWallpaper("telegram", "dark")?.key).toBe("telegram");
    const store = memory();
    store.setItem(WALLPAPER_STORAGE_KEY, "zaki-green");
    expect(currentWallpaper({ getAttribute: () => null }, store)).toBe("zaki-green");
    expect(currentWallpaper({ getAttribute: () => "plain-blue" }, store)).toBe("plain-blue");
    expect(currentWallpaper({ getAttribute: () => null }, null)).toBeUndefined();
  });
  it("the root layout paints the cookie's choice on <html> and carries the rules; the boot script restores it from the device storage before the first paint", () => {
    const layout = read("src/app/layout.tsx");
    expect(layout).toContain("WALLPAPER_COOKIE");
    expect(layout).toContain("wallpaperCss()");
    expect(layout).toContain("WALLPAPER_ATTR");
    const attrs: Record<string, string> = {};
    const run = (stored: string | null, existing?: string) => {
      const html = {
        style: { setProperty() {}, removeProperty() {} },
        setAttribute: (k: string, v: string) => void (attrs[k] = v),
        getAttribute: (k: string) => (k === WALLPAPER_ATTR ? existing ?? attrs[k] ?? null : null),
        removeAttribute() {},
        classList: { toggle() {} },
      };
      vm.runInNewContext(bootScript(), {
        document: { documentElement: html, cookie: "", querySelector: () => null },
        localStorage: { getItem: (k: string) => (k === WALLPAPER_STORAGE_KEY ? stored : null) },
        window: {},
      });
    };
    run("zaki-dark");
    expect(attrs[WALLPAPER_ATTR]).toBe("zaki-dark");
    delete attrs[WALLPAPER_ATTR];
    run("not-a-wallpaper");
    expect(attrs[WALLPAPER_ATTR]).toBeUndefined();
    run("zaki-dark", "telegram");
    expect(attrs[WALLPAPER_ATTR]).toBeUndefined();
  });
});

describe("the surfaces and the picker", () => {
  it("the page, the phone's screen and a swatch share ONE paint rule built from the variables; the panes over it are clear so the messages sit on the wallpaper", () => {
    const globals = read("src/app/globals.css");
    expect(globals).toMatch(/\.zk-wp-paint,\s*\[data-chat-shell="desktop"\],\s*\[data-tg-phone\] \[data-chat-phone-screen\] \{[^}]*background: var\(--wp-base/);
    expect(globals).toContain("mask-image: var(--wp-mask, none)");
    expect(globals).toContain("opacity: var(--wp-opacity, 1)");
    expect(read("src/app/desktop.css")).toContain('html [data-chat-shell="desktop"] [data-chat-pane-root] [role="log"][data-conversation-id]');
    expect(read("src/app/tg-phone.css")).toContain('[data-tg-phone] [data-chat-phone-screen] [role="log"][data-conversation-id]');
  });
  it("the settings screen lists every option of the library as a swatch, drawn by the same variables, and says the choice is for this browser", () => {
    const html = renderToStaticMarkup(createElement(Translations, { initial: "ar" }, createElement(Queries, { client: new QueryClient() }, createElement(Toasts, null, createElement(WallpaperBlock)))));
    expect(html.match(/data-wallpaper="/g)).toHaveLength(WALLPAPER_OPTIONS.length);
    for (const kind of ["tile", "doodle", "plain"]) expect(html).toContain(`data-wallpaper-kind="${kind}"`);
    for (const option of WALLPAPER_OPTIONS) {
      expect(html).toContain(`data-wallpaper="${option.key}"`);
      expect(html).toContain(option.name);
    }
    expect(html).toContain("--wp-img:url(/brand/wallpapers/zaki-blue.webp)");
    expect(html).toContain('aria-checked="true"');
    expect(html.match(/aria-checked="true"/g)).toHaveLength(1);
  });
});
