import type { KeyValueStore } from "@/lib/guide/storage";
import { DEFAULT_WALLPAPER, DOODLE, DOODLE_GRADIENT_ANGLE, WALLPAPER_DIR, WALLPAPER_OPTIONS, WALLPAPER_TILE_PX, type Look, type WallpaperOption } from "./wallpaper-config";

/**
 * The chat wallpaper of THIS browser (the owner, 2026-12-06): a cookie, which the root layout reads so the first frame already wears it, and localStorage as a
 * second memory for a browser whose cookies were cleared (the boot script puts it back before the first paint). No account field, no migration: the same way as
 * the rail's width. Everything that is a name, file, colour, opacity or size lives in `wallpaper-config.ts`; this file only turns that list into style rules.
 *
 * The page carries `data-chat-wp="<key>"` on <html>. The rules below set seven variables per option; the chat's surfaces (desktop.css, tg-phone.css) only read them:
 *   --wp-base     the colour or gradient under everything
 *   --wp-img      the repeating picture of a tile (or none)
 *   --wp-mask     the repeating drawing of the doodle style, drawn through `--wp-ink` (or none)
 *   --wp-ink      the colour of that drawing
 *   --wp-opacity  how strongly the picture / drawing shows
 *   --wp-size     the width of one repeat
 */
export const WALLPAPER_ATTR = "data-chat-wp";
export const WALLPAPER_COOKIE = "zk_chat_wp";
export const WALLPAPER_STORAGE_KEY = "zk-chat-wp";
export const WALLPAPER_COOKIE_MAX_AGE = 60 * 60 * 24 * 365;

export const WALLPAPER_KEYS: readonly string[] = WALLPAPER_OPTIONS.map((option) => option.key);

export function optionOf(key: string | null | undefined): WallpaperOption | undefined {
  return WALLPAPER_OPTIONS.find((option) => option.key === key);
}

/** The key if it is one of the library, otherwise nothing (a cookie or a stored value is never trusted). */
export function wallpaperKeyOf(value: unknown): string | undefined {
  return typeof value === "string" && WALLPAPER_KEYS.includes(value) ? value : undefined;
}

/** The variables of one option, as they look in the given look (light or dark themes). */
export function wallpaperVars(option: WallpaperOption, look: Look): Record<string, string> {
  const none = { "--wp-img": "none", "--wp-mask": "none", "--wp-ink": "transparent", "--wp-opacity": "1" };
  if (option.kind === "tile") return { "--wp-base": option.base, ...none, "--wp-img": `url(${WALLPAPER_DIR}${option.tile})` };
  if (option.kind === "doodle") {
    const stops = option[look].join(", ");
    return { "--wp-base": `linear-gradient(${DOODLE_GRADIENT_ANGLE}, ${stops})`, ...none, "--wp-mask": `url(${WALLPAPER_DIR}${DOODLE.file})`, "--wp-ink": DOODLE.ink[look], "--wp-opacity": String(DOODLE.opacity) };
  }
  return { "--wp-base": option.color, ...none };
}

const block = (selector: string, vars: Record<string, string>) => `${selector}{${Object.entries(vars).map(([name, value]) => `${name}:${value}`).join(";")}}`;

/** Every rule of the library (one `<style>` in the root layout): the size once, each option by its key, and the defaults for a browser that never chose. */
export function wallpaperCss(options: readonly WallpaperOption[] = WALLPAPER_OPTIONS): string {
  const rules = [block("html", { "--wp-size": `${WALLPAPER_TILE_PX}px` })];
  const sel = (key: string, look: Look) => `html${look === "dark" ? ".dark" : ""}[${WALLPAPER_ATTR}="${key}"]`;
  for (const option of options) {
    rules.push(block(sel(option.key, "light"), wallpaperVars(option, "light")));
    // a dark look only differs for the doodle style (its gradient and ink); every other option reads the same
    if (option.kind === "doodle") rules.push(block(sel(option.key, "dark"), wallpaperVars(option, "dark")));
  }
  for (const look of ["light", "dark"] as const) {
    const option = options.find((o) => o.key === DEFAULT_WALLPAPER[look]);
    if (option) rules.push(block(`html${look === "dark" ? ".dark" : ""}:not([${WALLPAPER_ATTR}])`, wallpaperVars(option, look)));
  }
  return rules.join("\n");
}

/** What the cookie says (anything unknown reads as «never chose»). */
export function parseWallpaperCookie(raw: string | null | undefined): string | undefined {
  return wallpaperKeyOf(raw);
}

export function writeWallpaperCookie(key: string, doc: Pick<Document, "cookie"> | null): void {
  if (!doc || !wallpaperKeyOf(key)) return;
  try {
    doc.cookie = `${WALLPAPER_COOKIE}=${key}; path=/; max-age=${WALLPAPER_COOKIE_MAX_AGE}; SameSite=Lax`;
  } catch {
    /* a blocked document.cookie only means the server paints the default for the first frame */
  }
}

export function readStoredWallpaper(store: KeyValueStore | null): string | undefined {
  if (!store) return undefined;
  try {
    return wallpaperKeyOf(store.getItem(WALLPAPER_STORAGE_KEY));
  } catch {
    return undefined;
  }
}

export function writeStoredWallpaper(store: KeyValueStore | null, key: string): void {
  if (!store || !wallpaperKeyOf(key)) return;
  try {
    store.setItem(WALLPAPER_STORAGE_KEY, key);
  } catch {
    /* blocked or full: the cookie still holds it */
  }
}

/** Picks a wallpaper for this browser now: the page changes at once, the cookie and the device storage remember it. */
export function chooseWallpaper(key: string, env: { html: Pick<HTMLElement, "setAttribute">; doc: Pick<Document, "cookie"> | null; store: KeyValueStore | null }): boolean {
  if (!wallpaperKeyOf(key)) return false;
  env.html.setAttribute(WALLPAPER_ATTR, key);
  writeWallpaperCookie(key, env.doc);
  writeStoredWallpaper(env.store, key);
  return true;
}

/** What this browser holds now: the page's own attribute (the cookie, painted by the server), else the device storage; otherwise nothing (the look's default). */
export function currentWallpaper(html: Pick<HTMLElement, "getAttribute">, store: KeyValueStore | null): string | undefined {
  return wallpaperKeyOf(html.getAttribute(WALLPAPER_ATTR)) ?? readStoredWallpaper(store);
}

/** The option a browser sees, `key` being what it chose (or nothing): the choice, else the default of the look. */
export function effectiveWallpaper(key: string | undefined, look: Look): WallpaperOption | undefined {
  return optionOf(wallpaperKeyOf(key) ?? DEFAULT_WALLPAPER[look]);
}
