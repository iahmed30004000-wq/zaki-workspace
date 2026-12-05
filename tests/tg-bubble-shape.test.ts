import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

const read = (p: string) => readFileSync(path.resolve(__dirname, "..", p), "utf8").replace(/\r\n/g, "\n");
const phone = read("src/app/tg-phone.css");
const desktop = read("src/app/desktop.css");
const service = read("src/components/chat/v2/pane/service-rows.tsx");
const item = read("src/components/chat/message/message-item.tsx");

/** Telegram parity, PR 4 (docs/telegram-parity/gap: B-03, B-04, B-08, B-09, B-29..B-33). A stylesheet has no render test: its rules are pinned by their text. */
describe("the bubble's silhouette on the phone", () => {
  it("corners that touch a neighbour in a run are 6, on the author's side only", () => {
    expect(phone).toContain('[data-tg-phone] [data-message-row="other"] article[data-message-id]:not([data-run-first]) {\n    border-top-left-radius: min(var(--tg-bubble-radius, 17px), 6px);');
    expect(phone).toContain('[data-tg-phone] [data-message-row="mine"] article[data-message-id]:not([data-run-last]) {\n    border-bottom-right-radius: min(var(--tg-bubble-radius, 17px), 6px);');
  });
  it("the last bubble of a run draws the 9 by 18 tail in its own colour, on the side of its author", () => {
    expect(phone).toContain('[data-tg-phone] [data-message-row="other"] article[data-message-id][data-run-last]:not([data-mentions-me])::after {\n    left: -9px;\n    background: rgb(var(--bubble-in));');
    expect(phone).toContain('[data-tg-phone] [data-message-row="mine"] article[data-message-id][data-run-last]:not([data-mentions-me])::after {\n    right: -9px;\n    background: rgb(var(--bubble-out));');
    expect(phone).toContain("width: 9px;\n    height: 18px;");
  });
});

describe("ticks, the time and the pills", () => {
  it("the footer reads time then ticks on the desktop too", () => {
    expect(desktop).toContain('[data-chat-shell="desktop"] [data-message-row] [data-bubble-footer] {\n    direction: ltr;');
  });
  it("the ticks are two 12 px check icons, not a text glyph", () => {
    expect(item).toContain('import { Check } from "lucide-react"');
    expect(item).not.toContain('"✓✓"');
  });
  it("on the phone the service line, the day and the unread divider are 14 and the divider is a 40-high band", () => {
    expect(service).toContain("max-md:py-[7px] max-md:text-sm");
    expect(service).toContain("max-md:min-h-10 max-md:bg-surface-1 max-md:text-sm max-md:font-medium");
  });
});
