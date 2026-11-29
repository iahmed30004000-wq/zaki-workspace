import type { ChatRoute } from "@/lib/chat/v2/routes";

/**
 * «شاشة المواضيع» — when its movements play, from one address to the next (pure):
 *  - from the chat LIST to a space: it arrives (the list collapses into it);
 *  - from a space back to the LIST: it leaves (the same, backwards) while the list is already the address, so the phone's own back button moves it too;
 *  - from a topic's chat back to it, or from one space to another in the strip, nothing of the collapse plays.
 */
export interface TopicsView {
  path: string;
  kind: ChatRoute["kind"];
  /** the space of the last forum address */
  forum: string | null;
  /** grows with every arrival from the list; 0: nothing to play */
  arrival: number;
  /** the space whose screen is on its way out */
  leaving: string | null;
}

export function topicsViewAfter(before: TopicsView, path: string, route: ChatRoute): TopicsView {
  if (route.kind === "forum") {
    const arrives = before.kind === "list";
    return { path, kind: route.kind, forum: route.spaceId, arrival: arrives ? before.arrival + 1 : before.kind === "forum" ? before.arrival : 0, leaving: null };
  }
  const leaves = route.kind === "list" && before.kind === "forum";
  // while a topic's chat is open the screen stays under it, as it was
  return { path, kind: route.kind, forum: before.forum, arrival: route.kind === "conversation" ? 0 : before.arrival, leaving: leaves ? before.forum : null };
}
