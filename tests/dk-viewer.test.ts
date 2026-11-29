import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { DK_VIEWER, flyFrom, onScreen, slideShift } from "@/lib/chat/v2/desktop/viewer-motion";
import { MAX_SCALE, swipeStepOf, zoomAt } from "@/components/chat/v2/media-viewer";

/** Area 5: the picture viewer on a computer. */
const read = (p: string) => readFileSync(path.resolve(__dirname, "..", p), "utf8").replace(/\r\n/g, "\n");
const css = read("src/app/desktop.css");
const viewer = read("src/components/chat/v2/media-viewer.tsx");

describe("the flight from a tile", () => {
  it("covers the tile exactly: moved to its middle, shrunk until it covers, and cut to its square", () => {
    // a 100 square tile at (20, 40); the whole picture stands 800 by 400 with its middle at (700, 350)
    const from = flyFrom({ left: 20, top: 40, width: 100, height: 100 }, { left: 300, top: 150, width: 800, height: 400 })!;
    expect(from.transform).toBe("translate(-630px, -260px) scale(0.25)");
    // 100 / 0.25 = 400 of the picture's 800 stays: 200 off each side, nothing off the top and the foot
    expect(from.clipPath).toBe("inset(0px 200px 0px 200px round 0px)");
  });
  it("keeps a rounded tile's corners and refuses a box with no size", () => {
    expect(flyFrom({ left: 0, top: 0, width: 200, height: 100 }, { left: 0, top: 0, width: 800, height: 400 }, 12)!.clipPath).toContain("round 48px");
    expect(flyFrom({ left: 0, top: 0, width: 0, height: 100 }, { left: 0, top: 0, width: 800, height: 400 })).toBeNull();
  });
  it("only flies to a tile that can be seen", () => {
    expect(onScreen({ left: 10, top: 10, width: 50, height: 50 }, { width: 1536, height: 639 })).toBe(true);
    expect(onScreen({ left: 10, top: 700, width: 50, height: 50 }, { width: 1536, height: 639 })).toBe(false);
  });
});

describe("the strip", () => {
  it("brings the next picture from the left of a right-to-left page, a whole screen away, with a 40 gap under a finger", () => {
    expect(slideShift(1, true, 1536, false)).toEqual({ incoming: -1536, outgoing: 1536 });
    expect(slideShift(-1, true, 1536, false)).toEqual({ incoming: 1536, outgoing: -1536 });
    expect(slideShift(1, true, 800, true)).toEqual({ incoming: -840, outgoing: 840 });
  });
  it("steps after a 50 drag on a computer; the phone still asks 60", () => {
    expect(swipeStepOf(55, 0, true, DK_VIEWER.swipePx)).toBe(1);
    expect(swipeStepOf(55, 0, true)).toBe(0);
  });
});

describe("the zoom", () => {
  it("stops at 4 on a computer, stretches to 12 and down to a half under two fingers, and the phone keeps 6", () => {
    const at = { x: 0, y: 0 };
    const rest = { scale: 1, x: 0, y: 0 };
    expect(zoomAt(rest, 9, at, { min: 1, max: DK_VIEWER.maxScale }).scale).toBe(4);
    expect(zoomAt(rest, 20, at, DK_VIEWER.rubber).scale).toBe(12);
    expect(zoomAt(rest, 0.2, at, DK_VIEWER.rubber).scale).toBe(0.5);
    expect(zoomAt(rest, 9, at).scale).toBe(MAX_SCALE);
    expect(viewer).toContain("computer ? DK_VIEWER.doubleScale : DOUBLE_TAP_SCALE");
  });
});

describe("the numbers are the reference's", () => {
  it("fades 300, flies 200, steps 350 and settles 350", () => {
    expect([DK_VIEWER.fadeMs, DK_VIEWER.flyMs, DK_VIEWER.slideMs, DK_VIEWER.zoomMs, DK_VIEWER.footerOutMs]).toEqual([300, 200, 350, 350, 150]);
    expect(css).toContain("background: rgb(0 0 0 / 0.9);\n    animation: dk-appear var(--dk-load);");
    expect(css).toContain("height: 60px;\n    padding: 0 16px;");
    expect(css).toContain("background: rgb(255 255 255 / 0.08);");
    expect(css).toContain("width: 10%;");
  });
  it("moves nothing on a phone: every movement asks for a computer first", () => {
    expect(viewer).toContain("if (computer && dkMoves()) sliding.current");
    expect(viewer).toContain("if (!computer || flown.current || !dkMoves()) return;");
    expect(viewer).toContain("if (!computer || !dkMoves()) {\n      onClose();");
    // at «min» the zoom does not glide either
    expect(viewer).toContain('transition: gesturing || (computer && !dkMoves()) ? "none"');
  });
});
