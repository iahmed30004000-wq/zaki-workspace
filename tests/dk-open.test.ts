import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { SHIFT_FROM_PX, shiftFrom } from "@/lib/chat/v2/desktop/layer-shift";
import { rippleBox } from "@/lib/chat/v2/desktop/ripple";

/** Area 1: opening a conversation on a computer. */
const read = (p: string) => readFileSync(path.resolve(__dirname, "..", p), "utf8").replace(/\r\n/g, "\n");
const css = read("src/app/desktop.css");

describe("the press ripple", () => {
  it("is centred on the pointer and covers the whole row once it has doubled", () => {
    for (const [x, y] of [[0, 0], [344, 72], [100, 20], [172, 36]] as const) {
      const box = { width: 344, height: 72 };
      const at = rippleBox(box, x, y);
      expect([at.left + at.size / 2, at.top + at.size / 2]).toEqual([x, y]);
      const farthest = Math.hypot(Math.max(x, box.width - x), Math.max(y, box.height - y));
      // its radius at twice the size is its size
      expect(at.size).toBeGreaterThanOrEqual(farthest);
    }
  });
});

describe("the conversation travels with the info panel", () => {
  it("starts each centred part where it was: half of what the width lost or won", () => {
    // the panel arrives and takes 360: the centre moved right by 180, so the part starts 180 to the left of its place
    expect(shiftFrom(976, 616, false)).toBe(-180);
    expect(shiftFrom(616, 976, false)).toBe(180);
  });
  it("moves nothing for a resized window, a first measure or a small change", () => {
    expect(shiftFrom(976, 616, true)).toBeNull();
    expect(shiftFrom(0, 976, false)).toBeNull();
    expect(shiftFrom(976, 976 - (SHIFT_FROM_PX - 1), false)).toBeNull();
  });
});

describe("what the stylesheet does when a conversation opens", () => {
  it("sends the new button 100 px down with a small bounce, and brings it back under the pointer", () => {
    expect(css).toMatch(/\[data-dk-open\] \[data-chat-list="column"\] \[data-dk-fab\] \{\n    transform: translateY\(100px\);/);
    // under the pointer, or while the KEYBOARD is in the list (a clicked row keeps the focus: that must not bring the button back)
    expect(css).toContain(":is(:hover, :has(:focus-visible))");
    expect(css).not.toContain(":focus-within) [data-chat-list");
    expect(css).toContain("transform var(--dk-overshoot),");
  });
  it("turns the chosen row at once, fades the head's picture in, and lets the panel leave on the «layer» curve", () => {
    expect(css).toMatch(/\[data-chat-row\]\[data-selected="true"\] \{\n    transition: none;/);
    expect(css).toContain("animation: dk-appear var(--dk-load);");
    expect(css).toContain("animation: dk-info-in var(--dk-layer);");
    expect(css).toContain("animation: dk-info-out var(--dk-layer) forwards;");
  });
});
