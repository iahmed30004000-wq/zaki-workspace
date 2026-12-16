import { createHash } from "node:crypto";
import { mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { buildManifest } from "../scripts/make-update-manifest.mjs";

/**
 * `latest.json`: what the apps' own updater reads from the release `flutter-latest` (scripts/make-update-manifest.mjs). It names files by name, hash and size
 * and holds nothing else — no secret, no customer.
 */
function file(name: string, bytes: string): string {
  const dir = mkdtempSync(path.join(tmpdir(), "zk-manifest-"));
  const p = path.join(dir, name);
  writeFileSync(p, bytes);
  return p;
}

describe("the newest-version file of the Flutter apps", () => {
  it("names each file with its real SHA-256 and size, and the build number the phones compare", () => {
    const prod = file("zaki-prod.apk", "prod-bytes");
    const next = file("zaki-next.apk", "next-bytes!");
    const m = buildManifest({ build: 123, name: "5.0.0", tag: "flutter-latest", publishedAt: "2026-12-16T00:00:00.000Z", android: { prod, next } });
    expect(m).toEqual({
      schema: 1,
      build: 123,
      name: "5.0.0",
      tag: "flutter-latest",
      publishedAt: "2026-12-16T00:00:00.000Z",
      android: {
        prod: { file: "zaki-prod.apk", sha256: createHash("sha256").update("prod-bytes").digest("hex"), size: 10 },
        next: { file: "zaki-next.apk", sha256: createHash("sha256").update("next-bytes!").digest("hex"), size: 11 },
      },
    });
  });

  it("can carry the Windows installer too", () => {
    const exe = file("zaki-setup.exe", "MZ-installer");
    const m = buildManifest({ build: 7, name: "5.0.1", tag: "flutter-latest", windows: exe });
    expect(m.windows).toMatchObject({ file: "zaki-setup.exe", size: 12 });
  });

  it("refuses what no updater could use: a bad build number, a bad name, a tag with a slash, or no file at all", () => {
    const prod = file("zaki-prod.apk", "x");
    expect(() => buildManifest({ build: 0, name: "5.0.0", tag: "t", android: { prod } })).toThrow();
    expect(() => buildManifest({ build: 1.5, name: "5.0.0", tag: "t", android: { prod } })).toThrow();
    expect(() => buildManifest({ build: 1, name: "five", tag: "t", android: { prod } })).toThrow();
    expect(() => buildManifest({ build: 1, name: "5.0.0", tag: "a/b", android: { prod } })).toThrow();
    expect(() => buildManifest({ build: 1, name: "5.0.0", tag: "t" })).toThrow();
  });
});
