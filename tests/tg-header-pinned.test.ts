import { readFileSync } from "node:fs";
import path from "node:path";
import React from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { PinLine } from "@/components/chat/v2/pane/pinned-bar";

const read = (p: string) => readFileSync(path.resolve(__dirname, "..", p), "utf8");
const header = read("src/components/chat/v2/pane/pane-header.tsx");
const bar = read("src/components/chat/v2/pane/pinned-bar.tsx");

/** Telegram parity, PR 5 (docs/telegram-parity/gap: H-01, H-02, H-07, H-08, P-01, P-04, P-06..P-10). */
describe("the pinned bar's mark", () => {
  const html = (count: number, index: number) => renderToStaticMarkup(React.createElement(PinLine, { count, index }));
  it("is up to three segments, the current one in the accent and the others at 30 %", () => {
    expect((html(1, 0).match(/data-pin-seg/g) ?? []).length).toBe(1);
    expect((html(2, 1).match(/data-pin-seg/g) ?? []).length).toBe(2);
    expect((html(9, 4).match(/data-pin-seg/g) ?? []).length).toBe(3);
    expect(html(9, 0)).toMatch(/data-pin-seg="on" class="[^"]*bg-accent"[^>]*>.*data-pin-seg="off" class="[^"]*bg-accent\/30"/);
    // the last pin lights the last segment, a middle one the middle segment
    expect(html(9, 8).lastIndexOf('data-pin-seg="on"')).toBeGreaterThan(html(9, 8).indexOf('data-pin-seg="off"'));
    expect(html(9, 4)).toMatch(/off[^]*on[^]*off/);
  });
  it("is 3 wide and 32 high and fades in 250 ms", () => {
    expect(html(3, 0)).toContain("h-8 w-[3px]");
    expect(html(3, 0)).toContain("duration-[250ms]");
  });
});

describe("the phone header and the pinned bar", () => {
  it("title 17.5 bold, line under it 13.5, picture 42, icons 24", () => {
    expect(header).toContain("max-md:text-[17.5px] max-md:font-bold");
    expect(header).toContain("max-md:text-[13.5px]");
    expect(header).toContain("max-md:size-[42px]");
    expect(header).toContain('<Search aria-hidden="true" className="size-5 max-md:size-6" />');
  });
  it("the bar is 48 high, its title 14 medium, its message line muted; one pin = only the ✕, several = only the list button", () => {
    expect(bar).toContain("max-md:min-h-12");
    expect(bar).toContain("max-md:text-sm max-md:font-medium");
    expect(bar).toContain('"max-md:text-fg-muted"');
    expect(bar).toContain("{!phone || shown.length > 1 ? (");
    expect(bar).toContain("canUnpinAll && conversationId && shown.length === 1");
  });
});
