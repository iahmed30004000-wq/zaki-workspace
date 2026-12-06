import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

/** The computer's popup menus, windows and purple night (the reference «تفكيك تيليجرام ويب», 3, 5.2, 5.10, movements 10, 11, 22, 23). */
const read = (p: string) => readFileSync(path.resolve(__dirname, "..", p), "utf8").replace(/\r\n/g, "\n");
const css = read("src/app/desktop.css");
const S = 'html:has([data-chat-shell="desktop"])';

describe("a popup menu", () => {
  it("is a 216 bubble, 27 round, seen through at 73 with a 10 blur, its lines 32 and 12 round", () => {
    expect(css).toContain(`${S} .zk-menu {\n    min-width: 216px;\n    padding: 4px;\n    border: 0;\n    border-radius: 27px;\n    background: rgb(var(--surface-1) / 0.73);`);
    expect(css).toContain("backdrop-filter: blur(10px);");
    expect(css).toContain("min-height: 32px;\n    padding-block: 4px;");
  });
  it("grows from 85% in 150 and leaves in 200", () => {
    expect(css).toContain("animation: dk-menu-in var(--dk-menu-in) both;");
    expect(css).toContain("animation: dk-menu-out var(--dk-menu-out) both;");
    expect(css).toContain("--dk-menu-in: 150ms cubic-bezier(0.2, 0, 0.2, 1);");
    expect(css).toContain("--dk-menu-out: 200ms ease-in;");
  });
});

describe("a window", () => {
  it("is 55 round (a form 32), over a 25% dim, its buttons words", () => {
    expect(css).toContain("background: rgb(0 0 0 / 0.25);");
    expect(css).toContain("border-radius: 55px;");
    expect(css).toContain("max-width: 384px;");
    expect(read("src/components/ui/dialog.tsx")).toContain('data-dialog-footer=""');
  });
  it("comes down 20 into place and goes on down as it leaves, one movement each way", () => {
    expect(css).toContain("transform: translateY(-20px);");
    expect(css).toContain("animation: dk-window-in 200ms ease both;");
    expect(css).toContain("animation: dk-window-out 200ms ease both;");
  });
  it("moves nothing at «min» or when the device asks for less", () => {
    expect(css).toContain('html:is([data-dk-motion="min"], [data-fx-off~="transitions"]):has([data-chat-shell="desktop"]) :is(.zk-menu, .zk-pop, .zk-fade)[data-state] {\n    animation: none;');
  });
});

describe("the purple night", () => {
  it("colours only the three plain dark looks, and only on the chat's pages", () => {
    expect(css).toContain('html:is([data-theme="night"], [data-theme="tg-night"], [data-theme="blue-night"]):has([data-chat-shell="desktop"]) {\n    --accent: 135 116 225;');
    expect(css).not.toContain('[data-theme="neon-coast"]):has([data-chat-shell="desktop"])');
  });
  it("draws no wallpaper of its own any more: the library's shared rule (globals.css) paints the page, so the old doodles are gone", () => {
    expect(css).not.toContain("data-chat-wallpaper-chosen");
    expect(css).not.toContain("doodles.svg");
  });
});

describe("a change of folder", () => {
  it("slides the next rows 24 on a computer only, and pops the counters in", () => {
    const column = read("src/components/chat/v2/list/chat-list-column.tsx");
    expect(column).toContain("useDkFolderSlide(folders.findIndex((f) => f.key === folder), dkRows, !tall);");
    expect(read("src/lib/chat/v2/desktop/folder-slide.ts")).toContain('tabSlideFrames("med",');
    expect(css).toContain("animation: dk-badge 150ms ease-out;");
  });
});
