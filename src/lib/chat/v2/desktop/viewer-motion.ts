/**
 * The picture viewer on a computer («حركات تيليجرام ويب، الجزء 2»، area 5): the numbers, and the three things that move — a picture flying out of its tile and
 * back (a cropped tile opens to the whole picture), and the strip stepping one screen to the next one. Transforms, opacity and clip only. The viewer asks these
 * only on a screen of 768 px and wider; the phone's viewer does not move this way.
 */

export const DK_VIEWER = {
  /** the dark behind, the head and their way out */
  fadeMs: 300,
  fadeCurve: "ease",
  /** the picture's flight from its tile and back */
  flyMs: 200,
  flyCurve: "ease",
  /** one picture to the next: the whole screen (easeOutCubic) */
  slideMs: 350,
  slideCurve: "cubic-bezier(.33,1,.68,1)",
  /** the space between two pictures under a finger */
  touchGapPx: 40,
  /** a drag this long steps (sideways) or closes (up or down, a finger only) */
  swipePx: 50,
  doubleScale: 3,
  maxScale: 4,
  rubber: { min: 0.5, max: 12 },
  /** a zoom that settles (easeOutQuart) */
  zoomMs: 350,
  zoomCurve: "cubic-bezier(.25,1,.5,1)",
  /** the words under the picture leave sooner */
  footerOutMs: 150,
} as const;

export interface Box {
  left: number;
  top: number;
  width: number;
  height: number;
}

/**
 * What makes the picture at `fit` look like the tile at `tile`: it is moved to the tile's middle, shrunk until it COVERS the tile, and clipped to the tile's own
 * shape (the clip is measured in the picture's own pixels, before the shrink).
 */
export function flyFrom(tile: Box, fit: Box, round = 0): { transform: string; clipPath: string } | null {
  if (tile.width <= 0 || tile.height <= 0 || fit.width <= 0 || fit.height <= 0) return null;
  const scale = Math.max(tile.width / fit.width, tile.height / fit.height);
  const dx = tile.left + tile.width / 2 - (fit.left + fit.width / 2);
  const dy = tile.top + tile.height / 2 - (fit.top + fit.height / 2);
  const insetX = Math.max(0, (fit.width - tile.width / scale) / 2);
  const insetY = Math.max(0, (fit.height - tile.height / scale) / 2);
  const n = (v: number) => Math.round(v * 100) / 100;
  return { transform: `translate(${n(dx)}px, ${n(dy)}px) scale(${Math.round(scale * 10000) / 10000})`, clipPath: `inset(${n(insetY)}px ${n(insetX)}px ${n(insetY)}px ${n(insetX)}px round ${n(round / scale)}px)` };
}

export const FLY_END = { clipPath: "inset(0px 0px 0px 0px round 0px)" } as const;

/** The strip's step: how far the new picture starts from its place and where the old one goes. `step` 1 is the next; on a right-to-left page the next stands at the left. */
export function slideShift(step: number, rtl: boolean, width: number, touch: boolean): { incoming: number; outgoing: number } {
  const from = (step > 0) === rtl ? -1 : 1;
  const travel = width + (touch ? DK_VIEWER.touchGapPx : 0);
  return { incoming: from * travel, outgoing: -from * travel };
}

/** The tile a viewer was opened from: the picture inside what was pressed, when there is one and it is on the screen. */
export function tileOf(opener: Element | null): HTMLElement | null {
  if (!opener || opener === opener.ownerDocument.body) return null;
  return opener.querySelector<HTMLElement>("img, video");
}

export function onScreen(box: Box, screen: { width: number; height: number }): boolean {
  return box.width > 0 && box.height > 0 && box.left < screen.width && box.top < screen.height && box.left + box.width > 0 && box.top + box.height > 0;
}
