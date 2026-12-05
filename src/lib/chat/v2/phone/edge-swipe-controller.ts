import { atStartEdge, cancelMs, commitsBack, dimOf, dragOffset, inwardOf, leaveMs, mayBeginBackSwipe, swipeIntent } from "@/lib/chat/v2/phone/edge-swipe";

/**
 * C2.8 — the listener behind «swipe from the start edge goes back», with no React in it so it can be driven by a test with a plain event target. The hook
 * `use-edge-swipe.ts` attaches it to the screen's box; the rules it applies are the pure ones of `edge-swipe.ts`.
 *
 * It follows the finger by writing the box's own `transform` (no render per move), and on release either calls `onBack` (the box is hidden by the route
 * change, so its transform is cleared at once) or slides back to where it was (instantly under reduced motion).
 */
export interface SwipeBox {
  style: { transform: string; transition: string; boxShadow: string };
  addEventListener: (type: string, listener: (event: never) => void) => void;
  removeEventListener: (type: string, listener: (event: never) => void) => void;
  setPointerCapture: (id: number) => void;
  releasePointerCapture: (id: number) => void;
}

export interface SwipeEnv {
  /** is the page right-to-left (read at the moment of a touch: a screen can change direction) */
  rtl: () => boolean;
  /** the width of the window */
  width: () => number;
  reducedMotion: () => boolean;
  onBack: () => void;
  /** «تيليجرام»: a slow pull goes back only past this share of the width (a quick flick still does). Left out: the fixed distance. */
  commitShare?: number;
  /** «تيليجرام»: the swipe may begin anywhere on the screen, as Android's does, not only in the strip at the edge (what scrolls or is dragged sideways still keeps its finger) */
  anywhere?: boolean;
  /** is this element one that scrolls sideways under a finger (read from its computed style by the hook) */
  sidewaysScroller?: (el: never) => boolean;
}

/** The pointer fields the controller reads (a real PointerEvent has them all). */
interface Touch {
  pointerId: number;
  pointerType: string;
  isPrimary: boolean;
  clientX: number;
  clientY: number;
  timeStamp: number;
  target?: unknown;
}

export function attachEdgeSwipe(box: SwipeBox, env: SwipeEnv): () => void {
  let start: { id: number; x: number; y: number; at: number } | null = null;
  let dragging = false;
  let settle: ReturnType<typeof setTimeout> | null = null;

  const clear = () => {
    if (settle) clearTimeout(settle);
    settle = null;
    box.style.transition = "";
    box.style.transform = "";
    box.style.boxShadow = "";
  };
  const dim = (dx: number) => {
    // the list under the screen is dimmed while the screen is held, and clears as it leaves (a shadow spread over everything but the screen itself)
    box.style.boxShadow = dx > 0 ? `0 0 0 100vmax rgb(var(--scrim) / ${dimOf(env.width(), dx).toFixed(3)})` : "";
  };
  const snapBack = (dx: number) => {
    if (env.reducedMotion()) return clear();
    const ms = Math.round(cancelMs(env.width(), dx));
    box.style.transition = `transform ${ms}ms ease-out, box-shadow ${ms}ms ease-out`;
    box.style.transform = "";
    box.style.boxShadow = "";
    settle = setTimeout(clear, ms + 40);
  };
  // the screen finishes its slide out of the window, THEN the page goes back: it never jumps back to where it was first
  const leave = (dx: number, sign: number) => {
    if (env.reducedMotion()) {
      clear();
      return env.onBack();
    }
    const width = env.width();
    const ms = Math.round(leaveMs(width, dx));
    box.style.transition = `transform ${ms}ms ease-out, box-shadow ${ms}ms ease-out`;
    box.style.transform = `translateX(${sign * width}px)`;
    box.style.boxShadow = "0 0 0 100vmax rgb(var(--scrim) / 0)";
    setTimeout(() => {
      env.onBack();
      // the box is hidden by the route change; its transform is cleared a little later, never while it can still be seen
      settle = setTimeout(clear, 400);
    }, ms);
  };
  const end = (event: Touch, cancelled: boolean) => {
    if (!start || event.pointerId !== start.id) return;
    const from = start;
    start = null;
    if (!dragging) return;
    dragging = false;
    try {
      box.releasePointerCapture(event.pointerId);
    } catch {
      /* the capture is already gone */
    }
    const inward = inwardOf(from.x, event.clientX, env.rtl());
    const pull = { inward, dy: event.clientY - from.y, ms: event.timeStamp - from.at };
    if (!cancelled && commitsBack(env.commitShare === undefined ? pull : { ...pull, commitPx: env.commitShare * env.width() })) {
      leave(dragOffset(inward), env.rtl() ? -1 : 1);
    } else snapBack(dragOffset(inward));
  };

  const down = (event: Touch) => {
    // a mouse never swipes; only the first finger; only from the strip along the START edge
    if (event.pointerType === "mouse" || !event.isPrimary) return;
    if (!atStartEdge(event.clientX, env.width(), env.rtl())) {
      if (!env.anywhere) return;
      if (!mayBeginBackSwipe((event as unknown as { target: Parameters<typeof mayBeginBackSwipe>[0] }).target ?? null, env.sidewaysScroller ?? (() => false))) return;
    }
    clear();
    start = { id: event.pointerId, x: event.clientX, y: event.clientY, at: event.timeStamp };
    dragging = false;
  };
  const move = (event: Touch) => {
    if (!start || event.pointerId !== start.id) return;
    const rtl = env.rtl();
    const inward = inwardOf(start.x, event.clientX, rtl);
    if (!dragging) {
      const intent = swipeIntent(inward, event.clientY - start.y);
      if (intent === "undecided") return;
      if (intent === "scroll") {
        start = null;
        return;
      }
      dragging = true;
      try {
        box.setPointerCapture(event.pointerId);
      } catch {
        /* a pointer that is already gone */
      }
      box.style.transition = "none";
    }
    box.style.transform = `translateX(${(rtl ? -1 : 1) * dragOffset(inward)}px)`;
    dim(dragOffset(inward));
  };
  const up = (event: Touch) => end(event, false);
  const cancel = (event: Touch) => end(event, true);

  const listeners: [string, (event: never) => void][] = [
    ["pointerdown", down as (event: never) => void],
    ["pointermove", move as (event: never) => void],
    ["pointerup", up as (event: never) => void],
    ["pointercancel", cancel as (event: never) => void],
  ];
  for (const [type, listener] of listeners) box.addEventListener(type, listener);
  return () => {
    for (const [type, listener] of listeners) box.removeEventListener(type, listener);
    clear();
  };
}
