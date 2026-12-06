"use client";

import { useEffect, useState } from "react";
import { keyboardReadingOf, sameReading, SETTLE_FRAMES, type KeyboardReading } from "@/lib/chat/v2/phone/keyboard";

/** The page-level mark the stylesheets and the bars read: `<html data-keyboard="open">` while the keyboard is up (see the footer of the composer, the bottom bars). */
export const KEYBOARD_ATTR = "data-keyboard";

const editableFocused = (): boolean => {
  const el = typeof document === "undefined" ? null : document.activeElement;
  if (!(el instanceof HTMLElement)) return false;
  return el.isContentEditable || el instanceof HTMLTextAreaElement || (el instanceof HTMLInputElement && !["button", "checkbox", "radio", "range", "submit", "file", "image", "reset", "color"].includes(el.type));
};

/**
 * C2.8 / A3 — the height of the on-screen keyboard where the browser slides it OVER the page (0 where it resizes the page itself: nothing to add), and
 * `<html data-keyboard="open">` while a keyboard of either kind is up, so the bottom bars step aside and the composer drops the home-indicator margin the
 * keyboard now sits on. Reads `visualViewport` (resize and scroll) and the focus; a reading is applied only once it has held for `SETTLE_FRAMES` frames, so
 * the half-way state of an opening keyboard (the page already scrolled but not yet padded, or the reverse) never reaches the screen. Not listening at all
 * while `enabled` is false (a computer, a screen that is not a conversation).
 */
export function useKeyboardInset(enabled: boolean): number {
  const [inset, setInset] = useState(0);
  useEffect(() => {
    const viewport = typeof window !== "undefined" ? window.visualViewport : null;
    const root = typeof document !== "undefined" ? document.documentElement : null;
    if (!enabled || !viewport || !root) {
      setInset(0);
      return;
    }
    let frame = 0;
    let baseline = window.innerHeight;
    let applied: KeyboardReading = { open: false, inset: 0 };
    let pending: KeyboardReading | null = null;
    let held = 0;
    const measure = (): KeyboardReading => {
      const editable = editableFocused();
      // the keyboard-less height: whatever the window is while nothing is being typed (a rotation or a toolbar moves it), and never less than the tallest while typing
      baseline = editable ? Math.max(baseline, window.innerHeight) : window.innerHeight;
      return keyboardReadingOf({ layoutHeight: window.innerHeight, viewportHeight: viewport.height, viewportTop: viewport.offsetTop, baselineHeight: baseline, editable });
    };
    const apply = (reading: KeyboardReading) => {
      applied = reading;
      setInset(reading.inset);
      if (reading.open) root.setAttribute(KEYBOARD_ATTR, "open");
      else root.removeAttribute(KEYBOARD_ATTR);
    };
    const read = () => {
      frame = 0;
      const now = measure();
      if (sameReading(now, applied)) {
        pending = null;
        return;
      }
      held = pending && sameReading(pending, now) ? held + 1 : 1;
      pending = now;
      if (held >= SETTLE_FRAMES) {
        pending = null;
        apply(now);
        return;
      }
      frame = requestAnimationFrame(read);
    };
    const schedule = () => {
      if (!frame) frame = requestAnimationFrame(read);
    };
    apply(measure());
    viewport.addEventListener("resize", schedule);
    viewport.addEventListener("scroll", schedule);
    window.addEventListener("resize", schedule);
    document.addEventListener("focusin", schedule);
    document.addEventListener("focusout", schedule);
    return () => {
      viewport.removeEventListener("resize", schedule);
      viewport.removeEventListener("scroll", schedule);
      window.removeEventListener("resize", schedule);
      document.removeEventListener("focusin", schedule);
      document.removeEventListener("focusout", schedule);
      if (frame) cancelAnimationFrame(frame);
      root.removeAttribute(KEYBOARD_ATTR);
    };
  }, [enabled]);
  return inset;
}
