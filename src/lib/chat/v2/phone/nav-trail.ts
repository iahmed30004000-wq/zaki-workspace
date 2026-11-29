import { chatHref, chatRouteOf } from "@/lib/chat/v2/routes";

/**
 * C2.8 — where the person came from, inside the chat, so «back» GOES BACK instead of stacking another entry. A swipe from the start edge, the conversation
 * header's arrow and the info screen's arrow all mean «the screen I came from»: when the screen before this one IS the target, the browser's own history is
 * popped (`router.back()`), so the hardware back button and the browser's back do not bounce between the same two screens; when it is not (a conversation opened
 * from a notification, a link in a message, a reload) the target REPLACES the current entry (`router.replace`), so the person still stays inside the chat.
 * The chat shell tells the trail about every address it shows. Client only: nothing here is read on the server.
 */
export interface NavTrail {
  visit: (path: string) => void;
  /** the next address shown takes the place of this one (a replaced history entry): the screen before it stays the same */
  replacing: () => void;
  current: () => string | null;
  previous: () => string | null;
  reset: () => void;
}

/** How many screens are remembered: far more than a person walks back. */
const KEPT = 20;

export function createNavTrail(): NavTrail {
  let steps: string[] = [];
  let replaces = false;
  return {
    visit(path) {
      const swap = replaces;
      replaces = false;
      if (path === steps[steps.length - 1]) return;
      if (swap) steps.pop();
      // the address before this one again is a step BACK: what was before THAT is now the screen before
      if (path === steps[steps.length - 2]) steps.pop();
      else if (path !== steps[steps.length - 1]) steps.push(path);
      if (steps.length > KEPT) steps.shift();
    },
    replacing() {
      replaces = true;
    },
    current: () => steps[steps.length - 1] ?? null,
    previous: () => steps[steps.length - 2] ?? null,
    reset() {
      steps = [];
      replaces = false;
    },
  };
}

/**
 * Where «back to the chats» really goes on the phone's Telegram look: a conversation that was opened from a space's topics goes back to those topics (the
 * same space), and anything else to the list. Pure.
 */
export function backTargetFor(trail: Pick<NavTrail, "current" | "previous">, target: string): string {
  if (target !== chatHref.list) return target;
  const before = trail.previous();
  return before !== null && chatRouteOf(trail.current()).kind === "conversation" && chatRouteOf(before).kind === "forum" ? before : target;
}

/** The one trail of this browser tab. */
export const navTrail = createNavTrail();

export type BackAction = "back" | "replace";

/** `back`: pop the history (the screen before this one is the target). `replace`: swap this entry for the target. */
export function backActionFor(trail: Pick<NavTrail, "previous">, target: string): BackAction {
  return trail.previous() === target ? "back" : "replace";
}
