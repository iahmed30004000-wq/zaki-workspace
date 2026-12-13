/**
 * Draws the app icons from the logo of «Zaki Team»: `public/brand/logo/zaki-team-512.webp`, a 512x512 full square.
 *
 *   node scripts/make-icons.mjs
 *
 * It needs `sharp` (a dev dependency) and writes files that are COMMITTED: the build does not run this
 * script, so nothing is drawn on the production server. The logo is the owner's picture and is never
 * redrawn or recoloured here, only resized: every icon below is that square at its size.
 *
 *   public/icons/icon-192.png           192x192  purpose "any"        the web app manifest
 *   public/icons/icon-512.png           512x512  purpose "any"
 *   public/icons/icon-maskable-512.png  512x512  purpose "maskable"   the system cuts the shape
 *   src/app/apple-icon.png              180x180  the iPhone home screen (iOS rounds the corners)
 *   src/app/icon.png                    512x512  the favicon of the tab (Next links it)
 *   flutter_app/.../mipmap-*\/ic_launcher.png      the launcher icon of the Flutter app, five densities
 *   flutter_app/assets/brand/logo-192.png 192x192  the logo inside the Flutter app (its sign-in door draws it at 56)
 *
 * "Maskable": Android may cut an icon to a circle, a squircle or a rounded square. Everything that matters
 * must lie inside the SAFE ZONE, a circle of 80% of the icon's width in the middle (radius 40% of the size).
 * The logo already keeps its drawing (the dolphin and the plane) inside that circle on a background that runs
 * to the edges, so the maskable icon is the logo itself: `markReach()` measures it, and the script REFUSES
 * to write when a new logo's drawing leaves the circle (then the logo must be shrunk into a larger field,
 * which is a design decision, not something to do silently).
 *
 * If you change the logo, run this again and commit the PNGs: tests/pwa-icons.test.ts draws them afresh and
 * fails when the committed files differ.
 */
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import sharp from "sharp";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
export const LOGO = "public/brand/logo/zaki-team-512.webp";

/** The default theme's surface colour («ليل»: src/lib/themes/palettes.ts, `night`.surface): the splash screen and the title bar of the installed app. */
export const BACKGROUND = "#050F1F";

/** The maskable safe zone: a circle of this radius, as a fraction of the icon size, around the centre. */
export const SAFE_ZONE = 0.4;

/** A pixel belongs to the drawing (white) from this red value: the blue background never gets there (its red stays under 60). */
export const DRAWING_RED = 170;

const ANDROID_RES = "flutter_app/android/app/src/main/res";

/** The icons, where they go and what shape each is. */
export const OUTPUTS = [
  { file: "public/icons/icon-192.png", size: 192, kind: "any" },
  { file: "public/icons/icon-512.png", size: 512, kind: "any" },
  { file: "public/icons/icon-maskable-512.png", size: 512, kind: "maskable" },
  { file: "src/app/apple-icon.png", size: 180, kind: "apple" },
  { file: "src/app/icon.png", size: 512, kind: "any" },
  { file: `${ANDROID_RES}/mipmap-mdpi/ic_launcher.png`, size: 48, kind: "launcher" },
  { file: `${ANDROID_RES}/mipmap-hdpi/ic_launcher.png`, size: 72, kind: "launcher" },
  { file: `${ANDROID_RES}/mipmap-xhdpi/ic_launcher.png`, size: 96, kind: "launcher" },
  { file: `${ANDROID_RES}/mipmap-xxhdpi/ic_launcher.png`, size: 144, kind: "launcher" },
  { file: `${ANDROID_RES}/mipmap-xxxhdpi/ic_launcher.png`, size: 192, kind: "launcher" },
  { file: "flutter_app/assets/brand/logo-192.png", size: 192, kind: "any" },
];

/** The logo as raw RGB at its own size, with the farthest distance of its drawing from the centre (a fraction of the size). */
export async function markReach() {
  const { data, info } = await sharp(join(ROOT, LOGO)).removeAlpha().raw().toBuffer({ resolveWithObject: true });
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

/** One icon, as PNG bytes: the logo at that size, opaque, no transparency anywhere. */
export async function renderIcon({ size, kind }) {
  if (kind === "maskable") {
    const { reach } = await markReach();
    if (reach > SAFE_ZONE) throw new Error(`the drawing of ${LOGO} reaches ${reach.toFixed(3)} of the size from the centre; the maskable safe zone is ${SAFE_ZONE}`);
  }
  return sharp(join(ROOT, LOGO))
    .removeAlpha()
    .resize(size, size, { kernel: "lanczos3" })
    .png({ compressionLevel: 9, adaptiveFiltering: true })
    .toBuffer();
}

export async function main() {
  for (const spec of OUTPUTS) {
    const bytes = await renderIcon(spec);
    const target = join(ROOT, spec.file);
    mkdirSync(dirname(target), { recursive: true });
    writeFileSync(target, bytes);
    console.log(`${spec.file}  ${spec.size}x${spec.size}  ${spec.kind}  ${(bytes.length / 1024).toFixed(1)} KB`);
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  main().catch((error) => {
    console.error(error);
    process.exit(1);
  });
}
