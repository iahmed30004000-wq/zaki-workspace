/**
 * The arithmetic of the full-screen viewer (Q1.4): zoom limits, how far a zoomed picture may be dragged, whether a gesture is a swipe to the next picture or a
 * swipe down to close, and where a double tap zooms to. Pure, so it is tested without a browser.
 */
export const MIN_SCALE = 1;
export const MAX_SCALE = 5;
export const DOUBLE_TAP_SCALE = 2.5;
/** two taps closer than this (ms) and nearer than `DOUBLE_TAP_PX` are one double tap */
export const DOUBLE_TAP_MS = 300;
export const DOUBLE_TAP_PX = 28;

const clamp = (v: number, lo: number, hi: number): number => Math.min(hi, Math.max(lo, v));

export const clampScale = (s: number): number => clamp(s, MIN_SCALE, MAX_SCALE);

export interface View {
  scale: number;
  x: number;
  y: number;
}

export interface Box {
  w: number;
  h: number;
}

/** How far a picture of `content` size, at `scale`, may be moved inside a `frame` before an edge shows: half of what overflows, per axis. */
export function panLimit(frame: Box, content: Box, scale: number): { x: number; y: number } {
  return { x: Math.max(0, (content.w * scale - frame.w) / 2), y: Math.max(0, (content.h * scale - frame.h) / 2) };
}

export function clampView(v: View, frame: Box, content: Box): View {
  const scale = clampScale(v.scale);
  const lim = panLimit(frame, content, scale);
  return { scale, x: clamp(v.x, -lim.x, lim.x), y: clamp(v.y, -lim.y, lim.y) };
}

/** Pinch: the scale follows the ratio of the finger distances, from the scale the pinch started at. */
export const pinchScale = (startScale: number, startDistance: number, distance: number): number => (startDistance <= 0 ? startScale : clampScale(startScale * (distance / startDistance)));

/**
 * Zooming around a point (the fingers' middle, the tapped spot): the point under the finger stays under the finger. `origin` is the point relative to the
 * centre of the frame.
 */
export function zoomAround(view: View, nextScale: number, origin: { x: number; y: number }): View {
  const scale = clampScale(nextScale);
  const k = scale / view.scale;
  return { scale, x: origin.x - (origin.x - view.x) * k, y: origin.y - (origin.y - view.y) * k };
}

export type Gesture = "none" | "next" | "previous" | "close";

/**
 * What a finished one-finger gesture means while the picture is NOT zoomed. A mostly-vertical pull down past `closeAt` (or thrown fast) closes the viewer; a
 * mostly-horizontal drag past a third of the width (or thrown fast) moves to the neighbour. `dir` is +1 when a higher index lies to the right (left to right) and
 * −1 in Arabic, where it lies to the left: the strip follows the finger, so the NEXT picture is revealed by dragging away from the side it lies on.
 */
export function judgeGesture(d: { dx: number; dy: number; vx: number; vy: number }, width: number, dir: 1 | -1, closeAt = 110): Gesture {
  const horizontal = Math.abs(d.dx) > Math.abs(d.dy);
  if (!horizontal && (d.dy > closeAt || d.vy > 0.7) && d.dy > 24) return "close";
  if (horizontal) {
    const far = Math.abs(d.dx) > width / 3 || (Math.abs(d.vx) > 0.5 && Math.abs(d.dx) > 24);
    if (!far) return "none";
    const forward = d.dx * dir < 0;
    return forward ? "next" : "previous";
  }
  return "none";
}

export const isDoubleTap = (prev: { t: number; x: number; y: number } | null, now: { t: number; x: number; y: number }): boolean =>
  !!prev && now.t - prev.t <= DOUBLE_TAP_MS && Math.hypot(now.x - prev.x, now.y - prev.y) <= DOUBLE_TAP_PX;

/** The backdrop gets lighter as the picture is pulled down, so the person sees the viewer is about to close. */
export const backdropOpacity = (dy: number, height: number): number => clamp(1 - Math.max(0, dy) / (height * 0.6), 0.25, 1);

export const wrapIndex = (i: number, count: number): number => (count <= 0 ? 0 : clamp(i, 0, count - 1));
