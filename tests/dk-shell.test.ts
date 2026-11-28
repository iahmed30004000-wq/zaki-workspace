import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { chipClip } from "@/components/chat/v2/list/folder-tabs";
import { DK_FROM_PX, DK_INFO_PUSH_PX, DK_TWO_COLUMNS_PX, dkShapeOf } from "@/lib/chat/v2/desktop/layout";
import { LIST_RAIL_WIDTH, LIST_WIDTH_KEY, hasListWidth } from "@/lib/chat/v2/list-width";

/** Phase 1 of the computer's look: the three shapes, the list's width, the folders' sliding chip, and the numbers the stylesheet holds. */
const css = readFileSync(path.resolve(__dirname, "../src/app/desktop.css"), "utf8");

const storage = (value: string | null) => ({ getItem: (key: string) => (key === LIST_WIDTH_KEY ? value : null), setItem: () => undefined, removeItem: () => undefined });

describe("the computer's shapes", () => {
  it("has none below 768, one column to 925, covers to 1275 and pushes from 1276", () => {
    expect([360, 767].map(dkShapeOf)).toEqual([null, null]);
    expect([768, 820, 925].map(dkShapeOf)).toEqual(["tablet", "tablet", "tablet"]);
    expect([926, 1100, 1275].map(dkShapeOf)).toEqual(["medium", "medium", "medium"]);
    expect([1276, 1440, 1920].map(dkShapeOf)).toEqual(["wide", "wide", "wide"]);
  });

  it("is split by the stylesheet at the same widths", () => {
    expect(css).toContain(`@media (min-width: ${DK_FROM_PX}px)`);
    expect(css).toContain(`@media (max-width: ${DK_TWO_COLUMNS_PX - 1}px)`);
    expect(css).toContain(`@media (min-width: ${DK_TWO_COLUMNS_PX}px) and (max-width: ${DK_INFO_PUSH_PX - 1}px)`);
    expect(css).toContain(`@media (max-width: ${DK_INFO_PUSH_PX - 1}px)`);
    expect(css).toContain(`@media (min-width: ${DK_INFO_PUSH_PX}px)`);
  });
});

describe("the list's width", () => {
  it("is the stylesheet's share of the screen until the person chooses one", () => {
    expect(hasListWidth(null)).toBe(false);
    expect(hasListWidth(storage(null))).toBe(false);
    expect(hasListWidth(storage("wide"))).toBe(false);
    expect(hasListWidth(storage("45"))).toBe(false);
    expect(hasListWidth(storage("360"))).toBe(true);
    expect(hasListWidth(storage(String(LIST_RAIL_WIDTH)))).toBe(true);
  });
});

describe("the folders' chip", () => {
  const tabs = [
    { left: 200, width: 70 },
    { left: 90, width: 106 },
    { left: -10, width: 96 },
  ];
  it("spans every tab, the ones scrolled past the start too, and is clipped to the current one", () => {
    expect(chipClip(tabs, tabs[0]!)).toEqual({ left: -10, width: 280, path: "inset(0px 0px 0px 210px round 20px)" });
    expect(chipClip(tabs, tabs[1]!)).toEqual({ left: -10, width: 280, path: "inset(0px 74px 0px 100px round 20px)" });
    expect(chipClip(tabs, tabs[2]!)).toEqual({ left: -10, width: 280, path: "inset(0px 184px 0px 0px round 20px)" });
  });
});

describe("the measures of phase 1", () => {
  it("holds the approved colours and the reference's sizes", () => {
    for (const value of ["--dk-accent: #3390ec", "--dk-own-bubble: #e1ffc7", "--dk-muted: #707579", "--dk-search: #f4f4f5", "--dk-danger: #ff3b30", "--dk-online: #0ac630", "--dk-badge-muted: #c4c9cc", "--dk-fab: #2f84d9", "--dk-column: 720px", "--dk-list-w: 25vw", "--dk-list-w: 33vw"]) expect(css).toContain(value);
    for (const value of ["min-height: 64px", "height: 43px", "border-radius: 22px", "height: 48px", "border-radius: 27px", "width: 54px", "width: min(424px", "width: min(408px"]) expect(css).toContain(value);
  });

  it("moves only transforms, clips and the visibility that goes with them", () => {
    const moved = [...css.matchAll(/transition:\s*([^;]+);/g)].flatMap((m) => m[1]!.replace(/\([^)]*\)/g, "").split(",").map((part) => part.trim().split(/\s+/)[0]!)).filter((name) => name !== "none");
    expect(moved.filter((name) => !["transform", "clip-path", "opacity", "visibility", "background-color"].includes(name))).toEqual([]);
  });
});
