/**
 * C2.8 — the swipe from the START edge that goes back, as pure rules (the hook that listens to the finger is `use-edge-swipe.ts`).
 *
 * The finger must begin inside a thin strip along the START edge of the screen (the right edge in this right-to-left layout), so it never steals the
 * horizontal scrolling of a table or a picture in the middle of the page, and it must travel toward the inline END (inward, leftwards here) more than it
 * travels up or down. `rtl` is the page's direction, read by the caller (`document.documentElement.dir`), so the same rules hold in a left-to-right page.
 */

/** The strip along the start edge in which a swipe may begin. */
export const EDGE_PX = 24;
/** A pull this long goes back whatever its speed. */
export const COMMIT_PX = 72;
/** A pull at least this long goes back when it was quick (a flick)… */
export const FLICK_PX = 32;
/** …quicker than this many pixels per millisecond (Android: 3500 px/s on a 2.6-density screen, about 1.3 css px/ms). */
export const FLICK_PX_PER_MS = 1.3;
/** Movement under this decides nothing yet (a tap, a trembling finger). */
export const SLOP_PX = 10;
/** Sideways travel must beat vertical travel by this factor to be a swipe and not a scroll. */
export const SLOPE = 1.5;

export function atStartEdge(x: number, width: number, rtl: boolean): boolean {
  return rtl ? x >= width - EDGE_PX : x <= EDGE_PX;
}

/** How far the finger has gone toward the inline END since it started at `fromX` (negative: it went back toward the edge). */
export function inwardOf(fromX: number, x: number, rtl: boolean): number {
  return rtl ? fromX - x : x - fromX;
}

/** The screen follows the finger inward only: never outward past where it stands. */
export function dragOffset(inward: number): number {
  return inward > 0 ? inward : 0;
}

export type SwipeIntent = "undecided" | "swipe" | "scroll";

/** Once the finger has moved a little: is this the back swipe, or the page's own vertical scroll (or a drag the wrong way)? */
export function swipeIntent(inward: number, dy: number): SwipeIntent {
  const down = Math.abs(dy);
  if (Math.max(Math.abs(inward), down) < SLOP_PX) return "undecided";
  return inward > 0 && inward > down * SLOPE ? "swipe" : "scroll";
}

/** On release: does it go back? A long pull, or a short quick one; never a diagonal one, never one that went the wrong way. */
export function commitsBack({ inward, dy, ms, commitPx = COMMIT_PX }: { inward: number; dy: number; ms: number; commitPx?: number }): boolean {
  if (!(inward > 0) || !(inward > Math.abs(dy) * SLOPE)) return false;
  if (inward >= commitPx) return true;
  return inward >= FLICK_PX && inward / Math.max(ms, 1) >= FLICK_PX_PER_MS;
}

/** How long the screen takes to leave once it is let go: Android `max(200 / width × what is left, 50)` ms. */
export function leaveMs(width: number, dx: number): number {
  return Math.max((200 / Math.max(width, 1)) * Math.max(width - dx, 0), 50);
}

/** How long it takes to come back when it is not let go far enough: Android `max(320 / width × the distance, 120)` ms. */
export function cancelMs(width: number, dx: number): number {
  return Math.max((320 / Math.max(width, 1)) * Math.max(dx, 0), 120);
}

/** The dim over the screen below, strongest (0.376) at the start of the drag and gone when the screen has left. */
export function dimOf(width: number, dx: number): number {
  return 0.376 * Math.max(0, 1 - dx / Math.max(width, 1));
}

/**
 * May a back swipe begin where the finger went down? Anywhere on the screen (Android), except on what is moved or scrolled sideways by a finger already: a
 * text field, a slider, a video, a thing that scrolls sideways, or what marks itself `data-no-back-swipe`.
 */
export function mayBeginBackSwipe(target: { closest?: (selector: string) => unknown; parentElement?: unknown } | null, sidewaysScroller: (el: never) => boolean): boolean {
  if (!target || typeof target.closest !== "function") return true;
  if (target.closest('input, textarea, select, [contenteditable="true"], [role="slider"], audio, video, canvas, [data-no-back-swipe]')) return false;
  let el = target as { parentElement?: unknown } | null;
  while (el) {
    if (sidewaysScroller(el as never)) return false;
    el = (el.parentElement as { parentElement?: unknown } | null) ?? null;
  }
  return true;
}
