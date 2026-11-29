import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

/** The settings on a computer (the reference «تفكيك تيليجرام ويب», 5.12). */
const css = readFileSync(path.resolve(__dirname, "..", "src/app/desktop.css"), "utf8").replace(/\r\n/g, "\n");
const part = css.slice(css.indexOf("the settings on a computer (the reference 5.12)"));

describe("the settings on a computer", () => {
  it("are round white cards: the list 40, a section 64 high and 27 round with a 30 tile, the picture 120", () => {
    expect(part).toContain("border-radius: 40px;");
    expect(part).toContain("min-height: 64px;\n    padding-inline: 12px 16px;\n    border-radius: 27px;");
    expect(part).toContain("width: 30px;\n    height: 30px;");
    expect(part).toContain("width: 120px;\n    height: 120px;");
  });
  it("only touch the settings frame, on a computer", () => {
    for (const selector of part.match(/^ {2}[^ @}\n][^{}]*\{/gm) ?? []) expect(selector).toContain("[data-settings-me]");
  });
});

describe("another section arrives", () => {
  it("comes 24 from the side with a fade (300), and its box is a new one for each section so it plays again", () => {
    expect(part).toContain("animation: dk-sub-page 300ms cubic-bezier(0.25, 1, 0.5, 1) backwards;");
    expect(part).toContain("transform: translateX(-24px);");
    const page = readFileSync(path.resolve(__dirname, "..", "src/app/(app)/settings/me/[section]/page.tsx"), "utf8");
    expect(page.split("<div key={section} data-settings-section={section}").length).toBe(3);
  });
});
