/**
 * «شاشة المواضيع» — the way a space's topics come in over the chat list, and (played backwards) its exact reverse. Every part is one Web Animation from «the list»
 * (0) to «the topics» (1), of transforms and opacities only, so the same set can play forward, backward, or follow a finger (paused, `seek`).
 *
 * The parts, by their marks inside the topics screen (`root`): the header fades in over the list's bar and the topics come in from the right edge, while the
 * list under them (`list`) fades out.
 */
export interface Collapse {
  play: () => Promise<void>;
  reverse: () => Promise<void>;
  /** holds the movement at a share of the way: 0 is the list, 1 is the topics */
  seek: (share: number) => void;
  /** from wherever it is held: on to the topics (1) or back to the list (0) */
  run: (toward: 0 | 1) => Promise<void>;
  /** lets every part stand as the stylesheet draws it */
  clear: () => void;
}

export function buildCollapse(root: HTMLElement, list: HTMLElement | null, { duration, easing }: { duration: number; easing: string }): Collapse {
  const animations: Animation[] = [];
  const timing: KeyframeAnimationOptions = { duration, easing, fill: "both" };
  const add = (el: Element | null | undefined, from: Keyframe, to: Keyframe) => {
    if (!el) return;
    const animation = el.animate([from, to], timing);
    animation.pause();
    animations.push(animation);
  };
  const appear = (el: Element | null | undefined) => add(el, { opacity: 0 }, { opacity: 1 });

  appear(root.querySelector("[data-topics-header]"));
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
    },
  };
}
