/**
 * A5 — the measures of the rail that opens and closes («الشريط الجانبي»). ONE place for every number the rail's width, motion and memory depend on: the
 * component, the stylesheet and the tests read them here, nothing is written twice. Pure (no React), so a test can read it.
 *
 *  - `CLOSED_PX` is the narrowest rail (72): icons only, no word, every cell the same square and the same distance from the next (`CELL_PX`, `ICON_PX`, `GAP_PX`; the owner,
 *    2026-12-06). The name of a cell is its tooltip and its aria-label. A short window scrolls the rail; no height ever squeezes or hides a cell. `OPEN_PX` is the width with the name of every place beside its icon.
 *  - `MS` is how long the width takes to change (the shell's movements are 120-200 ms): the class `duration-200` in rail.tsx and this number are pinned together
 *    by tests/rail-expand.test.ts. Under `prefers-reduced-motion` and the person's «الانتقالات السلسة» switch the width simply changes.
 *  - `DRAG_SNAP` is where a dragged edge lets go: past this share of the way from closed to open it settles open, before it, closed.
 *  - `DRAG_REVEAL_PX`: while the edge is dragged the names stand beside the icons as soon as the width is this much past closed (and go back below it), so the person SEES what the drag opens.
 *  - `DRAG_CLICK_PX`: an edge moved less than this was a click on it, and a click toggles.
 *  - The memory is a COOKIE (the server layout reads it, so the first frame is already the right width and nothing animates on a hard load) with
 *    localStorage as a second memory for a browser whose cookies were cleared — the same way the old side menu remembered its fold. ⚠️ It is the
 *    BROWSER's memory, not the account's: the owner decided on 2026-12-06 that is enough (no new field, no migration).
 */
export const RAIL = {
  CLOSED_PX: 72,
  OPEN_PX: 248,
  /** The closed rail is ICONS ONLY, one above the other: every cell is a CELL_PX square, the picture ICON_PX, GAP_PX between two cells (and a badge sits on a cell's corner). */
  CELL_PX: 44,
  ICON_PX: 24,
  GAP_PX: 4,
  MS: 200,
  DRAG_SNAP: 0.5,
  DRAG_CLICK_PX: 4,
  DRAG_REVEAL_PX: 24,
  COOKIE: "zk-rail",
  COOKIE_MAX_AGE: 60 * 60 * 24 * 365,
  STORAGE_KEY: "zaki.shell.rail-open",
} as const;

/** The width the rail takes while the edge is being dragged: where the pointer is, never narrower than closed nor wider than open. */
/** The CSS variables the stylesheet reads, so no number of the rail is written twice (desktop.css only says `var(--rail-…)`). */
export const RAIL_VARS = { "--rail-cell": `${RAIL.CELL_PX}px`, "--rail-icon": `${RAIL.ICON_PX}px`, "--rail-gap": `${RAIL.GAP_PX}px` } as const;

export function clampRailWidth(px: number): number {
  if (!Number.isFinite(px)) return RAIL.CLOSED_PX;
  return Math.min(RAIL.OPEN_PX, Math.max(RAIL.CLOSED_PX, Math.round(px)));
}

/** Where a dragged edge settles when it is let go: open when it was pulled past `DRAG_SNAP` of the way. */
export function railOpensAt(px: number): boolean {
  return clampRailWidth(px) >= RAIL.CLOSED_PX + (RAIL.OPEN_PX - RAIL.CLOSED_PX) * RAIL.DRAG_SNAP;
}
