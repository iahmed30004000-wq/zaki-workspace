import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { DK_TOKENS } from "@/lib/chat/v2/desktop/motion.desktop";
import { DK_DEFAULT_LEVEL, dkLevelOf } from "@/lib/chat/v2/desktop/motion-level";
import { cleanDevicePrefs } from "@/lib/device-prefs";
import { bootScript } from "@/lib/themes/boot";

/** Area 0 of the computer's movements, part 2: one set of named timings, and three levels. */
const read = (p: string) => readFileSync(path.resolve(__dirname, "..", p), "utf8").replace(/\r\n/g, "\n");
const css = read("src/app/desktop.css");
const bare = (curve: string) => curve.replace(/\s+/g, "").replace(/(?<![\d])0\./g, ".");
const cssVar = (name: string) => new RegExp(`--dk-${name}: (\\d+)ms ([^;]+);`).exec(css);

describe("the motion tokens", () => {
  it("are the reference's numbers, the same in the code and in the stylesheet", () => {
    const pairs: Array<[string, { ms: number; curve: string }]> = [
      ["slide", DK_TOKENS.slide],
      ["layer", DK_TOKENS.layer],
      ["overshoot", DK_TOKENS.overshoot],
      ["menu-in", DK_TOKENS.menuIn],
      ["menu-out", DK_TOKENS.menuOut],
      ["fade", DK_TOKENS.fade],
      ["zoomfade", DK_TOKENS.zoomFade],
      ["hover", DK_TOKENS.hover],
      ["row", DK_TOKENS.row],
      ["load", DK_TOKENS.load],
      ["ripple", DK_TOKENS.ripple],
      ["expand", DK_TOKENS.expand],
    ];
    for (const [name, token] of pairs) {
      const found = cssVar(name);
      expect(found, name).toBeTruthy();
      expect(Number(found![1]), name).toBe(token.ms);
      expect(bare(found![2]!), name).toBe(bare(token.curve));
    }
    expect([DK_TOKENS.slide.ms, DK_TOKENS.layer.ms, DK_TOKENS.overshoot.ms, DK_TOKENS.menuIn.ms, DK_TOKENS.menuOut.ms, DK_TOKENS.fade.ms, DK_TOKENS.zoomFade.ms]).toEqual([300, 300, 250, 150, 200, 200, 150]);
    expect([DK_TOKENS.hover.ms, DK_TOKENS.row.ms, DK_TOKENS.load.ms, DK_TOKENS.ripple.ms, DK_TOKENS.ripple.toScale]).toEqual([200, 150, 300, 700, 2]);
  });

  it("are all nothing at «min», with «الانتقالات السلسة» off, and for a device that asks for less movement", () => {
    expect(css).toContain('html[data-dk-motion="min"],\n  html[data-fx-off~="transitions"] {');
    expect(css).toMatch(/@media \(prefers-reduced-motion: reduce\) \{\n    html \{\n      --dk-slide: 0s linear;/);
  });
});

describe("the three levels", () => {
  const free = { off: [], reducedMotion: false };
  it("defaults to «nice and fast», keeps a chosen level, and is «min» whenever less movement is asked for", () => {
    expect(DK_DEFAULT_LEVEL).toBe("med");
    expect([dkLevelOf(null, free), dkLevelOf("nope", free), dkLevelOf("max", free), dkLevelOf("min", free)]).toEqual(["med", "med", "max", "min"]);
    expect(dkLevelOf("max", { off: [], reducedMotion: true })).toBe("min");
    expect(dkLevelOf("max", { off: ["transitions"], reducedMotion: false })).toBe("min");
    expect(dkLevelOf("max", { off: ["blur"], reducedMotion: false })).toBe("max");
  });

  it("is a choice of the device, kept only when it is one of the three, and written before the first paint", () => {
    expect(cleanDevicePrefs({ motionLevel: "max" })).toEqual({ motionLevel: "max" });
    expect(cleanDevicePrefs({ motionLevel: "fast" })).toEqual({});
    expect(bootScript()).toContain('if(p.motionLevel==="min"||p.motionLevel==="max"){h.setAttribute("data-dk-motion",p.motionLevel)}');
  });

  it("is chosen on a computer only: a phone's settings page does not draw it", () => {
    expect(read("src/components/settings-me/effects-section.tsx")).toContain('<div data-motion-level="" className="max-md:hidden">');
  });
});
