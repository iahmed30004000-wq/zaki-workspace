import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { DK_SCROLL, easeOut, glideStart } from "@/lib/chat/v2/desktop/chat-scroll";
import { DK_RIPPLE_ON } from "@/lib/chat/v2/desktop/ripple";

/** Areas 6 and 7: scrolling a conversation, and what the pointer and the press do on a computer. */
const read = (p: string) => readFileSync(path.resolve(__dirname, "..", p), "utf8").replace(/\r\n/g, "\n");
const css = read("src/app/desktop.css");
const floating = read("src/components/chat/v2/pane/floating.tsx");
const view = read("src/components/chat/v2/pane/message-viewport.tsx");

describe("the way down to the newest message", () => {
  it("glides from where it is when it is near, and from one screen away when it is more than two screens", () => {
    expect(glideStart(1000, 2000, 600)).toBe(1000);
    expect(glideStart(0, 5000, 600)).toBe(4400);
  });
  it("takes 400 and slows at its end", () => {
    expect(DK_SCROLL.glideMs).toBe(400);
    expect(easeOut(0)).toBe(0);
    expect(easeOut(1)).toBe(1);
    expect(easeOut(0.5)).toBeGreaterThan(0.5);
  });
  it("is the computer's: the phone keeps the list's own slide", () => {
    expect(view).toContain("if (box && dkMoves()) glideToEnd(box, () => v.scrollToBottom());");
    expect(view).toContain("else v.scrollToBottom(true);");
  });
});

describe("the day and the button", () => {
  it("keeps the day 800 on a computer and what the screen had on a phone", () => {
    expect(DK_SCROLL.dayStayMs).toBe(800);
    expect(view).toContain("setTimeout(() => setScrolling(false), dayStayMs(STICKY_DATE_MS))");
  });
  it("draws the day white on green, 15 and 500, radius 15", () => {
    expect(css).toContain("padding: 3px 8px;\n    border: 0;\n    border-radius: 15px;\n    background: var(--dk-date-pill);");
    expect(css).toContain("--dk-date-pill: rgb(106 161 90 / 0.85);");
  });
  it("is a white circle of 48 that rises 72 and leaves the way it came", () => {
    expect(floating).toContain("useLingering(props.down.show || props.mentions.show ? props : null, DK_SCROLL.jumpMs, true)");
    expect(css).toContain("width: 48px;\n    height: 48px;\n    min-height: 48px;");
    expect(css).toContain("box-shadow: 0 1px 2px rgb(114 114 114 / 0.25);");
    expect([DK_SCROLL.jumpRisePx, DK_SCROLL.jumpMs]).toEqual([72, 250]);
    expect(css).toContain("transform: translateY(72px);");
  });
});

describe("under the pointer and the press", () => {
  it("ripples on the computer's rows and buttons, and not on the tiles of pictures", () => {
    for (const part of ["[data-pane-header] button", "[data-jump-buttons] button", "[data-info-desk] [data-info-head] > button", "[data-chat-list] [data-chat-row]"]) expect(DK_RIPPLE_ON).toContain(part);
    expect(DK_RIPPLE_ON).not.toContain("data-info-media");
  });
  it("shows the hand on everything that can be pressed", () => {
    expect(css).toContain("cursor: pointer;\n  }\n  /* a round button's grey comes and goes in 200");
  });
});
