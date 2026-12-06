import * as React from "react";
import { createElement, type FunctionComponent, type ReactElement, type ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it, vi } from "vitest";

(globalThis as { React?: typeof React }).React = React;
vi.mock("next/navigation", () => ({ usePathname: () => "/knowledge", useRouter: () => ({ push() {}, replace() {}, refresh() {} }), useSearchParams: () => new URLSearchParams() }));

import { BUILT_IN, MODES, PLACES, choiceKey, cleanDisplayDefaults, isModeOf, resolveMode } from "@/lib/knowledge/display";
import { knowledgeSettingsOf } from "@/lib/cards/knowledge-settings";
import { DEFAULT_GEOMETRY, clampIndex, dragToCards, geometryFor, keyStep, poseOf, poseStyle, rubber, settled, snapTarget, springStep } from "@/lib/knowledge/cover-flow-math";
import { DOUBLE_TAP_SCALE, MAX_SCALE, backdropOpacity, clampView, isDoubleTap, judgeGesture, panLimit, pinchScale, zoomAround } from "@/lib/knowledge/lightbox-math";
import { chosenInOrder, moveItem, selectActions, slotAt, toggleSelected } from "@/lib/knowledge/select-mode";
import { nextCoverFileId } from "@/server/services/knowledge-media";
import { THUMB_WIDTHS, thumbWidthOf } from "@/server/files/thumbnail";
import { ModeSwitcher } from "@/components/knowledge/display/mode-switcher";
import { PhotosDisplay } from "@/components/knowledge/display/photos-display";
import { FeedbackDisplay } from "@/components/knowledge/display/feedback-display";
import { ProductsDisplay } from "@/components/knowledge/display/products-display";
import { I18nProvider } from "@/lib/i18n";
import { AR } from "@/lib/i18n/dict";
import type { MediaItemDTO } from "@/server/services/knowledge-media";
import type { SheetListItem } from "@/server/services/knowledge";

/** Q1.4: how the product sheets show cards and pictures — modes, the cover-flow, the full-screen viewer, the select mode, the order of the sheet. */
const ROOT = path.resolve(__dirname, "..");
const read = (rel: string) => readFileSync(path.join(ROOT, rel), "utf8").replace(/\r\n/g, "\n");
const dict = AR as Record<string, string>;
const Translations = I18nProvider as unknown as FunctionComponent<{ initial: "ar"; children?: ReactNode }>;
const inApp = (node: ReactElement) => renderToStaticMarkup(createElement(Translations, { initial: "ar" }, node));

describe("which look a place gets: the person's choice, then the owner's default, then the built-in one", () => {
  it("the built-in defaults are the agreed ones", () => {
    expect(BUILT_IN).toEqual({ products: "flow", photos: "big", feedback: "story" });
  });
  it("person > owner > built-in", () => {
    expect(resolveMode("products", "grid", "list")).toBe("grid");
    expect(resolveMode("products", null, "list")).toBe("list");
    expect(resolveMode("products", undefined, undefined)).toBe("flow");
    expect(resolveMode("photos", null, null)).toBe("big");
    expect(resolveMode("feedback", null, "masonry")).toBe("masonry");
  });
  it("a value that is not a mode OF THAT PLACE is skipped, at either level", () => {
    expect(resolveMode("products", "story", "list")).toBe("list");
    expect(resolveMode("products", "story", "masonry")).toBe("flow");
    expect(resolveMode("photos", "masonry", "grid")).toBe("grid");
    expect(resolveMode("feedback", 7, {})).toBe("story");
    expect(isModeOf("feedback", "story")).toBe(true);
    expect(isModeOf("products", "story")).toBe(false);
  });
  it("every place lists its modes, with the built-in default among them", () => {
    for (const p of PLACES) expect(MODES[p]).toContain(BUILT_IN[p]);
    expect(MODES.products).toEqual(["flow", "grid", "list"]);
    expect(MODES.photos).toEqual(["big", "flow", "grid"]);
    expect(MODES.feedback).toEqual(["story", "flow", "masonry", "list"]);
  });
  it("the owner's stored defaults keep only known places with a mode of that place", () => {
    expect(cleanDisplayDefaults({ products: "list", photos: "story", feedback: "masonry", other: "grid" })).toEqual({ products: "list", feedback: "masonry" });
    expect(cleanDisplayDefaults(null)).toEqual({});
    expect(cleanDisplayDefaults([])).toEqual({});
    expect(knowledgeSettingsOf({ knowledgeDisplay: { photos: "grid", products: "bogus" } }).display).toEqual({ photos: "grid" });
    expect(knowledgeSettingsOf({}).display).toEqual({});
  });
  it("the choice is kept per person and per place", () => {
    expect(choiceKey("u1", "photos")).not.toBe(choiceKey("u1", "feedback"));
    expect(choiceKey("u1", "photos")).not.toBe(choiceKey("u2", "photos"));
  });
});

describe("the cover-flow's arithmetic", () => {
  const near = (a: number, b: number, eps = 1e-6) => expect(Math.abs(a - b)).toBeLessThan(eps);
  it("the card in the middle is flat, upright, full size, raised, and on top", () => {
    const c = poseOf(3, 3);
    near(c.x, 0);
    near(c.rotateY, 0);
    near(c.scale, 1);
    near(c.opacity, 1);
    expect(c.y).toBeLessThan(0);
    expect(c.active).toBe(true);
    expect(c.zIndex).toBeGreaterThan(poseOf(4, 3).zIndex);
    expect(poseOf(2, 3).zIndex).toBe(poseOf(4, 3).zIndex);
  });
  it("the neighbours are tilted toward the middle and pushed back, the further the more", () => {
    const r1 = poseOf(4, 3);
    const r2 = poseOf(5, 3);
    expect(r1.rotateY).toBeLessThan(0);
    expect(r2.z).toBeLessThan(r1.z);
    expect(r1.z).toBeLessThan(0);
    expect(r2.scale).toBeLessThan(r1.scale);
    expect(r2.opacity).toBeLessThan(r1.opacity);
    expect(poseOf(2, 3).rotateY).toBeGreaterThan(0);
    expect(poseOf(9, 3).opacity).toBe(0);
  });
  it("depth and tilt change CONTINUOUSLY with the position: a tiny drag is a tiny change (no jump)", () => {
    for (let p = 0; p < 6; p += 0.37) {
      const a = poseOf(3, p);
      const b = poseOf(3, p + 0.002);
      expect(Math.abs(a.x - b.x)).toBeLessThan(1.2);
      expect(Math.abs(a.z - b.z)).toBeLessThan(1.2);
      expect(Math.abs(a.rotateY - b.rotateY)).toBeLessThan(0.6);
      expect(Math.abs(a.scale - b.scale)).toBeLessThan(0.01);
    }
    // halfway between two cards both are tilted, neither is the active one at exactly 0.5
    const half = poseOf(3, 2.5);
    expect(half.rotateY).not.toBe(0);
  });
  it("in a right-to-left page the next card is on the LEFT and tilted the other way; nothing else changes", () => {
    const ltr = poseOf(4, 3, 1);
    const rtl = poseOf(4, 3, -1);
    expect(ltr.x).toBeGreaterThan(0);
    expect(rtl.x).toBeLessThan(0);
    near(ltr.x, -rtl.x);
    near(ltr.rotateY, -rtl.rotateY);
    near(ltr.z, rtl.z);
    near(ltr.scale, rtl.scale);
  });
  it("it writes only a transform, an opacity and a stacking order", () => {
    const s = poseStyle(poseOf(4, 3, -1));
    expect(Object.keys(s).sort()).toEqual(["opacity", "transform", "zIndex"]);
    expect(s.transform).toMatch(/^translate3d\(.+\) rotateY\(.+deg\) scale\(.+\)$/);
  });
  it("reduced motion is flat: no tilt", () => {
    expect(geometryFor(220, true).tilt).toBe(0);
    expect(geometryFor(220, false).tilt).toBeGreaterThan(0);
    expect(poseOf(4, 3, 1, geometryFor(220, true)).rotateY).toBeCloseTo(0, 6);
  });
  it("letting go throws the card on by its speed and snaps to a whole one, never past the ends", () => {
    expect(snapTarget(2.2, 0, 6)).toBe(2);
    expect(snapTarget(2.45, 0, 6)).toBe(2);
    expect(snapTarget(2.55, 0, 6)).toBe(3);
    expect(snapTarget(2.1, 0.004, 8)).toBeGreaterThan(2);
    expect(snapTarget(2.1, -0.004, 8)).toBeLessThan(2);
    expect(snapTarget(4.4, 5, 6)).toBe(5);
    expect(snapTarget(0.4, -5, 6)).toBe(0);
    expect(clampIndex(9, 3)).toBe(2);
    expect(clampIndex(-1, 3)).toBe(0);
    expect(clampIndex(1, 0)).toBe(0);
  });
  it("past the first or last card the drag is resisted, not stopped dead", () => {
    expect(rubber(2, 5)).toBe(2);
    expect(rubber(-1, 5)).toBeCloseTo(-0.35, 6);
    expect(rubber(5, 5)).toBeCloseTo(4 + 0.35, 6);
    expect(Math.abs(rubber(-1, 5))).toBeGreaterThan(0);
  });
  it("the spring settles on the target, with a little overshoot, in well under two seconds", () => {
    let s = { p: 0, v: 0 };
    let max = 0;
    let t = 0;
    while (!settled(s, 3) && t < 3) {
      s = springStep(s, 3, 1 / 60);
      max = Math.max(max, s.p);
      t += 1 / 60;
    }
    expect(settled(s, 3)).toBe(true);
    expect(t).toBeLessThan(1.6);
    expect(max).toBeGreaterThan(3);
    // a throw keeps its speed: it starts moving the way it was thrown
    const thrown = springStep({ p: 1, v: 6 }, 2, 1 / 60);
    expect(thrown.p).toBeGreaterThan(1.05);
    // a very long frame does not make it explode
    const big = springStep({ p: 0, v: 0 }, 1, 5);
    expect(Math.abs(big.p)).toBeLessThan(3);
  });
  it("a drag toward the START side brings the next card, in either direction of reading", () => {
    // left to right: dragging left (dx < 0) brings the next card (+); right to left: dragging right (dx > 0) does
    expect(dragToCards(-100, 1, 100)).toBeCloseTo(1, 6);
    expect(dragToCards(100, -1, 100)).toBeCloseTo(1, 6);
    expect(dragToCards(100, 1, 100)).toBeCloseTo(-1, 6);
  });
  it("the arrows follow the side they point at: in Arabic the left arrow brings the next card", () => {
    expect(keyStep("ArrowRight", 1)).toBe(1);
    expect(keyStep("ArrowLeft", 1)).toBe(-1);
    expect(keyStep("ArrowLeft", -1)).toBe(1);
    expect(keyStep("ArrowRight", -1)).toBe(-1);
    expect(keyStep("a", -1)).toBe(0);
  });
  it("the default geometry is what the look was drawn with", () => {
    expect(DEFAULT_GEOMETRY.tilt).toBeGreaterThan(40);
  });
});

describe("the full-screen viewer's arithmetic", () => {
  const frame = { w: 400, h: 800 };
  const content = { w: 400, h: 300 };
  it("a picture that fits cannot be dragged; a zoomed one only until its edge", () => {
    expect(panLimit(frame, content, 1)).toEqual({ x: 0, y: 0 });
    expect(panLimit(frame, content, 3).x).toBe(400);
    expect(panLimit(frame, content, 3).y).toBe(50);
    const v = clampView({ scale: 3, x: 999, y: -999 }, frame, content);
    expect(v).toEqual({ scale: 3, x: 400, y: -50 });
    expect(clampView({ scale: 99, x: 0, y: 0 }, frame, content).scale).toBe(MAX_SCALE);
    expect(clampView({ scale: 0.2, x: 50, y: 50 }, frame, content)).toEqual({ scale: 1, x: 0, y: 0 });
  });
  it("a pinch follows the ratio of the finger distances, within the limits", () => {
    expect(pinchScale(1, 100, 200)).toBe(2);
    expect(pinchScale(2, 100, 50)).toBe(1);
    expect(pinchScale(1, 100, 10)).toBe(1);
    expect(pinchScale(2, 100, 9000)).toBe(MAX_SCALE);
    expect(pinchScale(2, 0, 50)).toBe(2);
  });
  it("zooming around a point keeps that point where it is", () => {
    const v = zoomAround({ scale: 1, x: 0, y: 0 }, 2, { x: 100, y: 40 });
    // the point (100, 40) of the frame maps to origin + (p - origin) * ... : under the finger before and after
    const before = { x: 100, y: 40 };
    const after = { x: v.x + (before.x - 0) * (v.scale / 1), y: v.y + (before.y - 0) * (v.scale / 1) };
    expect(after.x).toBeCloseTo(100, 6);
    expect(after.y).toBeCloseTo(40, 6);
  });
  it("two taps close in time and place are a double tap; far apart or slow ones are not", () => {
    expect(isDoubleTap({ t: 0, x: 10, y: 10 }, { t: 200, x: 14, y: 12 })).toBe(true);
    expect(isDoubleTap({ t: 0, x: 10, y: 10 }, { t: 600, x: 10, y: 10 })).toBe(false);
    expect(isDoubleTap({ t: 0, x: 10, y: 10 }, { t: 100, x: 200, y: 10 })).toBe(false);
    expect(isDoubleTap(null, { t: 0, x: 0, y: 0 })).toBe(false);
    expect(DOUBLE_TAP_SCALE).toBeGreaterThan(1.5);
  });
  it("a pull down closes, a sideways swipe moves to the neighbour — the other way round in Arabic — and a small move does nothing", () => {
    const w = 400;
    expect(judgeGesture({ dx: 5, dy: 180, vx: 0, vy: 0.1 }, w, -1)).toBe("close");
    expect(judgeGesture({ dx: 5, dy: 60, vx: 0, vy: 0.9 }, w, -1)).toBe("close");
    expect(judgeGesture({ dx: 0, dy: -200, vx: 0, vy: -1 }, w, -1)).toBe("none");
    expect(judgeGesture({ dx: -200, dy: 10, vx: -0.2, vy: 0 }, w, 1)).toBe("next");
    expect(judgeGesture({ dx: 200, dy: 10, vx: 0.2, vy: 0 }, w, 1)).toBe("previous");
    expect(judgeGesture({ dx: 200, dy: 10, vx: 0.2, vy: 0 }, w, -1)).toBe("next");
    expect(judgeGesture({ dx: -200, dy: 10, vx: -0.2, vy: 0 }, w, -1)).toBe("previous");
    expect(judgeGesture({ dx: -60, dy: 5, vx: -0.9, vy: 0 }, w, 1)).toBe("next");
    expect(judgeGesture({ dx: -40, dy: 5, vx: -0.1, vy: 0 }, w, 1)).toBe("none");
  });
  it("the backdrop lightens as the picture is pulled down, but never vanishes", () => {
    expect(backdropOpacity(0, 800)).toBe(1);
    expect(backdropOpacity(200, 800)).toBeLessThan(1);
    expect(backdropOpacity(5000, 800)).toBe(0.25);
  });
});

describe("the select mode («نقّي»)", () => {
  it("ticking and unticking", () => {
    expect(toggleSelected([], "a")).toEqual(["a"]);
    expect(toggleSelected(["a", "b"], "a")).toEqual(["b"]);
    const list = ["x"];
    toggleSelected(list, "y");
    expect(list).toEqual(["x"]);
  });
  it("downloading one by one needs one picture; making one picture of them needs two to nine", () => {
    expect(selectActions(0)).toEqual({ oneByOne: false, collage: false, collageHint: null });
    expect(selectActions(1)).toEqual({ oneByOne: true, collage: false, collageHint: "min" });
    expect(selectActions(2)).toEqual({ oneByOne: true, collage: true, collageHint: null });
    expect(selectActions(9).collage).toBe(true);
    expect(selectActions(10)).toEqual({ oneByOne: true, collage: false, collageHint: "max" });
  });
  it("the ticked pictures stay in the order of the list, and a picture that is gone drops out", () => {
    const items = [{ id: "a" }, { id: "b" }, { id: "c" }];
    expect(chosenInOrder(items, ["c", "a", "gone"]).map((i) => i.id)).toEqual(["a", "c"]);
  });
  it("moving a photo in the list", () => {
    expect(moveItem(["a", "b", "c", "d"], 3, 0)).toEqual(["d", "a", "b", "c"]);
    expect(moveItem(["a", "b", "c"], 0, 99)).toEqual(["b", "c", "a"]);
    expect(moveItem(["a", "b"], 5, 0)).toEqual(["a", "b"]);
    expect(slotAt([10, 30, 50], 5)).toBe(0);
    expect(slotAt([10, 30, 50], 35)).toBe(2);
    expect(slotAt([10, 30, 50], 999)).toBe(2);
  });
});

describe("the cover moves when it is deleted", () => {
  const gallery = [{ fileId: "f1" }, { fileId: "f2" }, { fileId: "f3" }];
  it("the cover goes to the next photo; another photo's deletion leaves it; the last one leaves none", () => {
    expect(nextCoverFileId(gallery, "f1", "f1")).toBe("f2");
    expect(nextCoverFileId(gallery, "f2", "f1")).toBe("f1");
    expect(nextCoverFileId([{ fileId: "f1" }], "f1", "f1")).toBeNull();
    expect(nextCoverFileId([], "f1", null)).toBeNull();
  });
});

describe("pictures sized for their slot", () => {
  it("only a short fixed list of widths is ever made", () => {
    expect(THUMB_WIDTHS).toEqual([160, 360, 720]);
    expect(thumbWidthOf("100")).toBe(160);
    expect(thumbWidthOf("160")).toBe(160);
    expect(thumbWidthOf("161")).toBe(360);
    expect(thumbWidthOf("5000")).toBe(720);
    expect(thumbWidthOf(null)).toBe(360);
    expect(thumbWidthOf("abc")).toBe(360);
    expect(thumbWidthOf("-5")).toBe(360);
  });
});

const photos: MediaItemDTO[] = [1, 2, 3].map((n) => ({ id: `a${n}`, fileId: `file-a${n}`, role: "GALLERY", caption: null, position: n, url: `/api/files/file-a${n}/raw` }));
const feedback: MediaItemDTO[] = [1, 2, 3, 4].map((n) => ({ id: `b${n}`, fileId: `file-b${n}`, role: "FEEDBACK", caption: null, position: n, url: `/api/files/file-b${n}/raw` }));
const sheets: SheetListItem[] = [
  { id: "s1", name: "حراك", category: "العناية", tagline: "زيت مساج", badges: [], stockStatus: "in_stock", price: 20, currency: "USD", stale: false, missing: false, status: "APPROVED", coverFileId: "cover-1" },
  { id: "s2", name: "ثاني", category: null, tagline: "", badges: [], stockStatus: null, price: null, currency: null, stale: true, missing: false, status: "APPROVED", coverFileId: null },
];
const count = (html: string, needle: string) => html.split(needle).length - 1;
const noop = () => undefined;

describe("what the screens draw", () => {
  it("the switcher offers one icon per mode of the place, each with its name", () => {
    for (const place of PLACES) {
      const html = inApp(createElement(ModeSwitcher as FunctionComponent<{ place: string; mode: string; onChange: () => void }>, { place, mode: BUILT_IN[place], onChange: noop }));
      expect(count(html, 'role="radio"'), place).toBe(MODES[place].length);
      for (const m of MODES[place]) expect(html).toContain(dict[`knowledge.mode.${m}`]);
      expect(html).toContain('aria-checked="true"');
    }
  });

  it("the photos: one big photo and a strip of thumbnails; no buttons for copying or downloading under any photo", () => {
    const html = inApp(createElement(PhotosDisplay, { items: photos, mode: "big", productName: "حراك", onOpen: noop }));
    expect(html).toContain("data-photos-display=\"big\"");
    expect(count(html, "data-photo-main")).toBe(1);
    expect(count(html, 'role="tab"')).toBe(3);
    expect(html).toContain("/api/files/file-a1/thumb?w=720");
    expect(html).toContain("/api/files/file-a2/thumb?w=160");
    for (const word of [dict["media.copy"], dict["media.download"], dict["media.share"], dict["chatui.pick.send_chat"], dict["media.remove"]]) expect(html).not.toContain(word!);
  });

  it("the photos as a grid: every photo is one tap target and nothing else", () => {
    const html = inApp(createElement(PhotosDisplay, { items: photos, mode: "grid", productName: "حراك", onOpen: noop }));
    expect(count(html, "<button")).toBe(3);
    expect(count(html, "<img")).toBe(3);
  });

  it("the feedback story: one bar per item and the tap zones — start back, end forward, the middle opens", () => {
    const html = inApp(createElement(FeedbackDisplay, { items: feedback, mode: "story", selecting: false, selected: [], onToggle: noop, onOpen: noop }));
    expect(count(html, "<span class=\"h-1 flex-1")).toBe(4);
    for (const mark of ["data-story-prev", "data-story-next", "data-story-open", "data-story-expand"]) expect(html).toContain(mark);
    expect(count(html, "<img")).toBe(1);
    expect(html).toMatch(/data-story-prev[^>]*>/);
    expect(html).toMatch(/class="[^"]*start-0[^"]*"[^>]*data-story-prev/);
    expect(html).toMatch(/class="[^"]*end-0[^"]*"[^>]*data-story-next/);
  });

  it("the masonry never crops a screenshot: every picture is drawn whole and takes its own shape", () => {
    const html = inApp(createElement(FeedbackDisplay, { items: feedback, mode: "masonry", selecting: false, selected: [], onToggle: noop, onOpen: noop }));
    expect(count(html, "<img")).toBe(4);
    expect(html).not.toContain("object-cover");
    expect(count(html, "object-contain")).toBe(4);
    expect(count(html, "aspect-ratio")).toBe(4);
    expect(html).toContain("break-inside-avoid");
  });

  it("the select mode draws a tick on every picture and marks the chosen ones", () => {
    const html = inApp(createElement(FeedbackDisplay, { items: feedback, mode: "masonry", selecting: true, selected: ["b2"], onToggle: noop, onOpen: noop }));
    expect(count(html, "data-tick=")).toBe(4);
    expect(count(html, 'data-tick="on"')).toBe(1);
    const plain = inApp(createElement(FeedbackDisplay, { items: feedback, mode: "list", selecting: false, selected: [], onToggle: noop, onOpen: noop }));
    expect(plain).not.toContain("data-tick=");
  });

  it("the products: the cover-flow by default holds a card for every sheet; the grid and the list show the photo, or a quiet placeholder", () => {
    const flow = inApp(createElement(ProductsDisplay, { sheets, mode: "flow", canEdit: false }));
    expect(flow).toContain("data-cover-flow");
    expect(count(flow, "data-cf-i=")).toBe(2);
    expect(flow).toContain('aria-roledescription="carousel"');
    expect(flow).toContain("/api/files/cover-1/thumb?w=360");
    for (const mode of ["grid", "list"] as const) {
      const html = inApp(createElement(ProductsDisplay, { sheets, mode, canEdit: false }));
      expect(html).toContain(`data-products-display="${mode}"`);
      expect(html).toContain("/api/files/cover-1/thumb");
      expect(html).toContain(dict["knowledge.no_photo"]!);
      expect(html).toContain("/knowledge/s1");
      expect(html).toContain("/knowledge/s2");
    }
  });
});

describe("the sheet, in the order of the drawing", () => {
  const view = read("src/components/knowledge/sheet-view.tsx");
  const at = (needle: string) => {
    const i = view.indexOf(needle);
    expect(i, needle).toBeGreaterThan(-1);
    return i;
  };
  it("photos → name, category, badges → tagline → price chips → copy buttons → caution → questions → sections → feedback last", () => {
    const order = [
      at("<SheetPhotos"),
      at('<h1 className="text-xl font-bold">{sheet.name}</h1>'),
      at("{data?.tagline ? <p"),
      at('aria-label={t("knowledge.price")}'),
      at('t("knowledge.copy_offer")'),
      at('t("knowledge.copy_all")'),
      at('t("knowledge.send_sheet")'),
      at('t("knowledge.caution_title")'),
      at('t("knowledge.faq")'),
      at("data?.sections.map("),
      at("<SheetFeedback"),
    ];
    expect([...order].sort((a, b) => a - b)).toEqual(order);
    // nothing is drawn after the feedback but the chat picker
    const after = view.slice(at("<SheetFeedback"));
    expect(after).not.toMatch(/<section|<Button/);
  });
  it("«no price in the orders system» is said once: the price box says it, the offer button does not repeat it", () => {
    // the warning line and its fix are drawn in ONE place (the other mention of the key is a toast, not a second line on the screen)
    expect(count(view, "`⚠️ ${t(\"knowledge.no_price\")}`")).toBe(1);
    expect(count(view, "`🔧 ${t(\"knowledge.no_price_fix\")}`")).toBe(1);
  });
  it("the tools of reviewing are not in the reading view; they are in the editor", () => {
    const reading = [read("src/components/knowledge/sheet-media.tsx"), view, read("src/components/knowledge/display/feedback-display.tsx"), read("src/components/knowledge/display/photos-display.tsx")].join("\n");
    for (const tool of ["media.remove", "media.add_photo", "media.add_feedback", "media.make_cover", "type=\"file\"", "apiDelete", "method: \"PATCH\""]) expect(reading, tool).not.toContain(tool);
    const editor = read("src/components/knowledge/media-editor.tsx");
    for (const tool of ["media.remove", "media.add_photo", "media.add_feedback", "media.make_cover", "/media/order"]) expect(editor, tool).toContain(tool);
    expect(read("src/components/knowledge/sheet-editor.tsx")).toContain("<MediaEditor");
  });
  it("there is no consent or approval step anywhere in the sheet's screens: none of its words, no state filter, no approve call", () => {
    const files = ["sheet-media", "media-editor", "sheet-view", "display/feedback-display"].map((f) => read(`src/components/knowledge/${f}.tsx`)).join("\n");
    for (const gone of ["media.consent", "media.approve", "media.unapprove", "media.not_offered", "media.pending_note", "f.state", "approve:", "consent"]) expect(files, gone).not.toContain(gone);
    const words = read("src/lib/i18n/ar.knowledge-media.json");
    for (const gone of ["الزبون موافق ننشرها", "اعتمدي\"", "شيلي الاعتماد", "ما بتنعرض لحدا قبل الموافقة والاعتماد"]) expect(words, gone).not.toContain(gone);
    // the cover tool and «covered» stay: the picture is painted over in the browser and the server still refuses an uncovered upload
    expect(read("src/components/knowledge/media-editor.tsx")).toContain('form.set("covered", "1")');
    expect(read("src/server/services/knowledge-media.ts")).toContain("knowledge.media.e.cover_first");
  });
  it("ONE row of buttons, in the viewer, for the current picture; none under any picture", () => {
    const users = ["sheet-media", "display/photos-display", "display/feedback-display", "display/products-display", "display/cover-flow"].map((f) => read(`src/components/knowledge/${f}.tsx`));
    expect(users.filter((s) => s.includes("<CurrentPictureActions")).length).toBe(1 + 0); // sheet-media draws it twice (photos, feedback), inside a Lightbox each time
    const media = read("src/components/knowledge/sheet-media.tsx");
    expect(count(media, "<CurrentPictureActions")).toBe(2);
    expect(count(media, "<Lightbox")).toBe(2);
    expect(media.match(/<CurrentPictureActions/g)!.length).toBe(media.match(/actions=\{\(i\) => <CurrentPictureActions/g)!.length);
  });
});

describe("the sentences and the rules of the code", () => {
  const FILES = ["sheet-media", "media-editor", "sheet-view", "knowledge-view", "knowledge-settings-card", "display/mode-switcher", "display/cover-flow", "display/lightbox", "display/photos-display", "display/feedback-display", "display/products-display", "display/media-actions"].map((f) => read(`src/components/knowledge/${f}.tsx`));
  it("every static key the screens print exists", () => {
    const keys = FILES.flatMap((src) => [...src.matchAll(/\bt\("([A-Za-z_.]+)"/g)].map((m) => m[1]!));
    expect(keys.length).toBeGreaterThan(60);
    expect([...new Set(keys)].filter((k) => !dict[k])).toEqual([]);
  });
  it("every mode, place and error has its sentence", () => {
    for (const p of PLACES) {
      expect(dict[`knowledge.display.${p}`], p).toBeTruthy();
      for (const m of MODES[p]) expect(dict[`knowledge.mode.${m}`], m).toBeTruthy();
    }
    expect(dict["knowledge.media.e.order"]).toBeTruthy();
    expect(dict["knowledge.mode.flow"]).toBe("دوّار");
    expect(dict["knowledge.mode.big"]).toBe("كبيرة + شريط");
    expect(dict["knowledge.mode.story"]).toBe("ستوري");
    expect(dict["knowledge.mode.masonry"]).toBe("شلال");
  });
  it("the cover-flow moves with transform and opacity only, from one animation-frame loop, and respects reduced motion", () => {
    const flow = read("src/components/knowledge/display/cover-flow.tsx");
    expect(flow).toContain("requestAnimationFrame");
    expect(flow).toContain("prefers-reduced-motion");
    expect(flow).toContain("touch-pan-y");
    // nothing is laid out again while it moves: no layout properties are written in the loop
    const loop = flow.slice(flow.indexOf("const apply = useCallback"), flow.indexOf("const loop = useCallback"));
    for (const prop of ["style.width", "style.height", "style.left", "style.top", "offsetWidth", "getBoundingClientRect"]) expect(loop, prop).not.toContain(prop);
    const lib = read("src/lib/knowledge/cover-flow-math.ts");
    expect(lib).not.toMatch(/\bwidth\b.*px/);
  });
  it("the viewer closes by a pull down, zooms by pinch and double tap, and locks the page behind it", () => {
    const lb = read("src/components/knowledge/display/lightbox.tsx");
    for (const needle of ["judgeGesture", "pinchScale", "isDoubleTap", "document.body.style.overflow", "role=\"dialog\"", "Escape"]) expect(lb, needle).toContain(needle);
  });
  it("no colour is written by hand and no dependency is added for the carousel", () => {
    for (const src of FILES) expect(src).not.toMatch(/#[0-9a-fA-F]{6}\b|rgb\(|\bbg-(?:white|black)\b|\bslate-|\bgray-/);
    const pkg = JSON.parse(read("package.json")) as { dependencies: Record<string, string> };
    expect(Object.keys(pkg.dependencies).filter((d) => /swiper|embla|slick|flickity|glide|splide|keen|framer|react-spring|gsap/i.test(d))).toEqual([]);
  });
});
