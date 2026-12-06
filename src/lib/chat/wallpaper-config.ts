/**
 * THE chat wallpaper library — the one file that holds every name, file, colour, opacity and size of it (the owner, 2026-12-06). Nothing about a wallpaper is
 * written anywhere else: the style rules, the picker and the tests all read this list, so adding a wallpaper is ONE line in `WALLPAPER_OPTIONS`.
 *
 * Three kinds:
 *   tile    a picture that repeats (`tile`: a file of `WALLPAPER_DIR`, drawn `WALLPAPER_TILE_PX` wide, never stretched over the screen); `base` shows until it loads
 *   doodle  «على طراز تيليجرام»: a CSS gradient (`light` / `dark` stops) with the transparent drawing `DOODLE.file` over it, in `ink`, at `DOODLE.opacity`
 *   plain   one calm colour (`color`)
 *
 * Which one a browser that never chose gets: `DEFAULT_WALLPAPER` (by the look: light or dark). The choice itself is kept by the browser (`wallpaper.ts`).
 * The colours here are the wallpapers' own: the messages sit on opaque bubbles of the theme, so they stay readable over every one of them.
 */
export const WALLPAPER_DIR = "/brand/wallpapers/";

/** The width (and height: the pictures are square) a tile is drawn at, whatever the screen. */
export const WALLPAPER_TILE_PX = 300;

/** The transparent drawing of «على طراز تيليجرام»: black lines on nothing, drawn through a mask in the colour of the look and at this opacity. */
export const DOODLE = { file: "doodle-lines.webp", opacity: 0.2, ink: { light: "#000000", dark: "#ffffff" } } as const;

/** The direction of the gradient of «على طراز تيليجرام» (the light one runs from the pale corner to the turquoise one). */
export const DOODLE_GRADIENT_ANGLE = "135deg";

export type Look = "light" | "dark";

export type WallpaperOption =
  | { key: string; name: string; kind: "tile"; tile: string; base: string }
  | { key: string; name: string; kind: "doodle"; light: readonly string[]; dark: readonly string[] }
  | { key: string; name: string; kind: "plain"; color: string };

export const WALLPAPER_OPTIONS: readonly WallpaperOption[] = [
  { key: "zaki-blue", name: "نقشة ذكي زرقاء", kind: "tile", tile: "zaki-blue.webp", base: "#e4eef1" },
  { key: "zaki-green", name: "نقشة ذكي خضراء", kind: "tile", tile: "zaki-green.webp", base: "#e3f3eb" },
  { key: "zaki-dark", name: "نقشة ذكي ليلية", kind: "tile", tile: "zaki-dark.webp", base: "#0f1923" },
  { key: "telegram", name: "على طراز تيليجرام", kind: "doodle", light: ["#d4e7ab", "#b3dbb7", "#91cfc2"], dark: ["#10302b", "#0e2a33", "#0b1f2e"] },
  { key: "plain-light", name: "سادة فاتح", kind: "plain", color: "#f2f2ee" },
  { key: "plain-green", name: "سادة أخضر هادئ", kind: "plain", color: "#d9e8d2" },
  { key: "plain-blue", name: "سادة أزرق هادئ", kind: "plain", color: "#d6e4f0" },
  { key: "plain-night", name: "سادة ليلي", kind: "plain", color: "#0f1923" },
];

/** What a browser that never chose gets, by the look of the theme (light themes / dark themes). */
export const DEFAULT_WALLPAPER: Record<Look, string> = { light: "zaki-blue", dark: "zaki-dark" };
