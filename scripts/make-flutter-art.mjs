/**
 * Cuts the site's own pictures for the Flutter app (flutter_app/), which cannot draw an SVG file itself.
 *
 *   node scripts/make-flutter-art.mjs
 *
 * It needs `sharp` (a dev dependency) and writes files that are COMMITTED: the build does not run this script. A picture is never redrawn or
 * recoloured here, only rasterised at its own proportions:
 *
 *   flutter_app/assets/brand/dusk.png   1600x800   the dusk scene behind «المهمّة الجاية» on «اليوم» (public/brand/hero/workspace-dusk.svg, the
 *                                                  project's own drawing; the site shows it on «ليل» and «نهار», and so does the app)
 *
 * If you change a source picture, run this again and commit the result: tests/flutter-art.test.ts draws every file afresh and fails when the
 * committed one differs.
 */
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import sharp from "sharp";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");

/** The pictures, where each comes from and where it goes. The width and height keep the source's own proportions (its viewBox). */
export const ART = [{ source: "public/brand/hero/workspace-dusk.svg", file: "flutter_app/assets/brand/dusk.png", width: 1600, height: 800 }];

/** One picture as opaque PNG bytes. The SVG is read at the density that draws its viewBox at exactly `width` (an SVG is 72 dpi at its own size). */
export async function renderArt({ source, width, height }) {
  const { width: own } = await sharp(join(ROOT, source)).metadata();
  if (!own) throw new Error(`${source}: no width`);
  return sharp(join(ROOT, source), { density: (72 * width) / own })
    .resize(width, height, { fit: "fill" })
    .removeAlpha()
    .png({ compressionLevel: 9, adaptiveFiltering: true })
    .toBuffer();
}

export async function main() {
  for (const spec of ART) {
    const bytes = await renderArt(spec);
    const target = join(ROOT, spec.file);
    mkdirSync(dirname(target), { recursive: true });
    writeFileSync(target, bytes);
    console.log(`${spec.file}  ${spec.width}x${spec.height}  ${(bytes.length / 1024).toFixed(1)} KB`);
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  main().catch((error) => {
    console.error(error);
    process.exit(1);
  });
}
