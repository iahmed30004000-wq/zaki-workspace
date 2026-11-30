/**
 * «الأخيرة» in the computer's search (the reference 5.3): what this person opened from the search, newest first. It stays on THIS device only (their own
 * browser memory, under their own id): no server keeps it, and «مسح» empties it. Pure rules, and two careful doors to the browser's memory.
 */
export interface RecentHit {
  href: string;
  title: string;
}

export const RECENT_MAX = 8;
export const recentKey = (userId: string): string => `zk-dk-recent-search:${userId}`;

/** What the memory holds, or nothing: only addresses of this app's own chat pages are believed. */
export function parseRecent(raw: string | null): RecentHit[] {
  if (!raw) return [];
  try {
    const value: unknown = JSON.parse(raw);
    if (!Array.isArray(value)) return [];
    return value
      .filter((v): v is RecentHit => !!v && typeof (v as RecentHit).href === "string" && typeof (v as RecentHit).title === "string")
      .filter((v) => /^\/chat(\/|$)/.test(v.href) && v.title !== "")
      .slice(0, RECENT_MAX)
      .map(({ href, title }) => ({ href, title }));
  } catch {
    return [];
  }
}

export function addRecent(list: readonly RecentHit[], hit: RecentHit): RecentHit[] {
  return [hit, ...list.filter((r) => r.href !== hit.href)].slice(0, RECENT_MAX);
}

export function readRecent(userId: string): RecentHit[] {
  try {
    return parseRecent(window.localStorage.getItem(recentKey(userId)));
  } catch {
    return [];
  }
}

export function writeRecent(userId: string, list: readonly RecentHit[]): void {
  try {
    if (list.length === 0) window.localStorage.removeItem(recentKey(userId));
    else window.localStorage.setItem(recentKey(userId), JSON.stringify(list));
  } catch {
    /* a browser that keeps nothing */
  }
}
