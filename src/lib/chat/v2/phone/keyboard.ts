/**
 * C2.8 / A3 — how much of the bottom of the page the on-screen keyboard covers, so the composer can sit above it (the hook is `use-keyboard-inset.ts`).
 *
 * Two kinds of browser: one resizes the page's content when the keyboard opens (Chrome on Android with `interactiveWidget: "resizes-content"`, set in
 * `src/app/layout.tsx`), so the visible area is the whole window and the answer is 0 — nothing is added; the other slides the keyboard OVER the page
 * (Safari on an iPhone), so the visual viewport is shorter than the window and what is missing is the keyboard.
 */

/** A change smaller than this is the address bar folding or a toolbar, not a keyboard. */
export const MIN_KEYBOARD_PX = 80;

export function keyboardInsetOf({ layoutHeight, viewportHeight, viewportTop }: { layoutHeight: number; viewportHeight: number; viewportTop: number }): number {
  const hidden = layoutHeight - viewportHeight - viewportTop;
  return Number.isFinite(hidden) && hidden >= MIN_KEYBOARD_PX ? Math.round(hidden) : 0;
}

export interface KeyboardReading {
  /** is the keyboard up (either kind)? */
  open: boolean;
  /** the height to pad the bottom by: only where the keyboard slides OVER the page, 0 where the page itself was resized */
  inset: number;
}

/**
 * A3 — the whole answer. `baselineHeight` is the tallest window the page has had (the keyboard-less height); `editable` says a text field has the focus (a
 * window that shrinks with no field to type in is a toolbar or a rotation, not a keyboard). A page the browser RESIZED has an open keyboard with nothing to
 * pad (but the home-indicator margin must go: the keyboard sits on it), a page the keyboard slid OVER has both.
 */
export function keyboardReadingOf(m: { layoutHeight: number; viewportHeight: number; viewportTop: number; baselineHeight: number; editable: boolean }): KeyboardReading {
  const inset = keyboardInsetOf(m);
  if (inset > 0) return { open: true, inset };
  const shrunk = m.baselineHeight - m.layoutHeight;
  return { open: m.editable && Number.isFinite(shrunk) && shrunk >= MIN_KEYBOARD_PX, inset: 0 };
}

/** Two readings that say the same thing (the keyboard animates: its first and last frames are what matters, and a frame in between must not jump the page). */
export const sameReading = (a: KeyboardReading, b: KeyboardReading): boolean => a.open === b.open && a.inset === b.inset;

/** The frames a new reading must hold before it is applied (the visual viewport's `resize` and `scroll` of one keyboard arrive in different frames on iOS). */
export const SETTLE_FRAMES = 2;
