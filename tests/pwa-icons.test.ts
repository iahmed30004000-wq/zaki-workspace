import { createHash } from "node:crypto";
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

/**
 * How far the centre of pixel [x, y] lies outside a square of [size] whose corners are rounded at [radius] (negative: inside), as the script
 * draws the launch screen's logo.
 */
function outsideRounded(x: number, y: number, size: number, radius: number): number {
  const px = x + 0.5;
  const py = y + 0.5;
  const inCornerX = px < radius || px > size - radius;
  const inCornerY = py < radius || py > size - radius;
  if (inCornerX && inCornerY) {
    const cx = Math.min(Math.max(px, radius), size - radius);
    const cy = Math.min(Math.max(py, radius), size - radius);
    return Math.hypot(px - cx, py - cy) - radius;
  }
  return -Math.min(px, py, size - px, size - py);
}

/**
 * An Android XML file as Android reads it: a comment says nothing (Flutter's template ships the logo's layer commented out), and the file is
 * well formed — every tag closed in order, one root — or the build would stop. The text without its comments.
 */
function xml(relative: string): string {
  const body = read(relative).replace(/<!--[\s\S]*?-->/g, "").replace(/^\s*<\?xml[^>]*\?>/, "");
  const tag = /<(\/?)([A-Za-z_][\w:.-]*)(?:\s+[\w:.-]+\s*=\s*(?:"[^"<]*"|'[^'<]*'))*\s*(\/?)>/y;
  const open: string[] = [];
  let roots = 0;
  for (let i = body.indexOf("<"); i !== -1; i = body.indexOf("<", i)) {
    tag.lastIndex = i;
    const m = tag.exec(body);
    expect(m, `${relative}: a tag that does not close at ${body.slice(i, i + 40)}`).not.toBeNull();
    const [whole, closing, name, selfClosing] = m!;
    if (closing) expect(open.pop(), `${relative}: </${name}> closes the tag opened last`).toBe(name);
    else {
      if (open.length === 0) roots++;
      if (!selfClosing) open.push(name!);
    }
    i += whole.length;
  }
  expect(open, `${relative}: every tag is closed`).toEqual([]);
  expect(roots, `${relative}: one root element`).toBe(1);
  return body;
}

/** The owner's approved logo resized to [size] by this test (not by the script): what a picture cut from it must be. */
async function approvedAt(size: number): Promise<Raster> {
  return raster(await sharp!(path.join(ROOT, script!.SOURCE)).removeAlpha().resize(size, size, { kernel: "lanczos3" }).png().toBuffer());
}

/**
 * How [img] differs from [want], colour channel by colour channel, over the square of [want]'s size at [x0, y0] (or only over the pixels
 * [only] keeps): the mean, the largest difference, and the share of channels more than 2 levels off.
 */
function diff(want: Raster, img: Raster, x0 = 0, y0 = 0, only: (x: number, y: number) => boolean = () => true): { mean: number; max: number; off: number } {
  let total = 0;
  let max = 0;
  let off = 0;
  let n = 0;
  for (let y = 0; y < want.height; y++) {
    for (let x = 0; x < want.width; x++) {
      if (!only(x, y)) continue;
      for (let c = 0; c < 3; c++) {
        const d = Math.abs(channel(want, x, y, c) - channel(img, x0 + x, y0 + y, c));
        total += d;
        max = Math.max(max, d);
        if (d > 2) off++;
        n++;
      }
    }
  }
  return { mean: total / n, max, off: off / n };
}

/**
 * [img] (at [x0, y0]) IS [want]: on the machine that wrote it the difference is 0, and a resampler of another platform may move a pixel by a
 * hair. A mean alone let a visible spot through (a red square of 26 x 26 on the 512 icon kept the mean under 0.5): no channel may be more than
 * 8 levels off, and not one in a thousand more than 2.
 */
function expectSame(want: Raster, img: Raster, what: string, x0 = 0, y0 = 0, only?: (x: number, y: number) => boolean) {
  const d = diff(want, img, x0, y0, only);
  expect(d.mean, `${what}: the mean difference`).toBeLessThan(0.5);
  expect(d.max, `${what}: no pixel painted over (the largest difference)`).toBeLessThanOrEqual(8);
  expect(d.off, `${what}: the share of channels more than 2 levels off`).toBeLessThanOrEqual(0.001);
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
  expectSame(await approvedAt(side), img, "the middle is the approved logo", margin, margin);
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
  // and a pixel to spare, which a resized edge may take (a smaller logo once came out 0.17 of a pixel past the adaptive circle)
  expect(farthest, "half a pixel inside the circle at least").toBeLessThanOrEqual(zone * o.size - 0.5);
  // not a speck in the middle: it reaches 90% of the zone, or of its own reach when the logo stays inside the zone whole (a smaller logo is
  // not set smaller still)
  expect(farthest, "and it is not a speck in the middle").toBeGreaterThanOrEqual(0.9 * Math.min(zone, await approvedReach()) * o.size);
}

it.runIf(process.env["CI"])("on CI sharp loads, so the icon checks below really run", () => {
  expect(sharp, "sharp could not be loaded: the icon checks would be skipped").not.toBeNull();
});

describe.skipIf(!sharp)("the logo of «Zaki Team» and the icons cut from it (scripts/make-icons.mjs)", () => {
  it("the source is the owner's approved logo: a 1024x1024 PNG, a full opaque square, byte for byte the one he approved", async () => {
    expect(script!.SOURCE).toBe("docs/brand/zaki-team-logo-1024.png");
    // the picture of the branch assets/zaki-team-logo (git object 90673cc4): a new logo is a new line here, made on purpose and reviewed, never
    // the old picture changed where it lies
    expect(createHash("sha256").update(readFileSync(path.join(ROOT, script!.SOURCE))).digest("hex")).toBe("9fef77a923cf571f157ac80bf60ef4e075cf6164e805217fb58e2be72e376237");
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
    // VP8L is also what a near-lossless WebP writes: its pixels are the 512 icon's, every one (both files are in git, so this holds anywhere)
    expect(img.data.equals((await raster(path.join(ROOT, "public/icons/icon-512.png"))).data), "the same pixels as public/icons/icon-512.png").toBe(true);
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
    expectSame(await approvedAt(o.size), await raster(file(o)), o.file);
  });

  it("the approved logo's drawing reaches a little past the maskable safe zone (the tip of the tail), which is why the icons a system cuts are fitted", async () => {
    const measured = await script!.markReach();
    expect(measured.width).toBe(1024);
    expect(measured.reach).toBeCloseTo(await approvedReach(), 6);
    expect(measured.reach).toBeGreaterThan(0);
    expect(measured.reach).toBeLessThan(0.5);
  });

  it("the maskable icon is the approved logo set smaller on its own field, its whole drawing inside the safe zone (a circle of 80% of the icon)", async () => {
    // the zone is the maskable rule's, not whatever the script says: a larger one would let the tail out again with every check green
    expect(script!.SAFE_ZONE).toBe(0.4);
    await expectFitted(spec("icon-maskable-512.png"), script!.SAFE_ZONE);
  });

  // ⚠️ iOS only rounds an icon's corners, and they never reach the dolphin (its tail stops 0.42 of the size from the centre; iOS shows all
  //    within 0.5): the iPhone's icon is fitted only because this test held it to the same circle before the approved logo, so it shows the logo
  //    about 5% smaller than it could. 🔧 The owner's word: «apple» takes the whole logo in scripts/make-icons.mjs and this test drops the circle.
  it("the Apple touch icon is fitted in the same way, inside the same circle", async () => {
    await expectFitted(spec("apple-icon.png"), script!.SAFE_ZONE);
  });

  it.each(ofKind("adaptive"))("%s (the adaptive launcher icon's layer) keeps the whole dolphin inside the circle of 66dp every launcher shows", async (_name, o) => {
    expect(script!.ADAPTIVE_SAFE_ZONE).toBeCloseTo(33 / 108, 10);
    await expectFitted(o, script!.ADAPTIVE_SAFE_ZONE);
  });

  it.each(ofKind("splash"))("%s (the launch screen's logo) is the approved logo with the site's rounded corners on the default theme's colour", async (_name, o) => {
    expect(script!.SPLASH_CORNER).toBe(0.22);
    const img = await raster(file(o));
    const background = rgb(script!.BACKGROUND);
    const radius = Math.round(o.size * script!.SPLASH_CORNER); // as the script draws it, in whole pixels
    // every pixel a whole pixel outside the rounded square is the background, exactly; every pixel a whole pixel inside it is the logo (the
    // pixels on the edge are its smoothing): a logo cut to a circle, or with square corners, fails here
    let notBackground = 0;
    for (let y = 0; y < o.size; y++) {
      for (let x = 0; x < o.size; x++) {
        if (outsideRounded(x, y, o.size, radius) < 1) continue;
        if ([0, 1, 2].some((c) => channel(img, x, y, c) !== background[c])) notBackground++;
      }
    }
    expect(notBackground, "pixels outside the rounded square that are not the background").toBe(0);
    expectSame(await approvedAt(o.size), img, "inside the rounded square", 0, 0, (x, y) => outsideRounded(x, y, o.size, radius) <= -1);
  });

  it("the Flutter app wears it as its launcher icon on every Android it installs on: the adaptive icon (Android 8 and later) and the plain one, in every density", () => {
    const adaptive = xml(`${RES}/mipmap-anydpi-v26/ic_launcher.xml`);
    expect(adaptive).toContain("<adaptive-icon");
    expect(adaptive).toContain('<background android:drawable="@color/ic_launcher_background" />');
    expect(adaptive).toContain('<foreground android:drawable="@mipmap/ic_launcher_foreground" />');
    for (const density of DENSITIES) {
      expect(existsSync(path.join(ROOT, RES, `mipmap-${density}`, "ic_launcher.png")), density).toBe(true);
      expect(existsSync(path.join(ROOT, RES, `mipmap-${density}`, "ic_launcher_foreground.png")), density).toBe(true);
      expect(existsSync(path.join(ROOT, RES, `drawable-${density}`, "splash_logo.png")), density).toBe(true);
    }
    const manifest = xml("flutter_app/android/app/src/main/AndroidManifest.xml");
    expect(manifest).toContain('android:icon="@mipmap/ic_launcher"');
    expect(manifest).toContain('android:theme="@style/LaunchTheme"');
  });

  it("its launch screen is the logo on the default theme's colour: before Android 12 the picture, from Android 12 the launcher icon, in a light and a dark phone alike", async () => {
    for (const folder of ["drawable", "drawable-v21"]) {
      const layers = xml(`${RES}/${folder}/launch_background.xml`);
      expect(layers, folder).toContain('<item android:drawable="@color/splash_background" />');
      expect(layers, folder).toContain('android:src="@drawable/splash_logo"');
      expect(layers, folder).toContain('android:gravity="center"');
    }
    // values-night would win over values-v31 on a dark phone: both v31 folders say it
    for (const folder of ["values-v31", "values-night-v31"]) {
      const styles = xml(`${RES}/${folder}/styles.xml`);
      expect(styles, folder).toMatch(/<style name="LaunchTheme"[^>]*>[\s\S]*<item name="android:windowSplashScreenBackground">@color\/splash_background<\/item>[\s\S]*<\/style>/);
      expect(styles, folder).toContain('<item name="android:windowBackground">@drawable/launch_background</item>');
    }
    expect(xml(`${RES}/values-night-v31/styles.xml`)).toContain('parent="@android:style/Theme.Black.NoTitleBar"');
    expect(xml(`${RES}/values-v31/styles.xml`)).toContain('parent="@android:style/Theme.Light.NoTitleBar"');
    // the colours are the script's: the launch screen's is the site's installed app's, the icon's is the logo's own blue
    const colors = xml(script!.COLORS_XML);
    expect(read(script!.COLORS_XML)).toBe(await script!.renderColors());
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
    // a hair of tolerance, not equality: the resampler may differ by a hair between platforms, never by a painted spot
    expectSame(fresh, committed, "the committed file against a fresh render");
  });
});
