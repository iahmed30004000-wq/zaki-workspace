/**
 * «المجلدات بتلحق الإصبع» (the owner, 2026-11-29: «حركة يمين ويسار مش سلسة زي التطبيق»): on a phone a sideways finger drags the chats WITH it, the next folder
 * beside them, as Telegram's pager does. Pure rules and a listener with no React in it (the shape of `edge-swipe-controller.ts`, driven in tests with a plain
 * event target). It moves the page straight on the element, so nothing is re-drawn while the finger travels.
 *
 * It leaves alone what already belongs to a finger: the strip of the swipe back, an open row and the folders' own strip. A row with buttons keeps the
 * direction that uncovers them only where there is no folder that way (the first one): elsewhere the sideways finger is the folder's, as in the app, and the
 * buttons stay in the row's long-press menu. A mostly vertical move is the list's own scroll and ends the gesture for good.
 */
import { EDGE_PX, FLICK_PX, FLICK_PX_PER_MS, SLOPE, SLOP_PX } from "@/lib/chat/v2/phone/edge-swipe";

export type PagerWay = "next" | "prev";

/** A slow drag past this share of the width turns the page. */
export const PAGER_COMMIT_SHARE = 0.35;
/** Past the first and the last folder the page gives a little and holds. */
export const PAGER_RUBBER = 0.3;
export const PAGER_RUBBER_MAX_PX = 72;
/** the speed of a flick is read over the finger's last moments, so a finger that turned back does not turn the page */
export const PAGER_VELOCITY_MS = 100;
export const PAGER_OUT_MS = 180;
export const PAGER_BACK_MS = 200;
const EASE = "cubic-bezier(.25,.8,.25,1)";

export function pagerIntent(dx: number, dy: number): "undecided" | "drag" | "scroll" {
  const across = Math.abs(dx);
  const down = Math.abs(dy);
  if (Math.max(across, down) < SLOP_PX) return "undecided";
  return across > down * SLOPE ? "drag" : "scroll";
}

/** The strip of tabs runs left to right whatever the page's direction: a finger going left brings the next folder. */
export const pagerWay = (dx: number): PagerWay => (dx < 0 ? "next" : "prev");

export function pagerOffset(dx: number, there: boolean): number {
  return there ? dx : Math.sign(dx) * Math.min(PAGER_RUBBER_MAX_PX, Math.abs(dx) * PAGER_RUBBER);
}

/** On release. `vx`: pixels per millisecond over the last moments, signed like `dx`. */
export function pagerCommits({ dx, vx, width, there }: { dx: number; vx: number; width: number; there: boolean }): boolean {
  if (!there || dx === 0) return false;
  // a finger that was coming back when it left keeps the folder
  if (vx !== 0 && Math.sign(vx) !== Math.sign(dx) && Math.abs(vx) > 0.1) return false;
  if (Math.abs(dx) >= width * PAGER_COMMIT_SHARE) return true;
  return Math.abs(dx) >= FLICK_PX && Math.abs(vx) >= FLICK_PX_PER_MS;
}

export interface PagerBox {
  addEventListener: (type: string, listener: (event: never) => void, capture?: boolean) => void;
  removeEventListener: (type: string, listener: (event: never) => void, capture?: boolean) => void;
  setPointerCapture: (id: number) => void;
}

export interface PagerPage {
  style: { transform: string; transition: string };
}

export interface PagerEnv {
  /** what is dragged: the rows of the folder on the screen (asked at each touch: another folder is another element) */
  page: () => PagerPage | null;
  width: () => number;
  rtl: () => boolean;
  /** movement is asked to be still: the page follows the finger and then jumps */
  still: () => boolean;
  /** is there a folder that way */
  has: (way: PagerWay) => boolean;
  /** a row of the list shows its buttons */
  rowOpen: () => boolean;
  /** the page is being pulled toward `way` (said again when the finger crosses back), or let go (null) */
  onPeek: (way: PagerWay | null) => void;
  /** the finger turned the page: show that folder, with no entrance of its own */
  onTurn: (way: PagerWay) => void;
}

interface Finger {
  pointerId: number;
  pointerType: string;
  isPrimary: boolean;
  clientX: number;
  clientY: number;
  timeStamp: number;
  target: unknown;
}

const inside = (target: unknown, selector: string): boolean => {
  const el = target as { closest?: (s: string) => unknown } | null;
  return !!el?.closest?.(selector);
};

export function attachFolderPager(box: PagerBox, env: PagerEnv): () => void {
  let start: { id: number; x: number; y: number; onActionRow: boolean } | null = null;
  let page: PagerPage | null = null;
  let way: PagerWay | null = null;
  let trail: { x: number; at: number }[] = [];
  let settle: ReturnType<typeof setTimeout> | null = null;
  let unclick: ReturnType<typeof setTimeout> | null = null;

  /** the click a browser may fire after a drag would open the chat under the finger */
  const swallow = (event: { preventDefault: () => void; stopPropagation: () => void }) => {
    event.preventDefault();
    event.stopPropagation();
  };
  const stopSwallowing = () => {
    if (unclick) clearTimeout(unclick);
    unclick = null;
    box.removeEventListener("click", swallow as (event: never) => void, true);
  };
  const swallowNextClick = () => {
    stopSwallowing();
    box.addEventListener("click", swallow as (event: never) => void, true);
    unclick = setTimeout(stopSwallowing, 350);
  };

  const rest = (what: PagerPage) => {
    what.style.transition = "";
    what.style.transform = "";
  };
  const finish = (then: () => void, ms: number) => {
    settle = setTimeout(() => {
      settle = null;
      then();
    }, ms);
  };

  const down = (event: Finger) => {
    if (settle || event.pointerType !== "touch" || !event.isPrimary) return;
    start = null;
    // only the chats themselves: not the bar, the folders' strip or a round button
    if (!inside(event.target, "[data-chat-rows]") || inside(event.target, "[data-tg-stick], [data-stories-row], input, textarea")) return;
    // the strip of the swipe back stands at the left of the phone's list
    if (event.clientX <= EDGE_PX || env.rowOpen()) return;
    start = { id: event.pointerId, x: event.clientX, y: event.clientY, onActionRow: inside(event.target, "[data-row-swipe]") };
    page = null;
    way = null;
    trail = [{ x: event.clientX, at: event.timeStamp }];
  };

  const move = (event: Finger) => {
    if (!start || event.pointerId !== start.id) return;
    const dx = event.clientX - start.x;
    if (!page) {
      const intent = pagerIntent(dx, event.clientY - start.y);
      if (intent === "undecided") return;
      // a row's own buttons belong to the page's start direction, where there is no folder that way to bring (the first one)
      const towardStart = env.rtl() ? dx > 0 : dx < 0;
      if (intent === "scroll" || (start.onActionRow && towardStart && !env.has(pagerWay(dx)))) {
        start = null;
        return;
      }
      page = env.page();
      if (!page) {
        start = null;
        return;
      }
      try {
        box.setPointerCapture(event.pointerId);
      } catch {
        /* a pointer that is already gone */
      }
      page.style.transition = "none";
    }
    const next = pagerWay(dx);
    if (next !== way) {
      way = next;
      env.onPeek(env.has(next) ? next : null);
    }
    trail.push({ x: event.clientX, at: event.timeStamp });
    while (trail.length > 2 && event.timeStamp - trail[0]!.at > PAGER_VELOCITY_MS) trail.shift();
    page.style.transform = `translate3d(${pagerOffset(dx, env.has(next))}px, 0, 0)`;
  };

  const end = (event: Finger, cancelled: boolean) => {
    if (!start || event.pointerId !== start.id) return;
    const from = start;
    const dragged = page;
    start = null;
    page = null;
    if (!dragged) return;
    swallowNextClick();
    const dx = event.clientX - from.x;
    const first = trail[0]!;
    const vx = (event.clientX - first.x) / Math.max(1, event.timeStamp - first.at);
    const to = pagerWay(dx);
    const commit = !cancelled && pagerCommits({ dx, vx, width: env.width(), there: env.has(to) });
    // the folder is changed first: the page that was dragged away must not jump back before the new one stands
    const done = () => {
      if (commit) env.onTurn(to);
      env.onPeek(null);
      rest(dragged);
    };
    if (env.still()) return done();
    dragged.style.transition = `transform ${commit ? PAGER_OUT_MS : PAGER_BACK_MS}ms ${EASE}`;
    dragged.style.transform = commit ? `translate3d(${to === "next" ? -env.width() : env.width()}px, 0, 0)` : "translate3d(0px, 0, 0)";
    finish(done, commit ? PAGER_OUT_MS : PAGER_BACK_MS);
  };
  const up = (event: Finger) => end(event, false);
  const cancel = (event: Finger) => end(event, true);

  const listeners: [string, (event: never) => void][] = [
    ["pointerdown", down as (event: never) => void],
    ["pointermove", move as (event: never) => void],
    ["pointerup", up as (event: never) => void],
    ["pointercancel", cancel as (event: never) => void],
  ];
  for (const [type, listener] of listeners) box.addEventListener(type, listener);
  return () => {
    for (const [type, listener] of listeners) box.removeEventListener(type, listener);
    stopSwallowing();
    if (settle) clearTimeout(settle);
  };
}
