import { existsSync, readFileSync, statSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import type { ArtSpec } from "../scripts/make-flutter-art.mjs";

/**
 * The pictures of the Flutter app cut from the site's own files (scripts/make-flutter-art.mjs). The app cannot draw an SVG, so each is a committed
 * PNG; these checks fail while a committed one differs from what the script draws now (somebody changed the site's picture without running it), and
 * while the app does not declare it.
 *
 * `sharp` is loaded as in tests/pwa-icons.test.ts: where its native binary cannot load the checks are skipped, and only there — on CI the first test
 * fails when it does not load.
 */
const sharp = await import("sharp").then(
  (module) => module.default,
  () => null,
);
const script = sharp ? await import("../scripts/make-flutter-art.mjs") : null;
const ART: readonly ArtSpec[] = script?.ART ?? [];

const ROOT = path.resolve(__dirname, "..");

async function rgba(input: string | Buffer): Promise<{ data: Buffer; width: number; height: number }> {
  const { data, info } = await sharp!(input).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  return { data, width: info.width, height: info.height };
}

it.runIf(process.env["CI"])("on CI sharp loads, so the checks of the app's pictures really run", () => {
  expect(sharp, "sharp could not be loaded: the checks would be skipped").not.toBeNull();
});

describe.skipIf(!sharp)("the Flutter app's pictures are the site's own (scripts/make-flutter-art.mjs)", () => {
  it("the dusk scene of «المهمّة الجاية» is one of them, from the site's own drawing", () => {
    expect(ART.map((a) => `${a.source} -> ${a.file}`)).toContain("public/brand/hero/workspace-dusk.svg -> flutter_app/assets/brand/dusk.png");
  });

  it.each(ART.map((a) => [a.file, a] as const))("%s is an opaque PNG of the declared size, at its source's own proportions, small enough to ship", async (_name, a) => {
    const file = path.join(ROOT, a.file);
    const meta = await sharp!(file).metadata();
    expect(meta.format).toBe("png");
    expect([meta.width, meta.height]).toEqual([a.width, a.height]);
    expect(meta.hasAlpha).toBe(false);
    const viewBox = /viewBox="0 0 (\d+(?:\.\d+)?) (\d+(?:\.\d+)?)"/.exec(readFileSync(path.join(ROOT, a.source), "utf8"));
    expect(viewBox, `${a.source} has a viewBox`).not.toBeNull();
    expect(a.width / a.height).toBeCloseTo(Number(viewBox![1]) / Number(viewBox![2]), 6);
    expect(statSync(file).size).toBeLessThan(96 * 1024);
  });

  it.each(ART.map((a) => [a.file, a] as const))("%s is exactly what the script draws now (nobody changed the site's picture without running it)", async (_name, a) => {
    const committed = await rgba(path.join(ROOT, a.file));
    const fresh = await rgba(await script!.renderArt(a));
    expect([fresh.width, fresh.height]).toEqual([committed.width, committed.height]);
    let total = 0;
    for (let i = 0; i < committed.data.length; i++) total += Math.abs((committed.data[i] ?? 0) - (fresh.data[i] ?? 0));
    // a tolerance, not equality: the SVG renderer may differ by a hair between platforms
    expect(total / committed.data.length).toBeLessThan(1.5);
  });

  it.each(ART.map((a) => [a.file, a] as const))("%s is declared in the app's pubspec.yaml and credited in public/brand/CREDITS.md", (_name, a) => {
    const inApp = a.file.replace(/^flutter_app\//, "");
    expect(readFileSync(path.join(ROOT, "flutter_app/pubspec.yaml"), "utf8")).toContain(`- ${inApp}`);
    expect(readFileSync(path.join(ROOT, "public/brand/CREDITS.md"), "utf8")).toContain(`\`${a.file}\``);
    expect(existsSync(path.join(ROOT, a.source))).toBe(true);
  });
});
