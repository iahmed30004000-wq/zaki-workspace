/**
 * «العمود الأيمن + الهيدر + الرسائل + الكتابة يزيحوا سوا» (the reference, section 2): when the info panel's column takes room from the conversation, or gives it
 * back, the conversation's centred parts travel to their new places with the panel instead of jumping. The layout changes at once; only a transform moves, from
 * where each part was to where it is now (300 ms, the «layer» curve). A window being resized moves nothing.
 */
import { DK_TOKENS } from "@/lib/chat/v2/desktop/motion.desktop";
import { dkMoves } from "@/lib/chat/v2/desktop/motion-level";

/** Smaller changes of width are not a panel arriving (a scrollbar, the list being dragged). */
export const SHIFT_FROM_PX = 120;

/** How far from its new place a centred part starts: half of what the width lost or won. `null`: nothing to move. */
export function shiftFrom(oldWidth: number, newWidth: number, windowChanged: boolean): number | null {
  const delta = newWidth - oldWidth;
  if (windowChanged || oldWidth <= 0 || Math.abs(delta) < SHIFT_FROM_PX) return null;
  return delta / 2;
}

export function attachLayerShift(pane: HTMLElement): () => void {
  if (typeof ResizeObserver === "undefined") return () => undefined;
  let width = pane.getBoundingClientRect().width;
  let windowWidth = window.innerWidth;
  const watch = new ResizeObserver(() => {
    const next = pane.getBoundingClientRect().width;
    const from = shiftFrom(width, next, window.innerWidth !== windowWidth);
    width = next;
    windowWidth = window.innerWidth;
    if (from === null || !dkMoves()) return;
    for (const part of pane.querySelectorAll<HTMLElement>("[data-chat-pane-root] > *")) {
      part.animate?.([{ transform: `translateX(${from}px)` }, { transform: "translateX(0px)" }], { duration: DK_TOKENS.layer.ms, easing: DK_TOKENS.layer.curve });
    }
  });
  watch.observe(pane);
  return () => watch.disconnect();
}
