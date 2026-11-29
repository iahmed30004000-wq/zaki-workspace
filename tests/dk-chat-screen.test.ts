import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

/** The conversation on a computer (the reference «تفكيك تيليجرام ويب», 5.6, 5.8, 5.9; movements 14, 16, 17 and 20). */
const read = (p: string) => readFileSync(path.resolve(__dirname, "..", p), "utf8").replace(/\r\n/g, "\n");
const css = read("src/app/desktop.css");
const bubble = read("src/components/chat/v2/message-bubble.tsx");
const part = css.slice(css.indexOf("the conversation on a computer (the reference 5.6"));

describe("the bubble", () => {
  it("is 15 round, 5 8 6 inside, at most 480, with 6 where it touches its run and a tail on the last", () => {
    expect(part).toContain("max-width: min(480px, 100%);\n    padding: 5px 8px 6px;\n    border-radius: 15px;");
    expect(part).toContain("border-start-end-radius: 6px;");
    expect(part).toContain("width: 9px;\n    height: 18px;");
    for (const mark of ['"data-run-first"', '"data-run-last"', '"data-mentions-me"', '"data-dk-menu-open"']) expect(bubble).toContain(mark);
  });
});

describe("the movements of the conversation", () => {
  it("opens the menu over a darker band, then pops the reactions after 140", () => {
    expect(part).toContain("opacity: 0.55;\n    animation: dk-band 200ms ease-out;");
    expect(part).toContain("animation: dk-react 200ms ease-out 140ms backwards;");
  });
  it("grows the send arrow 400, opens the reply line 150 and the emoji card 200", () => {
    expect(part).toContain("animation: dk-send 400ms cubic-bezier(0.25, 1, 0.5, 1);");
    expect(part).toContain("animation: dk-reply 150ms ease-out;");
    expect(part).toContain("animation: dk-emoji 200ms cubic-bezier(0.2, 0, 0.2, 1);");
  });
  it("stands still at «min» and when the device asks for less", () => {
    expect(part).toContain('html:is([data-dk-motion="min"], [data-fx-off~="transitions"]) [data-chat-shell="desktop"] [data-emoji-popover] {\n    animation: none;');
    expect(part).toContain("@media (prefers-reduced-motion: reduce) {");
  });
});
