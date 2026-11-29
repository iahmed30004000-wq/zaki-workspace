import { flyFrom } from "@/lib/chat/v2/phone/topics";

/**
 * «شاشة المواضيع» — the collapse of the chat list into the strip, and (played backwards) its exact reverse. Every part is one Web Animation from «the list»
 * (0) to «the topics» (1), of transforms and opacities only, so the same set can play forward, backward, or follow a finger (paused, `seek`).
 *
 * The parts, by their marks inside the topics screen (`root`): the strip's ground and the header fade in over the list and its bar; the topics come in from
 * the right edge; each picture of the strip whose row is on the screen FLIES from that row's picture (a stand-in drawn above everything while it flies: the
 * list's circle fading into the strip's rounded square), and the others fade in with their numbers. The list under them (`list`) fades out.
 */
export interface Collapse {
  play: () => Promise<void>;
  reverse: () => Promise<void>;
  /** holds the movement at a share of the way: 0 is the list, 1 is the topics */
  seek: (share: number) => void;
  /** from wherever it is held: on to the topics (1) or back to the list (0) */
  run: (toward: 0 | 1) => Promise<void>;
  /** takes the stand-ins away and lets every part stand as the stylesheet draws it */
  clear: () => void;
}

const inside = (box: DOMRect, within: DOMRect) => box.width > 0 && box.bottom > within.top && box.top < within.bottom;

export function buildCollapse(root: HTMLElement, list: HTMLElement | null, { duration, easing }: { duration: number; easing: string }): Collapse {
  const animations: Animation[] = [];
  const hidden: HTMLElement[] = [];
  const timing: KeyframeAnimationOptions = { duration, easing, fill: "both" };
  const add = (el: Element | null | undefined, from: Keyframe, to: Keyframe) => {
    if (!el) return;
    const animation = el.animate([from, to], timing);
    animation.pause();
    animations.push(animation);
  };
  const appear = (el: Element | null | undefined) => add(el, { opacity: 0 }, { opacity: 1 });

  const frame = root.getBoundingClientRect();
  const layer = document.createElement("div");
  layer.setAttribute("aria-hidden", "true");
  layer.setAttribute("data-topics-flight", "");
  layer.style.cssText = "position:absolute;inset:0;z-index:30;pointer-events:none;overflow:hidden";
  const strip = root.querySelector<HTMLElement>("[data-topics-strip]");
  const stripBox = strip?.getBoundingClientRect() ?? frame;

  for (const item of root.querySelectorAll<HTMLElement>("[data-strip-item]")) {
    const face = item.querySelector<HTMLElement>("[data-strip-face]");
    if (!face) continue;
    const badge = item.querySelector<HTMLElement>("[data-strip-badge]");
    const id = item.getAttribute("data-strip-item") ?? "";
    const from = list?.querySelector<HTMLElement>(`[data-chat-row][data-row-id="${CSS.escape(id)}"] > :first-child`) ?? null;
    const to = face.getBoundingClientRect();
    const start = from?.getBoundingClientRect();
    if (!from || !start || !inside(start, frame) || !inside(to, stripBox)) {
      appear(face);
      appear(badge);
      continue;
    }
    const stand = document.createElement("div");
    stand.style.cssText = `position:absolute;left:${to.left - frame.left}px;top:${to.top - frame.top}px;width:${to.width}px;height:${to.height}px;transform-origin:0 0`;
    const circle = from.cloneNode(true) as HTMLElement;
    const square = face.cloneNode(true) as HTMLElement;
    for (const copy of [circle, square]) {
      copy.removeAttribute("data-strip-face");
      copy.style.cssText += ";position:absolute;left:0;top:0;margin:0;width:100%;height:100%";
      stand.appendChild(copy);
    }
    layer.appendChild(stand);
    add(stand, { transform: flyFrom(start, to) }, { transform: "none" });
    add(circle, { opacity: 1 }, { opacity: 0 });
    appear(square);
    face.style.visibility = "hidden";
    hidden.push(face);
    // its unread number rides on its corner
    if (badge) {
      const rider = badge.cloneNode(true) as HTMLElement;
      rider.removeAttribute("data-strip-badge");
      stand.appendChild(rider);
      appear(rider);
      badge.style.visibility = "hidden";
      hidden.push(badge);
    }
  }
  root.appendChild(layer);

  appear(root.querySelector("[data-topics-ground]"));
  appear(root.querySelector("[data-topics-header]"));
  appear(root.querySelector("[data-topics-bar]"));
  add(root.querySelector("[data-topics-panel]"), { transform: "translateX(100%)" }, { transform: "translateX(0%)" });
  add(list, { opacity: 1 }, { opacity: 0 });

  const done = () =>
    Promise.all(animations.map((a) => a.finished))
      .then(() => undefined)
      // an animation that was cancelled (the screen went away): there is nothing to wait for
      .catch(() => undefined);
  const run = (toward: 0 | 1) => {
    for (const animation of animations) {
      animation.playbackRate = toward === 1 ? 1 : -1;
      animation.play();
    }
    return done();
  };
  return {
    play: () => run(1),
    reverse: () => {
      for (const animation of animations) animation.currentTime = duration;
      return run(0);
    },
    seek: (share) => {
      const at = Math.min(1, Math.max(0, share)) * duration;
      for (const animation of animations) {
        animation.pause();
        animation.currentTime = at;
      }
    },
    run,
    clear: () => {
      for (const animation of animations) animation.cancel();
      for (const face of hidden) face.style.visibility = "";
      layer.remove();
    },
  };
}
