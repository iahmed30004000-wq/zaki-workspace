/**
 * Cleans the four corners of the logo (`public/brand/logo/zaki-team-512.webp`).
 *
 *   node scripts/clean-logo-corners.mjs
 *
 * The picture the owner supplied is a full square, but it still carries the faint light 1-pixel outline of a
 * rounded square (radius 116 px of 512, the shape of the original app tile) a little inside each corner, and
 * the field outside that outline is a different, flat blue. Rounded again by an icon mask (the 22% corners of
 * the logo in the app, the circle of an Android mask) the outline shows as a pale arc.
 *
 * Everything OUTSIDE the arc (and the arc itself, with a margin) is repainted with the colour of the field just
 * inside it, carried outwards along the ray from the arc's centre: the corners become the plain continuation
 * of the gradient. The dolphin, the plane and the rest of the picture are not touched (nothing within
 * RADIUS - MARGIN of a corner's arc centre is read or written except the corner squares themselves).
 *
 * Running it again changes nothing visible: the outline is already gone.
 */
import { writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import sharp from "sharp";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
export const LOGO = join(ROOT, "public/brand/logo/zaki-team-512.webp");

/** The radius of the outline, in pixels of the 512 picture (measured on the supplied file: the outline passes (34, 34) on the diagonal). */
export const RADIUS = 116;
/** How far inside the outline the clean field is read, and from where the repainting starts: the outline's own blur is about 8 pixels wide. */
export const MARGIN = 10;

export async function cleanCorners(input) {
  const { data, info } = await sharp(input).removeAlpha().raw().toBuffer({ resolveWithObject: true });
  const { width, height } = info;
  const out = Buffer.from(data);
  const at = (x, y, c) => data[(y * width + x) * 3 + c] ?? 0;
  const bilinear = (fx, fy, c) => {
    const x0 = Math.min(width - 2, Math.max(0, Math.floor(fx)));
    const y0 = Math.min(height - 2, Math.max(0, Math.floor(fy)));
    const tx = fx - x0;
    const ty = fy - y0;
    return at(x0, y0, c) * (1 - tx) * (1 - ty) + at(x0 + 1, y0, c) * tx * (1 - ty) + at(x0, y0 + 1, c) * (1 - tx) * ty + at(x0 + 1, y0 + 1, c) * tx * ty;
  };
  // the four corner squares, each with the centre of its arc: [x range start, y range start, centre x, centre y]
  const corners = [
    [0, 0, RADIUS, RADIUS],
    [width - RADIUS, 0, width - RADIUS, RADIUS],
    [0, height - RADIUS, RADIUS, height - RADIUS],
    [width - RADIUS, height - RADIUS, width - RADIUS, height - RADIUS],
  ];
  for (const [x0, y0, cx, cy] of corners) {
    for (let y = y0; y < y0 + RADIUS; y++) {
      for (let x = x0; x < x0 + RADIUS; x++) {
        const dx = x + 0.5 - cx;
        const dy = y + 0.5 - cy;
        const d = Math.hypot(dx, dy);
        if (d <= RADIUS - MARGIN) continue;
        const k = (RADIUS - MARGIN - 1) / d;
        for (let c = 0; c < 3; c++) out[(y * width + x) * 3 + c] = Math.round(bilinear(cx + dx * k - 0.5, cy + dy * k - 0.5, c));
      }
    }
  }
  return sharp(out, { raw: { width, height, channels: 3 } }).webp({ lossless: true }).toBuffer();
}

export async function main() {
  const bytes = await cleanCorners(LOGO);
  writeFileSync(LOGO, bytes);
  console.log(`public/brand/logo/zaki-team-512.webp  ${(bytes.length / 1024).toFixed(1)} KB`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  main().catch((error) => {
    console.error(error);
    process.exit(1);
  });
}
