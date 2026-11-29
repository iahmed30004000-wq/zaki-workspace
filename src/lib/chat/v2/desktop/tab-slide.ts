/**
 * The computer's change of a shared-media tab («حركات تيليجرام ويب، الجزء 2»، area 4). «med»: the new list comes from its side over 24 px while it fades in, and
 * the old one goes the other way as it fades out. «max»: the two slide the whole width. «min»: nothing moves. On a right-to-left page the next tab stands at
 * the LEFT, so its list comes from the left.
 */
import { DK_MOTION, DK_TOKENS } from "@/lib/chat/v2/desktop/motion.desktop";
import { dkLevelNow, onComputer, type DkLevel } from "@/lib/chat/v2/desktop/motion-level";

export type TabSide = "next" | "prev";
export interface SlideFrames {
  incoming: Keyframe[];
  outgoing: Keyframe[];
}

export function tabSlideFrames(level: DkLevel, side: TabSide, rtl: boolean, width: number): SlideFrames | null {
  if (level === "min") return null;
  // the side the new list comes FROM: -1 is the left
  const from = (side === "next") === rtl ? -1 : 1;
  const travel = level === "max" ? width : DK_MOTION.folderSwitch.shiftPx;
  const faded = level === "med";
  const at = (x: number, shown: boolean): Keyframe => ({ transform: `translateX(${x}px)`, ...(faded ? { opacity: shown ? 1 : 0 } : {}) });
  return {
    incoming: [at(from * travel, false), at(0, true)],
    outgoing: [at(0, true), at(-from * travel, false)],
  };
}

/** The list that is on screen now, as a still copy to slide away. No ids, nothing to focus or to press, silent to a screen reader. */
export function stillCopyOf(body: HTMLElement): HTMLElement {
  const copy = body.cloneNode(true) as HTMLElement;
  copy.querySelectorAll("[id]").forEach((node) => node.removeAttribute("id"));
  copy.querySelectorAll("video, audio").forEach((node) => node.removeAttribute("src"));
  copy.removeAttribute("data-info-tab-body");
  copy.setAttribute("data-dk-tab-ghost", "");
  copy.setAttribute("aria-hidden", "true");
  copy.setAttribute("inert", "");
  return copy;
}

/** Runs the change: `ghost` (taken before the tab changed) leaves, the body now in `panel` arrives. Gives back how to stop it. */
export function runTabSlide(panel: HTMLElement, ghost: HTMLElement | null, side: TabSide): () => void {
  const body = panel.querySelector<HTMLElement>(":scope > [data-info-tab-body]");
  if (!body || !onComputer() || typeof body.animate !== "function") return () => undefined;
  const frames = tabSlideFrames(dkLevelNow(), side, getComputedStyle(panel).direction !== "ltr", panel.clientWidth);
  if (!frames) return () => undefined;
  const timing: KeyframeAnimationOptions = { duration: DK_TOKENS.slide.ms, easing: DK_TOKENS.slide.curve };
  const running = [body.animate(frames.incoming, timing)];
  if (ghost) {
    panel.appendChild(ghost);
    running.push(ghost.animate(frames.outgoing, { ...timing, fill: "forwards" }));
  }
  const timer = window.setTimeout(() => ghost?.remove(), DK_TOKENS.slide.ms);
  return () => {
    window.clearTimeout(timer);
    ghost?.remove();
    running.forEach((animation) => animation.cancel());
  };
}
