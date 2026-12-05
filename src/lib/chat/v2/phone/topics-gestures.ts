import { atStartEdge, commitsBack, swipeIntent } from "@/lib/chat/v2/phone/edge-swipe";
import { prefersReducedMotion, TG_MOTION } from "@/lib/chat/v2/phone/motion";
import { buildCollapse, type Collapse } from "@/lib/chat/v2/phone/topics-collapse";
import { effectOn } from "@/lib/motion/effects";

/**
 * «شاشة المواضيع» — its one sideways finger: from the LEFT edge, going right, BACK to the chat list. The collapse follows the finger (a live preview of the
 * list), and the release goes back past half the width (or on a quick flick); sooner than that the topics return. A swipe anywhere else on the topics does
 * nothing (the real app has no strip of spaces to turn to). The screen's `touch-action` is `pan-y`: the browser keeps the vertical scroll and leaves the
 * sideways movement here. A mouse never swipes.
 */
export interface TopicsGestureEnv {
  list: () => HTMLElement | null;
  onBack: () => void;
}

/** A swipe's lift is followed by a click on whatever lies under it: that one is not a tap. */
const SWALLOW_MS = 400;

export function attachTopicsGestures(root: HTMLElement, env: TopicsGestureEnv): () => void {
  type Held = { id: number; x: number; y: number; at: number; dragging: boolean; collapse: Collapse | null };
  let held: Held | null = null;
  // the way back that ran to its end: it holds the list in place until this screen is gone, and is cleared with it
  let finished: Collapse | null = null;
  let swallowUntil = 0;
  const moves = () => effectOn("transitions") && !prefersReducedMotion();
  const shareAt = (inward: number) => 1 - Math.max(0, inward) / root.clientWidth;

  const down = (event: PointerEvent) => {
    if (event.pointerType === "mouse" || !event.isPrimary || held) return;
    const box = root.getBoundingClientRect();
    const x = event.clientX - box.left;
    const edge = atStartEdge(x, box.width, false);
    // only the edge is the screen's finger: everywhere else the topics keep their own taps and scroll
    if (!edge) return;
    if ((event.target as Element).closest?.("header, input, [role=dialog], [data-group-topics]")) return;
    held = { id: event.pointerId, x, y: event.clientY, at: event.timeStamp, dragging: false, collapse: null };
  };
  const move = (event: PointerEvent) => {
    if (!held || event.pointerId !== held.id) return;
    const inward = event.clientX - root.getBoundingClientRect().left - held.x;
    if (!held.dragging) {
      const intent = swipeIntent(inward, event.clientY - held.y);
      if (intent === "undecided") return;
      if (intent === "scroll") {
        held = null;
        return;
      }
      held.dragging = true;
      try {
        root.setPointerCapture(event.pointerId);
      } catch {
        /* a pointer that is already gone */
      }
      if (moves()) held.collapse = buildCollapse(root, env.list(), { duration: TG_MOTION.topicsCollapseMs, easing: "linear" });
    }
    held.collapse?.seek(shareAt(inward));
  };
  const end = (event: PointerEvent, cancelled: boolean) => {
    if (!held || event.pointerId !== held.id) return;
    const from = held;
    held = null;
    const dx = event.clientX - root.getBoundingClientRect().left - from.x;
    const dy = event.clientY - from.y;
    if (!from.dragging) return;
    swallowUntil = event.timeStamp + SWALLOW_MS;
    const back = !cancelled && commitsBack({ inward: dx, dy, ms: event.timeStamp - from.at, commitPx: TG_MOTION.backCommitShare * root.clientWidth });
    const collapse = from.collapse;
    if (!collapse) {
      if (back) env.onBack();
      return;
    }
    // on to the list (and then the address follows), or back to the topics
    void collapse.run(back ? 0 : 1).then(() => {
      if (!back) {
        collapse.clear();
        return;
      }
      finished = collapse;
      env.onBack();
    });
  };
  const up = (event: PointerEvent) => end(event, false);
  const cancel = (event: PointerEvent) => end(event, true);
  const click = (event: MouseEvent) => {
    if (event.timeStamp > swallowUntil) return;
    swallowUntil = 0;
    event.preventDefault();
    event.stopPropagation();
  };

  root.addEventListener("pointerdown", down);
  root.addEventListener("pointermove", move);
  root.addEventListener("pointerup", up);
  root.addEventListener("pointercancel", cancel);
  root.addEventListener("click", click, true);
  return () => {
    root.removeEventListener("pointerdown", down);
    root.removeEventListener("pointermove", move);
    root.removeEventListener("pointerup", up);
    root.removeEventListener("pointercancel", cancel);
    root.removeEventListener("click", click, true);
    held?.collapse?.clear();
    finished?.clear();
    held = null;
  };
}
