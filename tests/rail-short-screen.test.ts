import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

/**
 * The owner's report of 2026-12-05: on a short window the computer's strip (الدردشة · اليوم · الشغل · المكتبة · نتفرّج سوا, then the search, the bell,
 * «جديد», the roster, install, settings, the space, the avatar) did not fit and had to be scrolled to reach its last cells. «Fits» is arithmetic here: every
 * step of the stylesheet is read, its cell heights added up for the most the strip can hold (seven places, eight cells in the foot), and the sum must be no
 * more than the height the step starts at. `scripts`-free on purpose: no browser, so it runs in `npm test`; the real heights were measured in Chromium.
 */
const css = readFileSync("src/app/desktop.css", "utf8");

function block(header: RegExp): string {
  const at = css.search(header);
  expect(at, `${header} is in desktop.css`).toBeGreaterThanOrEqual(0);
  const open = css.indexOf("{", at);
  let depth = 0;
  for (let i = open; i < css.length; i++) {
    if (css[i] === "{") depth++;
    if (css[i] === "}" && --depth === 0) return css.slice(open + 1, i);
  }
  throw new Error("unbalanced braces");
}

/** the px value of `prop` in the rule whose selector list contains `selector` */
function px(body: string, selector: string, prop: string): number | null {
  const rules = body.split("}").map((chunk) => chunk.split("{"));
  for (const [head, decls] of rules) {
    if (head && decls && head.includes(selector)) {
      const hit = new RegExp(`(?:^|[;\\s])${prop}:\\s*(\\d+)px`).exec(decls);
      if (hit) return Number(hit[1]);
    }
  }
  return null;
}

const PLACES = 7;
const FOOT_CELLS = 8; // search, bell, «جديد», the roster, install, settings, the space, the avatar
const PADDING = 16 + 8 + 2; // the strip's own padding, the logo's margin, the foot's gap

describe("the strip fits a short window without a scroll", () => {
  const A = block(/@media \(max-height: 739px\)/);
  const B = block(/@media \(max-height: 679px\)/);
  const C = block(/@media \(max-height: 579px\)/);
  const small = block(/@media \(max-height: 899px\)/);

  const total = (brand: number, order: number, place: number, foot: number) => PADDING + brand + order + PLACES * place + FOOT_CELLS * foot;

  it("under 740 the foot's cells are 36 and the places 40, and the sum stays inside 680", () => {
    const foot = px(A, '[data-shell="rail-foot"]', "height");
    const place = px(A, "nav a", "min-height");
    const brand = px(small, "[data-brand-mark]", "height");
    expect(foot).toBe(36);
    expect(place).toBe(40);
    expect(total(brand!, 36, place!, foot!)).toBeLessThanOrEqual(680);
  });

  it("under 680 the places KEEP their word (34 high) and the foot's cells are 30, and the sum stays inside 580", () => {
    const foot = px(B, '[data-shell="rail-foot"]', "height");
    const place = px(B, "nav a", "min-height");
    const brand = px(B, "[data-brand-mark]", "height");
    const order = px(B, "[data-nav-order-toggle]", "height");
    expect([foot, place, brand, order]).toEqual([30, 34, 30, 28]);
    expect(total(brand!, order!, place!, foot!)).toBeLessThanOrEqual(580);
    // the owner, 2026-12-06: a word under every icon of the closed rail. The word is smaller here, never taken away
    expect(B).not.toMatch(/nav a > span:last-child[^{]*\{[^}]*clip-path/);
    expect(C).not.toMatch(/nav a > span:last-child[^{]*\{[^}]*clip-path/);
    expect(px(B, "nav a > span:last-child", "font-size")).toBe(11);
  });

  it("under 580 the foot's cells are 28 and the places 30 with a word of 10, and the sum stays inside 520", () => {
    const foot = px(C, '[data-shell="rail-foot"]', "height");
    const place = px(C, "nav a", "min-height");
    expect([foot, place]).toEqual([28, 30]);
    expect(px(C, "nav a > span:last-child", "font-size")).toBe(10);
    expect(total(30, 28, place!, foot!)).toBeLessThanOrEqual(520);
  });

  it("the steps come in order, so the smaller screen's rule wins", () => {
    const at = (needle: string) => css.indexOf(needle);
    expect(at("@media (max-height: 899px)")).toBeLessThan(at("@media (max-height: 739px)"));
    expect(at("@media (max-height: 739px)")).toBeLessThan(at("@media (max-height: 679px)"));
    expect(at("@media (max-height: 679px)")).toBeLessThan(at("@media (max-height: 579px)"));
  });

  it("every place carries its name as a tooltip, since the word may be hidden", () => {
    expect(readFileSync("src/components/shell/rail.tsx", "utf8")).toMatch(/<Link href=\{place\.href\} title=\{label\}/);
  });
});
