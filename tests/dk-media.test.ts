import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { tabSlideFrames } from "@/lib/chat/v2/desktop/tab-slide";

/** Area 4: the shared media's tabs on a computer. */
const read = (p: string) => readFileSync(path.resolve(__dirname, "..", p), "utf8").replace(/\r\n/g, "\n");
const css = read("src/app/desktop.css");
const tabs = read("src/components/chat/v2/info/info-tabs.tsx");

describe("a change of tab", () => {
  it("at «med» brings the next list from the left of a right-to-left page, 24 px with a fade, and sends the old one the other way", () => {
    expect(tabSlideFrames("med", "next", true, 344)).toEqual({
      incoming: [{ transform: "translateX(-24px)", opacity: 0 }, { transform: "translateX(0px)", opacity: 1 }],
      outgoing: [{ transform: "translateX(0px)", opacity: 1 }, { transform: "translateX(24px)", opacity: 0 }],
    });
    expect(tabSlideFrames("med", "prev", true, 344)!.incoming[0]).toEqual({ transform: "translateX(24px)", opacity: 0 });
    expect(tabSlideFrames("med", "next", false, 344)!.incoming[0]).toEqual({ transform: "translateX(24px)", opacity: 0 });
  });
  it("at «max» slides the whole width without fading, and at «min» does nothing", () => {
    expect(tabSlideFrames("max", "next", true, 344)).toEqual({
      incoming: [{ transform: "translateX(-344px)" }, { transform: "translateX(0px)" }],
      outgoing: [{ transform: "translateX(0px)" }, { transform: "translateX(344px)" }],
    });
    expect(tabSlideFrames("min", "next", true, 344)).toBeNull();
  });
});

describe("the computer's tabs", () => {
  it("slide one chip under the chosen tab, and only the computer's panel asks for it", () => {
    expect(tabs).toContain("const chip = useSlidingChip(list, desk);");
    expect(css).toContain("transition: clip-path var(--dk-slide);");
  });
  it("wait with a ring that turns once a second, still when nothing may move; the phone keeps its own words", () => {
    expect(tabs).toContain("query.isPending && desk ?");
    expect(css).toContain("animation: dk-turn 1s linear infinite;");
    expect(css).toContain('html:is([data-dk-motion="min"], [data-fx-off~="transitions"]) [data-info-desk] [data-dk-spinner] {');
  });
  it("draw the pictures in three columns 1 px apart that fade in as they arrive, with the video's length at the top left", () => {
    expect(css).toContain("[data-info-desk] [data-info-media-grid] {\n    gap: 1px;");
    expect(css).toContain("[data-info-desk] [data-info-media-grid] img[data-loaded] {");
    expect(css).toContain("background: rgb(0 0 0 / 0.25);");
    expect(tabs).toContain('data-info-length=""');
  });
  it("only style what the computer's panel draws", () => {
    const area = css.slice(css.indexOf("part 2, area 4"), css.indexOf("part 2, area 5"));
    for (const selector of area.match(/^ {2}[^ @}\n][^{}]*\{/gm) ?? []) {
      if (selector.trim() === "to {") continue;
      expect(selector).toContain("[data-info-desk]");
    }
  });
});
