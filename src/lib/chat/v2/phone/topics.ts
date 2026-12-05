import type { ChatRowDto } from "@/lib/chat/cache/types";
import { EDGE_PX, SLOPE } from "@/lib/chat/v2/phone/edge-swipe";

/**
 * «شاشة المواضيع» of the phone (the owner's addendum of 2026-11-28) — the pure part: its sizes (read from the target screenshot), which spaces stand in
 * the strip, what a sideways swipe means, and the keyframes of a picture flying between the list and the strip. The timings are `TG_MOTION`'s.
 */
export const TOPICS_SIZE = {
  /** Android's left tabs: 64 wide (the owner's word of 2026-12-05), a 7 margin round them, a 30 picture with its name under it (12, not Android's 10: the repo's text floor) */
  stripPx: 64,
  marginPx: 7,
  avatarPx: 30,
  avatarRadiusPx: 15,
  labelPx: 12,
  pitchPx: 56,
  /** the open tab's marker: the picture and its name */
  barHeightPx: 44,
  barPx: 4,
  headerPx: 56,
  headerAvatarPx: 45,
  badgePx: 16,
  rowPx: 64,
} as const;

/**
 * The strip: the spaces of the chat list, in the list's own order, that have topics (a private chat has none, so it is not here). The space that is open
 * is always in it, even when the list does not show it (archived, or the list not in yet): `fallback` draws it from the space's own view.
 */
export function stripRows(listRows: readonly ChatRowDto[], currentId: string, fallback: { id: string; name: string } | null): { id: string; title: string; unread: number; muted: boolean }[] {
  const out = listRows
    .filter((row) => row.kind === "SPACE" && ((row.topicCount ?? row.topicChips?.length ?? 0) > 0 || row.id === currentId))
    .map((row) => ({ id: row.id, title: row.title, unread: row.unread, muted: row.muted }));
  if (!out.some((row) => row.id === currentId) && fallback && fallback.id === currentId) out.unshift({ id: fallback.id, title: fallback.name, unread: 0, muted: false });
  return out;
}

/** How many spaces have their topics asked for before anyone taps them. */
export const WARM_SPACES = 12;

/** The space before or after the open one in the strip; null at either end. */
export function stripNeighbour(ids: readonly string[], currentId: string, way: "next" | "prev"): string | null {
  const at = ids.indexOf(currentId);
  if (at < 0) return null;
  return ids[at + (way === "next" ? 1 : -1)] ?? null;
}

/** Which way the new topics come from: further down the strip is «next». */
export function swapWay(ids: readonly string[], from: string, to: string): "next" | "prev" {
  return ids.indexOf(to) >= ids.indexOf(from) ? "next" : "prev";
}

/**
 * A sideways swipe on the topics (not the one from the screen's left edge, which goes back): far enough and clearly sideways. A finger going left asks for the
 * next space and one going right for the previous one, the same way as the phone's folders.
 */
export function groupSwipe({ fromX, dx, dy, minPx }: { fromX: number; dx: number; dy: number; minPx: number }): "next" | "prev" | null {
  if (fromX <= EDGE_PX) return null;
  if (Math.abs(dx) < minPx || Math.abs(dx) <= Math.abs(dy) * SLOPE) return null;
  return dx < 0 ? "next" : "prev";
}

/**
 * Which way a line of the screen runs, by its first letter: the target screenshot puts an Arabic name's icon at its RIGHT (and an Arabic sender at the
 * right of the words) and a Latin one's at the left, as one line of that language reads.
 */
export function lineDirection(first: string | null | undefined): "rtl" | "ltr" {
  const letter = /\p{L}/u.exec(first ?? "")?.[0];
  return letter !== undefined && /\p{Script=Latin}/u.test(letter) ? "ltr" : "rtl";
}

export interface Box {
  left: number;
  top: number;
  width: number;
  height: number;
}

/** The transform that makes an element standing at `to` look as if it stood at `from` (its top-left corner is the origin). */
export function flyFrom(from: Box, to: Box): string {
  return `translate(${from.left - to.left}px, ${from.top - to.top}px) scale(${from.width / to.width}, ${from.height / to.height})`;
}
