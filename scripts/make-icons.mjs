/**
 * Draws the logo and the app icons of «Zaki Team» from the owner's approved logo: `docs/brand/zaki-team-logo-1024.png`, a 1024x1024 full
 * square (approved 2026-12-13).
 *
 *   node scripts/make-icons.mjs
 *
 * It needs `sharp` (a dev dependency) and writes files that are COMMITTED: the build does not run this
 * script, so nothing is drawn on the production server. The logo is the owner's picture and is never
 * redrawn or recoloured here, only resized: every picture below is that square at its size, and where a
 * system cuts the icon to a shape (below) the square is set a little smaller on its own field.
 *
 *   public/brand/logo/zaki-team-512.webp 512x512  the logo the site draws (top bar, side menu, sign-in door), lossless WebP
 *   public/icons/icon-192.png           192x192  purpose "any"        the web app manifest
 *   public/icons/icon-512.png           512x512  purpose "any"
 *   public/icons/icon-maskable-512.png  512x512  purpose "maskable"   the system cuts the shape
 *   src/app/apple-icon.png              180x180  the iPhone home screen (fitted as the maskable one; see below)
 *   src/app/icon.png                    512x512  the favicon of the tab (Next links it)
 *   flutter_app/.../mipmap-*\/ic_launcher.png             the plain launcher icon, five densities (no phone that installs the app shows it)
 *   flutter_app/.../mipmap-*\/ic_launcher_foreground.png  the adaptive launcher icon's layer, five densities (Android 8 and later)
 *   flutter_app/.../drawable-*\/splash_logo.png           the logo on the app's launch screen, five densities
 *   flutter_app/.../values/colors.xml                    the launch screen's colour and the adaptive icon's background
 *   flutter_app/assets/brand/logo-192.png 192x192  the logo inside the Flutter app (its sign-in door draws it at 56)
 *
 * "Maskable": Android may cut an icon to a circle, a squircle or a rounded square. Everything that matters
 * must lie inside the SAFE ZONE, a circle of 80% of the icon's width in the middle (radius 40% of the size).
 * The approved logo's drawing reaches a little past it (the tip of the dolphin's tail, 0.42 of the size from
 * the centre: `markReach()` measures it), so where a system cuts the icon — the maskable icon, and the iPhone's, which
 * this repository's test held to the same circle before the approved logo (iOS itself only rounds the corners) —
 * the logo is set smaller by what it needs and a pixel more (`SAFE_ZONE / reach`, 484 of 512) and its field is carried to
 * the edges by repeating the logo's own edge pixels (`fitted()`): nothing is redrawn and no colour is added.
 * The adaptive icon's layer (108dp, of which a circle of 66dp is always shown) does the same with its own
 * safe circle (`ADAPTIVE_SAFE_ZONE`). Every other picture is the whole logo.
 *
 * If you change the logo, run this again and commit what it writes: tests/pwa-icons.test.ts draws it afresh and
 * fails when a committed file differs.
 */
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import sharp from "sharp";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");

/** The owner's approved logo (2026-12-13): the one source of every picture below. */
export const SOURCE = "docs/brand/zaki-team-logo-1024.png";

/** The logo the site draws (`src/components/logo.tsx`), cut from SOURCE. */
export const LOGO = "public/brand/logo/zaki-team-512.webp";

/** The default theme's surface colour («ليل»: src/lib/themes/palettes.ts, `night`.surface): the splash screen and the title bar of the installed app. */
export const BACKGROUND = "#050F1F";

/** The maskable safe zone: a circle of this radius, as a fraction of the icon size, around the centre. */
export const SAFE_ZONE = 0.4;

/** The adaptive icon's safe zone: a circle of 66dp in its 108dp layer, so a radius of 33/108 of the layer. */
export const ADAPTIVE_SAFE_ZONE = 33 / 108;

/** The corners of the logo on the app's launch screen: 22% of its width, the corners the site rounds it with (`ZakiMark`, rounded-[22%]). */
export const SPLASH_CORNER = 0.22;

/** A pixel belongs to the drawing (white) from this red value: the blue background never gets there (its red stays under 60). */
export const DRAWING_RED = 170;

const ANDROID_RES = "flutter_app/android/app/src/main/res";

/** The Android densities and how many pixels one dp is in each. */
const DENSITIES = [
  ["mdpi", 1],
  ["hdpi", 1.5],
  ["xhdpi", 2],
  ["xxhdpi", 3],
  ["xxxhdpi", 4],
];

/** The pictures, where they go and what shape each is. */
export const OUTPUTS = [
  { file: LOGO, size: 512, kind: "logo" },
  { file: "public/icons/icon-192.png", size: 192, kind: "any" },
  { file: "public/icons/icon-512.png", size: 512, kind: "any" },
  { file: "public/icons/icon-maskable-512.png", size: 512, kind: "maskable" },
  { file: "src/app/apple-icon.png", size: 180, kind: "apple" },
  { file: "src/app/icon.png", size: 512, kind: "any" },
  ...DENSITIES.map(([d, x]) => ({ file: `${ANDROID_RES}/mipmap-${d}/ic_launcher.png`, size: 48 * x, kind: "launcher" })),
  ...DENSITIES.map(([d, x]) => ({ file: `${ANDROID_RES}/mipmap-${d}/ic_launcher_foreground.png`, size: 108 * x, kind: "adaptive" })),
  ...DENSITIES.map(([d, x]) => ({ file: `${ANDROID_RES}/drawable-${d}/splash_logo.png`, size: 112 * x, kind: "splash" })),
  { file: "flutter_app/assets/brand/logo-192.png", size: 192, kind: "any" },
];

/** The text the script writes: the colours the app's launch screen and its adaptive icon name. */
export const COLORS_XML = `${ANDROID_RES}/values/colors.xml`;

/** The logo as raw RGB at its own size, with the farthest distance of its drawing from the centre (a fraction of the size). */
export async function markReach() {
  const { data, info } = await sharp(join(ROOT, SOURCE)).removeAlpha().raw().toBuffer({ resolveWithObject: true });
  const centre = (info.width - 1) / 2;
  let reach = 0;
  for (let y = 0; y < info.height; y++) {
    for (let x = 0; x < info.width; x++) {
      if ((data[(y * info.width + x) * 3] ?? 0) < DRAWING_RED) continue;
      reach = Math.max(reach, Math.hypot(x - centre, y - centre));
    }
  }
  return { reach: reach / info.width, width: info.width, height: info.height };
}

/** The logo's own blue: the average of the pixels along its four edges, as `#RRGGBB`. */
export async function fieldColour() {
  const { data, info } = await sharp(join(ROOT, SOURCE)).removeAlpha().raw().toBuffer({ resolveWithObject: true });
  const sum = [0, 0, 0];
  let n = 0;
  for (let i = 0; i < info.width; i++) {
    for (const [x, y] of [[i, 0], [i, info.height - 1], [0, i], [info.width - 1, i]]) {
      for (let c = 0; c < 3; c++) sum[c] += data[(y * info.width + x) * 3 + c] ?? 0;
      n++;
    }
  }
  return `#${sum.map((v) => Math.round(v / n).toString(16).padStart(2, "0")).join("").toUpperCase()}`;
}

/** The whole logo at [size], opaque. */
function whole(size) {
  return sharp(join(ROOT, SOURCE)).removeAlpha().resize(size, size, { kernel: "lanczos3" });
}

/**
 * Where the logo sits in a picture of [size] whose drawing may reach at most [zone] of the size from the centre: a square of `zone / reach`
 * of the size less one pixel (never larger than the picture), its side of the same parity as the size, so the margin is the same on every
 * side and the logo stays exactly in the middle (half a pixel off would carry the tip of the tail out of the circle). The pixel spared is the
 * resampler's: a resized edge spreads by up to a pixel, which carried a smaller logo 0.17 of a pixel out of the adaptive circle.
 */
export function innerSquare(size, zone, reach) {
  let side = Math.min(size, Math.floor((size * zone - 1) / reach));
  if ((size - side) % 2 !== 0) side -= 1;
  return { side, margin: (size - side) / 2 };
}

/** The logo set smaller on its own field (`innerSquare`), the field carried to the edges by repeating its own edge pixels. */
async function fitted(size, zone) {
  const { reach } = await markReach();
  const { side, margin } = innerSquare(size, zone, reach);
  const square = await whole(side).png().toBuffer();
  return sharp(square).extend({ top: margin, bottom: margin, left: margin, right: margin, extendWith: "copy" });
}

/** The logo with the site's rounded corners, on the launch screen's colour (opaque: the corners are that colour). */
async function rounded(size) {
  const radius = Math.round(size * SPLASH_CORNER);
  const mask = Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${size}" height="${size}"><rect width="${size}" height="${size}" rx="${radius}" ry="${radius}"/></svg>`);
  // each step in bytes of its own: in one pipeline sharp drops the alpha (whole) only at the end, after the mask, and the corners came out black
  const square = await whole(size).png().toBuffer();
  const cut = await sharp(square).ensureAlpha().composite([{ input: mask, blend: "dest-in" }]).png().toBuffer();
  return sharp(await sharp(cut).flatten({ background: BACKGROUND }).png().toBuffer());
}

/** One picture, as bytes: PNG, opaque, no transparency anywhere — or, for the site's logo, a lossless WebP. */
export async function renderIcon({ size, kind }) {
  const png = (image) => image.removeAlpha().png({ compressionLevel: 9, adaptiveFiltering: true }).toBuffer();
  switch (kind) {
    case "logo":
      return whole(size).webp({ lossless: true, effort: 6 }).toBuffer();
    case "maskable":
    case "apple":
      return png(await fitted(size, SAFE_ZONE));
    case "adaptive":
      return png(await fitted(size, ADAPTIVE_SAFE_ZONE));
    case "splash":
      return png(await rounded(size));
    default:
      return png(whole(size));
  }
}

/** The colours of the app's launch screen and adaptive icon (`values/colors.xml`). */
export async function renderColors() {
  return [
    '<?xml version="1.0" encoding="utf-8"?>',
    "<!-- Written by scripts/make-icons.mjs: run it again rather than editing this file. -->",
    "<resources>",
    "    <!-- the launch screen behind the logo: the default theme's surface («ليل»), as the site's installed app opens -->",
    `    <color name="splash_background">${BACKGROUND}</color>`,
    "    <!-- the logo's own blue, under the adaptive icon's layer (which covers it everywhere) -->",
    `    <color name="ic_launcher_background">${await fieldColour()}</color>`,
    "</resources>",
    "",
  ].join("\n");
}

export async function main() {
  for (const spec of OUTPUTS) {
    const bytes = await renderIcon(spec);
    const target = join(ROOT, spec.file);
    mkdirSync(dirname(target), { recursive: true });
    writeFileSync(target, bytes);
    console.log(`${spec.file}  ${spec.size}x${spec.size}  ${spec.kind}  ${(bytes.length / 1024).toFixed(1)} KB`);
  }
  const colors = join(ROOT, COLORS_XML);
  mkdirSync(dirname(colors), { recursive: true });
  writeFileSync(colors, await renderColors());
  console.log(COLORS_XML);
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  main().catch((error) => {
    console.error(error);
    process.exit(1);
  });
}
