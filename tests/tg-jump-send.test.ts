import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

const read = (p: string) => readFileSync(path.resolve(__dirname, "..", p), "utf8").replace(/\r\n/g, "\n");
const desktop = read("src/app/desktop.css");
const phone = read("src/app/tg-phone.css");
const floating = read("src/components/chat/v2/pane/floating.tsx");
const scroll = read("src/lib/chat/v2/desktop/chat-scroll.ts");

/** Telegram parity, PR 3 (docs/telegram-parity/gap: K-08, S-01, S-03, S-04, S-08, S-09). CSS has no render test: the rules are pinned by their text. */
describe("the send button and the «to the newest» button", () => {
  it("the desktop send button is as big as the microphone: the rule reaches it inside SendMenu's wrapper", () => {
    expect(desktop).toContain('[data-chat-shell="desktop"] [data-composer-row] button[data-composer-face] {\n    width: 40px;');
    expect(desktop).not.toContain('[data-composer-row] > button[data-composer-face] {\n    width: 40px;');
  });

  it("on a computer the button stands at the end of the 720 column, not at the pane's far edge", () => {
    expect(desktop).toContain("inset-inline-end: max(12px, calc((100% - var(--dk-column)) / 2 + 12px));");
  });

  it("on the phone it is a 44 circle with the words hidden, the count a 23-high pill, and 10 between the two buttons", () => {
    expect(phone).toMatch(/\[data-tg-phone\] \[data-jump-buttons\] > button \{\s+width: 44px;\s+height: 44px;/);
    expect(phone).toContain("height: 23px;");
    expect(phone).toContain("[data-tg-phone] [data-jump-buttons] [data-jump-words]");
    expect(floating).toContain("max-md:gap-2.5");
  });

  it("on the phone it rises 80 and grows from .7 in 280 ms, and leaves the same way, unless motion is off", () => {
    expect(phone).toContain("animation: zk-jump-in 280ms cubic-bezier(0, 0, 0.2, 1);");
    expect(phone).toContain("transform: translateY(80px) scale(0.7);");
    expect(phone).toContain('html:not([data-fx-off~="transitions"]) [data-tg-phone] [data-jump-buttons][data-leaving]');
    // the lingering that lets it leave is no longer a computer-only thing
    expect(scroll).toContain("anywhere = false");
    expect(floating).toContain("DK_SCROLL.jumpMs, true)");
  });
});
