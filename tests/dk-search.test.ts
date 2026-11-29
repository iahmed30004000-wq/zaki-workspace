import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

/** The computer's search (the reference 5.3, movements 8 and 9). */
const read = (p: string) => readFileSync(path.resolve(__dirname, "..", p), "utf8").replace(/\r\n/g, "\n");
const css = read("src/app/desktop.css");
const header = read("src/components/chat/v2/list/list-header.tsx");
const column = read("src/components/chat/v2/list/chat-list-column.tsx");

describe("entering the search on a computer", () => {
  it("turns the «☰» into a way back and puts the folders away; the phone has none of it", () => {
    expect(header).toContain('data-dk-lead={searching.open ? "back" : "menu"}');
    expect(header).toContain("onFocus={searching?.onEnter}");
    expect(column).toContain('const dkSearching = !tall && !rail && (searchOpen || query !== "");');
    expect(css).toContain('[data-chat-list="column"] [data-dk-searching] :is([data-chat-folders], [data-chat-folders-bar]) {\n    display: none;');
  });
  it("leaves by «back», by Esc with nothing typed, or by opening a chat", () => {
    expect(header).toContain('} else if (event.key === "Escape" && searching?.open) {');
    expect(column).toContain("useEffect(() => setSearchOpen(false), [selectedId]);");
  });
  it("turns in 250, brings the rows in from 110% and the folders back from 95% in 150, and stands still at «min»", () => {
    expect(css).toContain("animation: dk-lead 250ms ease;");
    expect(css).toContain("animation: dk-zoom-in 150ms ease;");
    expect(css).toContain("animation: dk-zoom-back 150ms ease;");
    expect(css).toContain('html:is([data-dk-motion="min"], [data-fx-off~="transitions"]) [data-chat-list="column"] [data-dk-lead] > * {\n    animation: none;');
  });
});
