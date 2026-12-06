import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { RAIL } from "@/components/shell/rail-metrics";

/**
 * The owner's report of 2026-12-06 (17:27, after A5 went live): (1) the closed rail was icons stuck together with no word under them, (2) dragging the
 * edge did not show the names. The closed rail is the one it was before A5 (the head as tall as it was, a word under every place at every height), and a
 * drag shows the names beside the icons as soon as the rail is pulled past closed by RAIL.DRAG_REVEAL_PX.
 */
const rail = readFileSync("src/components/shell/rail.tsx", "utf8");
const css = readFileSync("src/app/desktop.css", "utf8");

describe("the closed rail is the old one", () => {
  it("the head is ONE row when closed (logo and a small button beside it), not a column that makes the head taller than it was", () => {
    expect(rail).not.toMatch(/"flex-col gap-1"/);
    expect(rail).toMatch(/shown \? "gap-2 px-3" : "justify-center gap-0\.5"/);
    expect(rail).toMatch(/shown \? "ms-auto size-8" : "size-6"/);
  });

  it("no height takes the word from under a place: no short-screen step hides a `nav a` word", () => {
    const rules = css.split("}").filter((chunk) => /\[data-shell="rail"\] nav a > span:last-child/.test(chunk.split("{")[0] ?? "") && !/data-rail-open/.test(chunk.split("{")[0] ?? ""));
    for (const rule of rules) expect(rule, rule).not.toMatch(/clip-path|width: 1px/);
  });
});

describe("a drag shows the names", () => {
  it("the rail counts as open for the names while the edge is pulled past closed by DRAG_REVEAL_PX, and the page attribute follows", () => {
    expect(RAIL.DRAG_REVEAL_PX).toBeGreaterThan(0);
    expect(RAIL.DRAG_REVEAL_PX).toBeLessThan(RAIL.OPEN_PX - RAIL.CLOSED_PX);
    expect(rail).toContain("dragWidth >= RAIL.CLOSED_PX + RAIL.DRAG_REVEAL_PX");
    expect(rail).toContain('data-rail-open={shown ? "true" : "false"}');
    expect(rail).not.toContain('data-rail-open={open ? "true" : "false"}');
  });

  it("the foot's three cells and the brand name wear the same state", () => {
    expect(rail).not.toMatch(/variant=\{open \?/);
    expect(rail).toMatch(/\{shown \? \(\s*<span data-rail-name/);
  });

  it("a short window keeps the open rows close enough to fit", () => {
    expect(css).toMatch(/@media \(max-height: 739px\) \{\s*\[data-shell="rail"\]\[data-rail-open="true"\] nav a/);
  });
});
