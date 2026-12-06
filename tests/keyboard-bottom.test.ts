import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { keyboardReadingOf, MIN_KEYBOARD_PX, sameReading, SETTLE_FRAMES } from "@/lib/chat/v2/phone/keyboard";

/**
 * A3 — the bottom of the phone while the keyboard is up. The composer must sit exactly on the keyboard (no gap, no double margin), the tab bars step
 * aside, and when the keyboard goes the composer returns without a jump.
 */
const ROOT = path.resolve(__dirname, "..");
const read = (p: string) => readFileSync(path.join(ROOT, p), "utf8");

describe("what the page can know about the keyboard", () => {
  const base = { layoutHeight: 800, viewportHeight: 800, viewportTop: 0, baselineHeight: 800, editable: false };

  it("a keyboard that slides OVER the page (an iPhone): open, and padded by exactly what it hides", () => {
    expect(keyboardReadingOf({ ...base, viewportHeight: 500, editable: true })).toEqual({ open: true, inset: 300 });
  });

  it("the page scrolled up by the browser to show the field: nothing is hidden any more, so nothing is padded — but the keyboard is not 'closed' by it", () => {
    const r = keyboardReadingOf({ ...base, viewportHeight: 500, viewportTop: 300, editable: true });
    expect(r.inset).toBe(0);
  });

  it("a keyboard that RESIZES the page (Chrome on Android): open, with nothing to pad", () => {
    expect(keyboardReadingOf({ layoutHeight: 500, viewportHeight: 500, viewportTop: 0, baselineHeight: 800, editable: true })).toEqual({ open: true, inset: 0 });
  });

  it("a window that shrinks while nobody types (a toolbar, a rotation) is not a keyboard", () => {
    expect(keyboardReadingOf({ layoutHeight: 500, viewportHeight: 500, viewportTop: 0, baselineHeight: 800, editable: false })).toEqual({ open: false, inset: 0 });
  });

  it("a change smaller than a keyboard (the address bar folding) is nothing", () => {
    expect(keyboardReadingOf({ ...base, layoutHeight: 800 - MIN_KEYBOARD_PX + 1, viewportHeight: 800 - MIN_KEYBOARD_PX + 1, editable: true }).open).toBe(false);
    expect(keyboardReadingOf({ ...base, viewportHeight: 800 - MIN_KEYBOARD_PX + 1, editable: true })).toEqual({ open: false, inset: 0 });
  });

  it("two readings are the same only if both the state and the padding are", () => {
    expect(sameReading({ open: true, inset: 300 }, { open: true, inset: 300 })).toBe(true);
    expect(sameReading({ open: true, inset: 300 }, { open: true, inset: 0 })).toBe(false);
  });
});

describe("the hook", () => {
  const hook = read("src/lib/chat/v2/phone/use-keyboard-inset.ts");
  it("publishes <html data-keyboard=open> and removes it when it stops", () => {
    expect(hook).toContain('root.setAttribute(KEYBOARD_ATTR, "open")');
    expect(hook).toContain("root.removeAttribute(KEYBOARD_ATTR)");
  });
  it("applies a reading only after it held for more than one frame (the half-way state of an opening keyboard never reaches the screen)", () => {
    expect(SETTLE_FRAMES).toBeGreaterThanOrEqual(2);
    expect(hook).toContain("held >= SETTLE_FRAMES");
  });
  it("also listens to the focus and to the window's own resize, not only to the visual viewport", () => {
    for (const event of ['window.addEventListener("resize"', 'document.addEventListener("focusin"', 'document.addEventListener("focusout"']) expect(hook).toContain(event);
  });
});

describe("what the bottom of the page does while the keyboard is up", () => {
  it("the app frame runs the hook on a phone, for every screen (the search field of the list too)", () => {
    const shell = read("src/components/app-shell.tsx");
    expect(shell).toContain("useKeyboardInset(desktop === false)");
  });
  it("the margin the shell keeps for the home indicator and the bars goes (the keyboard sits on it), by a rule on the column of `main`", () => {
    const css = read("src/app/globals.css");
    expect(css).toMatch(/html\[data-keyboard="open"\] div:has\(> #zk-main\) \{\s*padding-bottom: 0;/);
  });
  it("the composer drops its own home-indicator margin on a browser that resizes the page too", () => {
    expect(read("src/components/chat/v2/pane/seams/composer-host.tsx")).toContain("[html[data-keyboard=open]_&]:pb-3");
  });
  it("both bottom bars are hidden while the keyboard is up (no bar floating above it)", () => {
    expect(read("src/components/shell/telegram-tab-bar.tsx")).toContain("[html[data-keyboard=open]_&]:hidden");
    expect(read("src/components/shell/bottom-nav.tsx")).toContain("[html[data-keyboard=open]_&]:hidden");
  });
  it("the padding that carries the composer eases (150 ms, off under reduced motion), so it neither jumps up nor drops", () => {
    const css = read("src/app/globals.css");
    expect(css).toMatch(/\[data-chat-phone-screen\] \{\s*transition: padding-bottom 150ms ease-out;/);
    expect(css).toMatch(/prefers-reduced-motion: reduce\) \{\s*\[data-chat-phone-screen\] \{\s*transition: none;/);
  });
});
