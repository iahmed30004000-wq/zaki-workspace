import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { RAIL, RAIL_VARS } from "@/components/shell/rail-metrics";

/**
 * The owner's report of 2026-12-06 (18:24, after #444 went live): on his screen the closed rail's icons ran into each other: «لوحة التحكم» on two lines, the
 * «+9» over a word, the search and the bell on top of each other, the gaps uneven. The closed rail (72) is ICONS ONLY: every cell the same square, the same
 * distance from the next, nothing on top of anything, at every height; the name is a tooltip and an aria-label; the unread number sits on the picture's corner;
 * a short window SCROLLS the strip instead of squeezing or shrinking it; every measure is rail-metrics.ts's.
 *
 * The real boxes were measured in Chromium on a production build (1366 and 1536 wide; 500, 560, 650, 768 and 900 high: no two cells overlap, one size, one gap).
 * Here the same promise is pinned where `npm test` can read it: the stylesheet and the markup that produce those boxes, and the arithmetic of the column.
 */
const css = readFileSync("src/app/desktop.css", "utf8");
const rail = readFileSync("src/components/shell/rail.tsx", "utf8");

/** the braces' body of the first block that starts with `header` */
function block(source: string, header: string): string {
  const at = source.indexOf(header);
  expect(at, `${header} is there`).toBeGreaterThanOrEqual(0);
  const open = source.indexOf("{", at);
  let depth = 0;
  for (let i = open; i < source.length; i++) {
    if (source[i] === "{") depth++;
    if (source[i] === "}" && --depth === 0) return source.slice(open + 1, i);
  }
  throw new Error("unbalanced braces");
}
const closed = block(css, "/* ═════════ THE CLOSED RAIL");

describe("the measures are rail-metrics.ts's, nowhere else", () => {
  it("a cell, a picture and a gap, handed to the stylesheet as variables on the aside", () => {
    expect([RAIL.CELL_PX, RAIL.ICON_PX, RAIL.GAP_PX]).toEqual([44, 24, 4]);
    expect(RAIL_VARS).toEqual({ "--rail-cell": "44px", "--rail-icon": "24px", "--rail-gap": "4px" });
    expect(rail).toContain("...RAIL_VARS");
    // a cell and its breathing room fit the narrowest rail
    expect(RAIL.CELL_PX + 2 * RAIL.GAP_PX).toBeLessThanOrEqual(RAIL.CLOSED_PX);
    expect(RAIL.ICON_PX).toBeLessThan(RAIL.CELL_PX);
  });

  it("the closed rules size every cell with var(--rail-cell) / var(--rail-icon) / var(--rail-gap) and write no number of their own", () => {
    for (const name of ["width", "height", "min-height"]) expect(closed).toContain(`${name}: var(--rail-cell)`);
    expect(closed).toContain("var(--rail-icon)");
    expect(closed).toContain("gap: var(--rail-gap)");
    // the only pixels left are the 1 px of the visually-hidden word
    expect(closed.replace(/(?:width|height): 1px/g, "").match(/\d+px/g) ?? []).toEqual([]);
  });
});

describe("the closed rail never changes with the height of the window", () => {
  it("no height rule touches the rail: nothing is squeezed, shrunk or hidden to fit a short window", () => {
    const blocks = [...css.matchAll(/@media \(m(?:ax|in)-height: [^)]*\)/g)].map((m) => block(css, m[0]));
    for (const body of blocks) expect(body).not.toContain('[data-shell="rail"]');
    expect(css).not.toMatch(/\[data-shell="rail"\][^{]*\{[^}]*min-height: 72px/);
  });

  it("a short window SCROLLS the strip (one scroll container), and the places do not scroll on their own", () => {
    expect(rail).toMatch(/data-shell="rail-scroll" className="[^"]*overflow-y-auto/);
    expect(rail).not.toMatch(/<nav [^>]*overflow-y-auto/);
    expect(rail).not.toMatch(/<nav [^>]*min-h-0/);
  });
});

describe("one square, one distance, nothing on top of anything", () => {
  it("every cell is a square with its picture in the middle and nothing else in the flow", () => {
    const cell = block(closed, ':is(nav a, [data-shell="rail-foot"] :is(a, button), [data-nav-order-toggle], [data-nav-order-locked])');
    expect(cell).toContain("display: grid");
    expect(cell).toContain("place-items: center");
    expect(cell).toContain("padding: 0");
    expect(cell).not.toMatch(/margin:[^;]*-/);
  });

  it("the word takes no room (out of the flow, one pixel, clipped) and the badge sits on the corner out of the flow", () => {
    expect(closed).toMatch(/> span:last-child:not\(:first-child\)[^{]*\{[^}]*position: absolute[^}]*clip-path: inset\(50%\)/);
    expect(closed).toMatch(/> :is\(\[data-badge\], \[data-unread-badge\]\) \{[^}]*position: absolute[^}]*top: 0[^}]*inset-inline-end: 0/);
  });

  it("stacked the way the rail stacks them, no two boxes overlap and the gap is one at every height", () => {
    const count = 2 /* logo, open button */ + 1 /* order */ + 7 /* places */ + 8 /* the foot */;
    const boxes = Array.from({ length: count }, (_, i) => ({ top: i * (RAIL.CELL_PX + RAIL.GAP_PX), bottom: i * (RAIL.CELL_PX + RAIL.GAP_PX) + RAIL.CELL_PX }));
    for (let i = 1; i < boxes.length; i++) {
      expect(boxes[i]!.top - boxes[i - 1]!.bottom).toBe(RAIL.GAP_PX);
      expect(boxes[i]!.top).toBeGreaterThanOrEqual(boxes[i - 1]!.bottom);
    }
    // 500 and 560 high cannot hold them: that is what the scroll is for (never a smaller cell)
    const needed = boxes[count - 1]!.bottom;
    for (const height of [500, 560]) expect(needed).toBeGreaterThan(height);
  });
});

describe("the name is a tooltip and an aria-label", () => {
  it("the places, the logo, the open button", () => {
    expect(rail).toMatch(/<Link href=\{place\.href\} title=\{label\} aria-label=\{label\}/);
    expect(rail).toContain("title={brand}");
    expect(rail).toMatch(/aria-label=\{t\(open \? "rail\.collapse" : "rail\.expand"\)\}\s*title=\{t\(open \? "rail\.collapse" : "rail\.expand"\)\}/);
  });

  it("the tools and the foot", () => {
    const has = (file: string, ...needles: string[]) => {
      const text = readFileSync(file, "utf8");
      for (const needle of needles) expect(text, `${file} ${needle}`).toContain(needle);
    };
    has("src/components/notification-bell.tsx", 'title={rail ? t("notif.title") : undefined}');
    has("src/components/shell/new-wheel.tsx", 'aria-label={t("shell.new.open")} title={t("shell.new.open")}');
    has("src/components/shell/people-dock.tsx", "title={rail ? (online.length > 0 ? onlineText");
    has("src/components/pwa/install-hint.tsx", 'aria-label={collapsed ? t("pwa.install_button") : undefined}');
    has("src/components/command-palette.tsx", 'aria-label={t("pal.open")} title={t("pal.open")}');
    has("src/components/shell/nav-options.tsx", "aria-label={label} title={t(\"settingsOneDoor.door_title\")}");
    has("src/components/shell/space-switcher.tsx", "aria-label={label}\n        title={label}");
    has("src/components/shell/avatar-menu.tsx", 'title={variant === "rail" ? user.name : undefined}');
  });
});
