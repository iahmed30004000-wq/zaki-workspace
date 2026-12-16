import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { busy, ringback } from "../scripts/make-call-tones.mjs";

/** The two tones the caller hears are made by a script from plain sine waves: the files in the app are exactly its output (nothing third-party, nothing to credit). */
describe("the caller's tones", () => {
  it("the files in the app are what the script makes", () => {
    expect(readFileSync("flutter_app/assets/sounds/ringback.wav").equals(ringback())).toBe(true);
    expect(readFileSync("flutter_app/assets/sounds/busy.wav").equals(busy())).toBe(true);
  });
  it("they are valid mono 16-bit WAV, a few seconds long", () => {
    for (const b of [ringback(), busy()]) {
      expect(b.toString("ascii", 0, 4)).toBe("RIFF");
      expect(b.toString("ascii", 8, 12)).toBe("WAVE");
      expect(b.readUInt16LE(22)).toBe(1);
      expect(b.readUInt16LE(34)).toBe(16);
      const seconds = b.readUInt32LE(40) / (b.readUInt32LE(24) * 2);
      expect(seconds).toBeGreaterThan(3);
      expect(seconds).toBeLessThan(6);
    }
  });
  it("the app bundles them", () => {
    const pubspec = readFileSync("flutter_app/pubspec.yaml", "utf8");
    expect(pubspec).toContain("assets/sounds/ringback.wav");
    expect(pubspec).toContain("assets/sounds/busy.wav");
  });
});
