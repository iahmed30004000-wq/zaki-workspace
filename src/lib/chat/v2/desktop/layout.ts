"use client";

import { useSyncExternalStore } from "react";

/**
 * The computer's three shapes (the reference «تفكيك تيليجرام ويب», section 2). The phone is below `DK_FROM_PX` and is not decided here.
 *
 *   768 – 925    «tablet»: one column. The list slides over the conversation.
 *   926 – 1275   «medium»: the list (33 %) beside the conversation; the info panel COVERS the conversation.
 *   1276 and up  «wide»: the list (25 %) beside the conversation; the info panel PUSHES it.
 */
export const DK_FROM_PX = 768;
export const DK_TWO_COLUMNS_PX = 926;
export const DK_INFO_PUSH_PX = 1276;

export type DkShape = "tablet" | "medium" | "wide";

export function dkShapeOf(width: number): DkShape | null {
  if (width < DK_FROM_PX) return null;
  if (width < DK_TWO_COLUMNS_PX) return "tablet";
  return width < DK_INFO_PUSH_PX ? "medium" : "wide";
}

const QUERIES = [`(min-width: ${DK_INFO_PUSH_PX}px)`, `(min-width: ${DK_TWO_COLUMNS_PX}px)`, `(min-width: ${DK_FROM_PX}px)`] as const;

function subscribe(onChange: () => void): () => void {
  if (typeof window === "undefined" || typeof window.matchMedia !== "function") return () => undefined;
  const lists = QUERIES.map((query) => window.matchMedia(query));
  lists.forEach((list) => list.addEventListener("change", onChange));
  return () => lists.forEach((list) => list.removeEventListener("change", onChange));
}

function snapshot(): DkShape | null {
  if (typeof window === "undefined" || typeof window.matchMedia !== "function") return null;
  const [wide, two, computer] = QUERIES.map((query) => window.matchMedia(query).matches);
  if (wide) return "wide";
  if (two) return "medium";
  return computer ? "tablet" : null;
}

/** `null` on a phone, on the server and on the first client render. */
export function useDkShape(): DkShape | null {
  return useSyncExternalStore(subscribe, snapshot, () => null);
}
