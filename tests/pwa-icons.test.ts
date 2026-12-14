import { existsSync, readFileSync, statSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import type { IconSpec } from "../scripts/make-icons.mjs";

/**
 * `sharp` (a dev dependency: Apache-2.0, its libvips binaries LGPL-3.0-or-later - public/brand/CREDITS.md, "Tooling")
 * draws and reads the icons through a native binary.
 * ⚠️ Where that binary cannot be loaded (an install without the optional platform package, node_modules copied from
 *    another operating system) importing sharp throws, and this whole file failed with it.
 * 🔧 The icon checks are skipped there instead - and only there: on CI the first test below fails when sharp does
 *    not load, so a broken install cannot quietly switch them off. scripts/make-icons.mjs imports sharp itself, so
 *    it is loaded only once sharp has loaded (and a mistake in the script still fails the file).
 */
const sharp = await import("sharp").then(
  (module) => module.default,
  () => null,
);
const script = sharp ? await import("../scripts/make-icons.mjs") : null;
const OUTPUTS: readonly IconSpec[] = script?.OUTPUTS ?? [];

const ROOT = path.resolve(__dirname, "..");
const RES = "flutter_app/android/app/src/main/res";
const DENSITIES = ["mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi"] as const;
const file = (spec: IconSpec) => path.join(ROOT, spec.file);
const read = (relative: string) => readFileSync(path.join(ROOT, relative), "utf8");
const spec = (name: string): IconSpec => {
  const found = OUTPUTS.find((o) => o.file.endsWith(name));
  if (!found) throw new Error(`no icon ${name} in scripts/make-icons.mjs`);
  return found;
};
const ofKind = (...kinds: IconSpec["kind"][]) => OUTPUTS.filter((o) => kinds.includes(o.kind)).map((o) => [o.file, o] as const);

interface Raster {
  data: Buffer;
  width: number;
  height: number;
}

/** RGBA pixels, whatever the file had (an opaque PNG gets an alpha of 255). */
async function raster(input: string | Buffer): Promise<Raster> {
  const { data, info } = await sharp!(input).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  return { data, width: info.width, height: info.height };
}

const channel = (img: Raster, x: number, y: number, c: number): number => img.data[(y * img.width + x) * 4 + c] ?? 0;

function rgb(hex: string): [number, number, number] {
  const n = parseInt(hex.replace("#", ""), 16);
  return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
}

/** The pixels that are part of the drawing (the white dolphin and plane, not the blue field), with their farthest distance from the centre. */
function drawing(img: Raster): { count: number; farthest: number } {
  const cx = (img.width - 1) / 2;
  const cy = (img.height - 1) / 2;
  let count = 0;
  let farthest = 0;
  for (let y = 0; y < img.height; y++) {
    for (let x = 0; x < img.width; x++) {
      if (channel(img, x, y, 0) < script!.DRAWING_RED) continue;
      count++;
      farthest = Math.max(farthest, Math.hypot(x - cx, y - cy));
    }
  }
  return { count, farthest };
}

const transparentPixels = (img: Raster): number => {
  let n = 0;
  for (let i = 3; i < img.data.length; i += 4) if ((img.data[i] ?? 255) < 255) n++;
  return n;
};

/** The owner's approved logo resized to [size] by this test (not by the script): what a picture cut from it must be. */
async function approvedAt(size: number): Promise<Raster> {
  return raster(await sharp!(path.join(ROOT, script!.SOURCE)).removeAlpha().resize(size, size, { kernel: "lanczos3" }).png().toBuffer());
}

/** The mean difference per colour channel between [want] and the square of the same size at [x0, y0] of [img]. */
function meanDiff(want: Raster, img: Raster, x0 = 0, y0 = 0): number {
  let total = 0;
  for (let y = 0; y < want.height; y++) for (let x = 0; x < want.width; x++) for (let c = 0; c < 3; c++) total += Math.abs(channel(want, x, y, c) - channel(img, x0 + x, y0 + y, c));
  return total / (want.width * want.height * 3);
}

/** How far the approved logo's drawing reaches from its centre, as a fraction of its size, measured by this test. */
async function approvedReach(): Promise<number> {
  const img = await raster(path.join(ROOT, script!.SOURCE));
  return drawing(img).farthest / img.width;
}

/**
 * The checks of a picture where the system cuts the icon to a shape: the approved logo set smaller, exactly in the middle, so its whole
 * drawing stays inside [zone] of the size (and fills most of it), on a field that is nothing but the logo's own edge pixels repeated.
 */
async function expectFitted(o: IconSpec, zone: number) {
  const img = await raster(file(o));
  const { side, margin } = script!.innerSquare(o.size, zone, await approvedReach());
  expect(side, "the logo is set smaller, never larger").toBeLessThanOrEqual(o.size);
  expect(margin * 2 + side).toBe(o.size);
  // the middle square IS the approved logo at that size: not redrawn, not recoloured
  expect(meanDiff(await approvedAt(side), img, margin, margin), "the middle is the approved logo").toBeLessThan(0.5);
  // and everything around it is the nearest edge pixel of that square, exactly: no colour is added
  const clamp = (v: number) => Math.min(margin + side - 1, Math.max(margin, v));
  let added = 0;
  for (let y = 0; y < o.size; y++) {
    for (let x = 0; x < o.size; x++) {
      if (x >= margin && x < margin + side && y >= margin && y < margin + side) continue;
      for (const c of [0, 1, 2]) if (channel(img, x, y, c) !== channel(img, clamp(x), clamp(y), c)) added++;
    }
  }
  expect(added, "pixels of the field that are not the logo's own edge").toBe(0);
  const { count, farthest } = drawing(img);
  expect(count).toBeGreaterThan(o.size * o.size * 0.04); // the mark is really there
  expect(farthest, "nothing a round mask would cut off").toBeLessThanOrEqual(zone * o.size);
  expect(farthest, "and it is not a speck in the middle").toBeGreaterThanOrEqual(zone * o.size * 0.9);
}

it.runIf(process.env["CI"])("on CI sharp loads, so the icon checks below really run", () => {
  expect(sharp, "sharp could not be loaded: the icon checks would be skipped").not.toBeNull();
});

describe.skipIf(!sharp)("the logo of «Zaki Team» and the icons cut from it (scripts/make-icons.mjs)", () => {
  it("the source is the owner's approved logo: a 1024x1024 PNG, a full opaque square", async () => {
    expect(script!.SOURCE).toBe("docs/brand/zaki-team-logo-1024.png");
    const meta = await sharp!(path.join(ROOT, script!.SOURCE)).metadata();
    expect(meta.format).toBe("png");
    expect(meta.width).toBe(1024);
    expect(meta.height).toBe(1024);
    expect(transparentPixels(await raster(path.join(ROOT, script!.SOURCE)))).toBe(0);
  });

  it("the logo the site draws is cut from it: a 512x512 lossless WebP (pixel for pixel the approved picture at that size)", async () => {
    expect(script!.LOGO).toBe("public/brand/logo/zaki-team-512.webp");
    expect(spec("zaki-team-512.webp").kind).toBe("logo");
    const bytes = readFileSync(path.join(ROOT, script!.LOGO));
    expect(bytes.subarray(0, 4).toString("latin1")).toBe("RIFF");
    expect(bytes.subarray(8, 16).toString("latin1"), "a lossless WebP (VP8L), not a lossy one").toBe("WEBPVP8L");
    const img = await raster(bytes);
    expect([img.width, img.height]).toEqual([512, 512]);
    expect(transparentPixels(img)).toBe(0);
  });

  it("the corners carry no outline: the pale arc of a rounded tile (radius 116 of 512) the first picture had is not in the approved one", async () => {
    const img = await raster(path.join(ROOT, script!.LOGO));
    const R = 116;
    const centres: [number, number][] = [[R, R], [512 - R, R], [R, 512 - R], [512 - R, 512 - R]];
    let worst = 0;
    for (const [cx, cy] of centres) {
      const sx = cx < 256 ? -1 : 1;
      const sy = cy < 256 ? -1 : 1;
      for (let deg = 3; deg < 90; deg += 3) {
        const a = (deg * Math.PI) / 180;
        const at = (d: number, c: number) => channel(img, Math.min(511, Math.max(0, Math.round(cx + sx * Math.cos(a) * d))), Math.min(511, Math.max(0, Math.round(cy + sy * Math.sin(a) * d))), c);
        // the pixel ON the arc against the pixels a few steps outside and inside it: a clean field changes slowly, an outline jumps
        for (const c of [0, 1, 2]) worst = Math.max(worst, Math.abs(at(R, c) - at(R + 8, c)), Math.abs(at(R, c) - at(R - 8, c)));
      }
    }
    expect(worst, "the largest jump across the old outline").toBeLessThan(14);
  });

  it("the script writes the site's logo, the web icons, the favicon, the Apple icon, the Flutter app's launcher icons (both kinds), its launch screen logo and the logo inside it", () => {
    expect(OUTPUTS.map((o) => `${o.file}:${o.size}:${o.kind}`).sort()).toEqual(
      [
        "public/brand/logo/zaki-team-512.webp:512:logo",
        "public/icons/icon-192.png:192:any",
        "public/icons/icon-512.png:512:any",
        "public/icons/icon-maskable-512.png:512:maskable",
        "src/app/apple-icon.png:180:apple",
        "src/app/icon.png:512:any",
        `${RES}/mipmap-mdpi/ic_launcher.png:48:launcher`,
        `${RES}/mipmap-hdpi/ic_launcher.png:72:launcher`,
        `${RES}/mipmap-xhdpi/ic_launcher.png:96:launcher`,
        `${RES}/mipmap-xxhdpi/ic_launcher.png:144:launcher`,
        `${RES}/mipmap-xxxhdpi/ic_launcher.png:192:launcher`,
        `${RES}/mipmap-mdpi/ic_launcher_foreground.png:108:adaptive`,
        `${RES}/mipmap-hdpi/ic_launcher_foreground.png:162:adaptive`,
        `${RES}/mipmap-xhdpi/ic_launcher_foreground.png:216:adaptive`,
        `${RES}/mipmap-xxhdpi/ic_launcher_foreground.png:324:adaptive`,
        `${RES}/mipmap-xxxhdpi/ic_launcher_foreground.png:432:adaptive`,
        `${RES}/drawable-mdpi/splash_logo.png:112:splash`,
        `${RES}/drawable-hdpi/splash_logo.png:168:splash`,
        `${RES}/drawable-xhdpi/splash_logo.png:224:splash`,
        `${RES}/drawable-xxhdpi/splash_logo.png:336:splash`,
        `${RES}/drawable-xxxhdpi/splash_logo.png:448:splash`,
        "flutter_app/assets/brand/logo-192.png:192:any",
      ].sort(),
    );
    expect(script!.BACKGROUND).toMatch(/^#[0-9A-Fa-f]{6}$/);
  });

  it("the old drawn «Z» favicon is gone: Next serves src/app/icon.png, and nothing links icon.svg any more", () => {
    expect(existsSync(path.join(ROOT, "src/app/icon.svg"))).toBe(false);
    expect(existsSync(path.join(ROOT, "src/app/icon.png"))).toBe(true);
  });

  // ⚠️ The approved picture has a fine grain (about one level of noise in its flat blue), which a lossless file keeps: the 512 icons weigh
  //    about 220 KB where the first picture's weighed 84 KB. 🔧 They are fetched once and kept by the browser; nothing lossy is used, so not
  //    a pixel of the owner's logo changes. A file past 256 KB still fails here.
  it.each(OUTPUTS.map((o) => [o.file, o] as const))("%s is an opaque picture of exactly the declared size, small enough to ship (under 256 KB)", async (_name, o) => {
    const meta = await sharp!(file(o)).metadata();
    expect(meta.format).toBe(o.kind === "logo" ? "webp" : "png");
    expect(meta.width).toBe(o.size);
    expect(meta.height).toBe(o.size);
    expect(transparentPixels(await raster(file(o)))).toBe(0);
    const { size } = statSync(file(o));
    expect(size).toBeGreaterThan(1000);
    expect(size).toBeLessThan(256 * 1024);
  });

  it.each(ofKind("logo", "any", "launcher"))("%s is the approved logo, only resized: not redrawn, not recoloured", async (_name, o) => {
    expect(meanDiff(await approvedAt(o.size), await raster(file(o)))).toBeLessThan(0.5);
  });

  it("the approved logo's drawing reaches a little past the maskable safe zone (the tip of the tail), which is why the icons a system cuts are fitted", async () => {
    const measured = await script!.markReach();
    expect(measured.width).toBe(1024);
    expect(measured.reach).toBeCloseTo(await approvedReach(), 6);
    expect(measured.reach).toBeGreaterThan(0);
    expect(measured.reach).toBeLessThan(0.5);
  });

  it("the maskable icon is the approved logo set smaller on its own field, its whole drawing inside the safe zone (a circle of 80% of the icon)", async () => {
    await expectFitted(spec("icon-maskable-512.png"), script!.SAFE_ZONE);
  });

  it("the Apple touch icon keeps the mark clear of the corners iOS rounds, in the same way", async () => {
    await expectFitted(spec("apple-icon.png"), script!.SAFE_ZONE);
  });

  it.each(ofKind("adaptive"))("%s (the adaptive launcher icon's layer) keeps the whole dolphin inside the circle of 66dp every launcher shows", async (_name, o) => {
    expect(script!.ADAPTIVE_SAFE_ZONE).toBeCloseTo(33 / 108, 10);
    await expectFitted(o, script!.ADAPTIVE_SAFE_ZONE);
  });

  it.each(ofKind("splash"))("%s (the launch screen's logo) is the approved logo with the site's rounded corners on the default theme's colour", async (_name, o) => {
    const img = await raster(file(o));
    const background = rgb(script!.BACKGROUND);
    const last = o.size - 1;
    for (const [x, y] of [[0, 0], [last, 0], [0, last], [last, last]] as const) {
      expect([0, 1, 2].map((c) => channel(img, x, y, c)), `corner ${x},${y}`).toEqual(background);
    }
    // inside the rounded corners it is the approved logo at that size
    const r = Math.round(o.size * script!.SPLASH_CORNER);
    const want = await approvedAt(o.size);
    let total = 0;
    let n = 0;
    for (let y = r; y < o.size - r; y++) for (let x = r; x < o.size - r; x++) for (const c of [0, 1, 2]) {
      total += Math.abs(channel(want, x, y, c) - channel(img, x, y, c));
      n++;
    }
    expect(total / n).toBeLessThan(0.5);
    expect(script!.SPLASH_CORNER).toBe(0.22);
  });

  it("the Flutter app wears it as its launcher icon on every Android it installs on: the adaptive icon (Android 8 and later) and the plain one, in every density", () => {
    const adaptive = read(`${RES}/mipmap-anydpi-v26/ic_launcher.xml`);
    expect(adaptive).toContain("<adaptive-icon");
    expect(adaptive).toContain('<background android:drawable="@color/ic_launcher_background" />');
    expect(adaptive).toContain('<foreground android:drawable="@mipmap/ic_launcher_foreground" />');
    for (const density of DENSITIES) {
      expect(existsSync(path.join(ROOT, RES, `mipmap-${density}`, "ic_launcher.png")), density).toBe(true);
      expect(existsSync(path.join(ROOT, RES, `mipmap-${density}`, "ic_launcher_foreground.png")), density).toBe(true);
      expect(existsSync(path.join(ROOT, RES, `drawable-${density}`, "splash_logo.png")), density).toBe(true);
    }
    const manifest = read("flutter_app/android/app/src/main/AndroidManifest.xml");
    expect(manifest).toContain('android:icon="@mipmap/ic_launcher"');
    expect(manifest).toContain('android:theme="@style/LaunchTheme"');
  });

  it("its launch screen is the logo on the default theme's colour: before Android 12 the picture, from Android 12 the launcher icon, in a light and a dark phone alike", async () => {
    for (const folder of ["drawable", "drawable-v21"]) {
      const layers = read(`${RES}/${folder}/launch_background.xml`);
      expect(layers, folder).toContain('<item android:drawable="@color/splash_background" />');
      expect(layers, folder).toContain('android:src="@drawable/splash_logo"');
      expect(layers, folder).toContain('android:gravity="center"');
    }
    // values-night would win over values-v31 on a dark phone: both v31 folders say it
    for (const folder of ["values-v31", "values-night-v31"]) {
      const styles = read(`${RES}/${folder}/styles.xml`);
      expect(styles, folder).toMatch(/<style name="LaunchTheme"[^>]*>[\s\S]*<item name="android:windowSplashScreenBackground">@color\/splash_background<\/item>[\s\S]*<\/style>/);
      expect(styles, folder).toContain('<item name="android:windowBackground">@drawable/launch_background</item>');
    }
    expect(read(`${RES}/values-night-v31/styles.xml`)).toContain('parent="@android:style/Theme.Black.NoTitleBar"');
    expect(read(`${RES}/values-v31/styles.xml`)).toContain('parent="@android:style/Theme.Light.NoTitleBar"');
    // the colours are the script's: the launch screen's is the site's installed app's, the icon's is the logo's own blue
    const colors = read(script!.COLORS_XML);
    expect(colors).toBe(await script!.renderColors());
    expect(colors).toContain(`<color name="splash_background">${script!.BACKGROUND}</color>`);
    expect(colors).toContain(`<color name="ic_launcher_background">${await script!.fieldColour()}</color>`);
  });

  it("the Flutter app is named «Zaki Team» (the real build; the experimental one adds «تجريبي» after it)", () => {
    const gradle = read("flutter_app/android/app/build.gradle.kts");
    expect(gradle).toContain('resValue("string", "app_name", "Zaki Team")');
    expect(gradle).toContain('"Zaki Team — تجريبي"');
  });

  it.each(OUTPUTS.map((o) => [o.file, o] as const))("%s is exactly what the script produces now (nobody changed the logo without running it)", async (_name, o) => {
    const committed = await raster(file(o));
    const fresh = await raster(await script!.renderIcon(o));
    expect(fresh.width).toBe(committed.width);
    expect(fresh.height).toBe(committed.height);
    let total = 0;
    for (let i = 0; i < committed.data.length; i++) total += Math.abs((committed.data[i] ?? 0) - (fresh.data[i] ?? 0));
    // a tolerance, not equality: the resampler may differ by a hair between platforms
    expect(total / committed.data.length).toBeLessThan(1.5);
  });
});
