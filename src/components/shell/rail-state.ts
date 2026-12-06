import type { KeyValueStore } from "@/lib/guide/storage";
import { RAIL } from "./rail-metrics";

/**
 * Whether the rail is OPEN (the name of every place beside its icon) or closed (the 72 px column), remembered by this browser: a cookie, which the server layout
 * reads so the first frame is already the right width, and localStorage as a second memory for a browser whose cookies were cleared. Pure (a document or a store
 * is handed in), every read forgiving: anything odd reads as «closed», which is how the rail has always been.
 */
export function parseRailCookie(raw: string | null | undefined): boolean {
  return raw === "1";
}

export function writeRailCookie(open: boolean, doc: Pick<Document, "cookie"> | null): void {
  if (!doc) return;
  try {
    doc.cookie = `${RAIL.COOKIE}=${open ? "1" : "0"}; path=/; max-age=${RAIL.COOKIE_MAX_AGE}; SameSite=Lax`;
  } catch {
    /* a blocked document.cookie only means the server reads «closed» next time */
  }
}

export function readRailOpen(store: KeyValueStore | null): boolean | null {
  if (!store) return null;
  try {
    const raw = store.getItem(RAIL.STORAGE_KEY);
    return raw === "1" ? true : raw === "0" ? false : null;
  } catch {
    return null;
  }
}

export function writeRailOpen(store: KeyValueStore | null, open: boolean): void {
  if (!store) return;
  try {
    store.setItem(RAIL.STORAGE_KEY, open ? "1" : "0");
  } catch {
    /* blocked or full: the rail just comes back closed */
  }
}
