import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { RAIL } from "@/components/shell/rail-metrics";

/**
 * The owner's report of 2026-12-06 (17:27, after A5 went live): dragging the edge did not show the names. A drag shows them beside the icons as soon as the
 * rail is pulled past closed by RAIL.DRAG_REVEAL_PX. (The closed column itself is pinned by tests/rail-icons-only.test.ts.)
 */
const rail = readFileSync("src/components/shell/rail.tsx", "utf8");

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

});
