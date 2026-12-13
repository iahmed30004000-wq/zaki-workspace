/**
 * THE SITE'S THEMES, WRITTEN FOR THE FLUTTER APP (docs/restructure/M3-flutter-app.md, F0).
 *
 * The same palettes as the website and the Kotlin app: this renders `palettes.ts` (+ the Arabic names of `ar.theme.json`) as ONE Dart file,
 * `flutter_app/lib/src/theme/palettes.g.dart`. Generated, never edited by hand (`scripts/build-flutter-generated.mjs`, `--check` fails on a stale file;
 * tests/flutter-generated.test.ts pins it). A palette changed on the site is a palette changed on the phone after the next build. Pure.
 */
import { COLOR_TOKENS, FX_COLORS, PALETTES, type ColorToken } from "./palettes";
import { THEME_KEYS, THEMES, DEFAULT_THEME, themeLabelKey, themeMoodKey } from "./registry";
import { PATTERN } from "./decor";
import { argb, kotlinName } from "./android";
import { dartString } from "../i18n/flutter";

export const FLUTTER_PALETTES_FILE = "flutter_app/lib/src/theme/palettes.g.dart";

/** One layer of a CSS `box-shadow` in logical pixels, its colour as `#AARRGGBB`. */
export type FlutterShadow = { color: string; dx: number; dy: number; blur: number; spread: number };

/**
 * The theme's `shadow-card` (D1's ONE soft shadow level, for floating things) as layers the phone can draw. Only the shape the palettes use is read:
 * `<x> <y> <blur> [<spread>] rgb(<r> <g> <b> / <alpha>)`, comma-separated; anything else throws, so a new shape of shadow stops the generator
 * instead of drawing a wrong one. Pure.
 */
export function parseCardShadow(css: string): FlutterShadow[] {
  const px = "(-?\\d*\\.?\\d+)(?:px)?";
  const layer = new RegExp(`^${px}\\s+${px}\\s+${px}(?:\\s+${px})?\\s+rgb\\(\\s*(\\d+)\\s+(\\d+)\\s+(\\d+)\\s*/\\s*(\\d*\\.?\\d+)\\s*\\)$`);
  return css.split(/,(?![^(]*\))/).map((part) => {
    const m = layer.exec(part.trim());
    if (!m) throw new Error(`shadow-card: a layer the phone cannot draw: "${part.trim()}"`);
    const r = Number(m[5]);
    const g = Number(m[6]);
    const b = Number(m[7]);
    const alpha = Math.round(Math.min(1, Math.max(0, Number(m[8]))) * 255);
    const hex = (n: number) => n.toString(16).padStart(2, "0").toUpperCase();
    return { color: `0x${hex(alpha)}${hex(r)}${hex(g)}${hex(b)}`, dx: Number(m[1]), dy: Number(m[2]), blur: Number(m[3]), spread: Number(m[4] ?? 0) };
  });
}

const dartDouble = (n: number) => (Number.isInteger(n) ? `${n}.0` : `${n}`);

/**
 * The themes whose Today strip wears the project's dusk scene behind «المهمّة الجاية» (`public/brand/hero/workspace-dusk.svg`, the `.zk-hero-photo`
 * rule of src/app/globals.css). tests/flutter-generated.test.ts reads that rule and fails when the two lists differ.
 */
export const DUSK_THEMES: readonly string[] = ["night", "day"];

/** The theme's `radius-card` (a rem of 16 px) in logical pixels: the corner of a card. Only `<n>rem` and `<n>px` are read; anything else throws. Pure. */
export function cardRadiusPx(css: string): number {
  const m = /^(\d*\.?\d+)(rem|px)$/.exec(css.trim());
  if (!m) throw new Error(`radius-card: a value the phone cannot read: "${css}"`);
  return m[2] === "rem" ? Number(m[1]) * 16 : Number(m[1]);
}

/** The door's field of stars of a theme (`PATTERN` of decor.ts: «ليل» and «نهار» wear it), as Dart; `null` for a theme that wears none. */
export function flutterStars(key: string): string {
  const p = (PATTERN as Record<string, { ink: number; tile: number } | undefined>)[key];
  return p ? `ZkStars(ink: ${dartDouble(p.ink)}, tile: ${dartDouble(p.tile)})` : "null";
}

/** The Dart source. `labels` are the Arabic names and moods by dictionary key. */
export function renderFlutterPalettes(labels: Record<string, string>): string {
  const fields = COLOR_TOKENS.map((t: ColorToken) => `  final Color ${kotlinName(t)};`).join("\n");
  const ctor = COLOR_TOKENS.map((t: ColorToken) => `    required this.${kotlinName(t)},`).join("\n");
  const themes = THEME_KEYS.map((key) => {
    const colors = PALETTES[key].colors;
    const args = COLOR_TOKENS.map((t) => `      ${kotlinName(t)}: Color(${argb(colors[t])}),`).join("\n");
    return [
      "  ZkTheme(",
      `    key: ${dartString(key)},`,
      `    label: ${dartString(labels[themeLabelKey(key)] ?? key)},`,
      `    mood: ${dartString(labels[themeMoodKey(key)] ?? "")},`,
      `    dark: ${THEMES[key].dark},`,
      `    kufiHeadings: ${THEMES[key].headingFont === "reem-kufi"},`,
      "    colors: ZkColors(",
      args,
      "    ),",
      `    glassEdge: Color(${argb(FX_COLORS[key]["fx-glass-edge"])}),`,
      `    glassGlow: Color(${argb(FX_COLORS[key]["fx-glass-glow"])}),`,
      "    cardShadow: <ZkShadow>[",
      ...parseCardShadow(PALETTES[key].style["shadow-card"]).map(
        (l) => `      ZkShadow(color: Color(${l.color}), dx: ${dartDouble(l.dx)}, dy: ${dartDouble(l.dy)}, blur: ${dartDouble(l.blur)}, spread: ${dartDouble(l.spread)}),`,
      ),
      "    ],",
      `    cardRadius: ${dartDouble(cardRadiusPx(PALETTES[key].style["radius-card"]))},`,
      `    stars: ${flutterStars(key)},`,
      `    dusk: ${DUSK_THEMES.includes(key)},`,
      "  ),",
    ].join("\n");
  }).join("\n");
  return [
    "// GENERATED by scripts/build-flutter-generated.mjs from src/lib/themes/palettes.ts — do not edit by hand.",
    "// tests/flutter-generated.test.ts fails while this file differs from what the script writes.",
    "import 'dart:ui' show Color;",
    "",
    "/// Every colour a screen may use, by ROLE (the site's tokens).",
    "class ZkColors {",
    "  const ZkColors({",
    ctor,
    "  });",
    "",
    fields,
    "}",
    "",
    "/// One layer of the theme's `shadow-card` (D1's one soft shadow level, for floating things), in logical pixels.",
    "class ZkShadow {",
    "  const ZkShadow({required this.color, required this.dx, required this.dy, required this.blur, required this.spread});",
    "",
    "  final Color color;",
    "  final double dx;",
    "  final double dy;",
    "  final double blur;",
    "  final double spread;",
    "}",
    "",
    "/// The field of eight-pointed stars a theme wears at the door (the site's `PATTERN`, decor.ts): drawn in `accent-2` at [ink], on a square tile of",
    "/// [tile] logical pixels, a star in its middle and a quarter star in each corner.",
    "class ZkStars {",
    "  const ZkStars({required this.ink, required this.tile});",
    "",
    "  final double ink;",
    "  final double tile;",
    "}",
    "",
    "/// One theme of the site: its key (the same as `User.theme`), its Arabic name and mood, light or dark, its colours, the light its glass catches",
    "/// (`fx-glass-edge`, `fx-glass-glow`), its card shadow and corner (`radius-card`), the stars of its door (none for a theme that wears none) and",
    "/// whether its «المهمّة الجاية» wears the project's dusk scene (`dusk`).",
    "class ZkTheme {",
    "  const ZkTheme({",
    "    required this.key,",
    "    required this.label,",
    "    required this.mood,",
    "    required this.dark,",
    "    required this.kufiHeadings,",
    "    required this.colors,",
    "    required this.glassEdge,",
    "    required this.glassGlow,",
    "    required this.cardShadow,",
    "    required this.cardRadius,",
    "    required this.stars,",
    "    required this.dusk,",
    "  });",
    "",
    "  final String key;",
    "  final String label;",
    "  final String mood;",
    "  final bool dark;",
    "  final bool kufiHeadings;",
    "  final ZkColors colors;",
    "  final Color glassEdge;",
    "  final Color glassGlow;",
    "  final List<ZkShadow> cardShadow;",
    "  final double cardRadius;",
    "  final ZkStars? stars;",
    "  final bool dusk;",
    "}",
    "",
    `const String defaultThemeKey = ${dartString(DEFAULT_THEME)};`,
    "",
    "/// The themes in the order the site's picker shows them.",
    "const List<ZkTheme> zkThemes = <ZkTheme>[",
    themes,
    "];",
    "",
    "/// The theme of a key; an unknown or retired key is the default, as on the site (`themeOf`).",
    "ZkTheme themeOf(String? key) => zkThemes.firstWhere((t) => t.key == key, orElse: () => zkThemes.firstWhere((t) => t.key == defaultThemeKey));",
    "",
  ].join("\n");
}
