"use client";

import React from "react";
import { DK_MOTION } from "@/lib/chat/v2/desktop/motion.desktop";
import { dkMoves } from "@/lib/chat/v2/desktop/motion-level";
import { isAnnouncedRemoval, removalsOf, settleOffset } from "@/lib/chat/v2/phone/removals";

/**
 * A message goes, on a computer (the reference «تفكيك تيليجرام ويب», movement 24): its bubble draws in to 30 %, moves half its width toward its own side and
 * fades, while the lines around it close the gap. (The dust is the phone's only.)
 *
 * It looks at the log BEFORE it changes (while the new list is being rendered the page still shows the old one), so every way a message goes is covered: my
 * delete, a batch, «حذف عندي» and somebody else's deletion arriving live. What shrinks is a copy laid where the bubble stood; what slides is each line's content.
 */
const FOLLOW_MS = 450;

/** The shrinking copy's last frame: toward its own side (`1`: the right, `-1`: the left). */
export function shrinkFrames(side: 1 | -1): Keyframe[] {
  return [
    { transform: "translateX(0%) scale(1)", opacity: 1 },
    { transform: `translateX(${side * DK_MOTION.remove.shiftPct}%) scale(${DK_MOTION.remove.toScale})`, opacity: 0 },
  ];
}

interface Plan {
  tops: Map<string, number>;
  screenHeight: number;
  until: number;
  ghosts: { node: HTMLElement; side: 1 | -1 }[];
  sliding: Map<Element, { delta: number; animation: Animation }>;
}

const useBrowserLayoutEffect = typeof window !== "undefined" ? React.useLayoutEffect : React.useEffect;
const rowsIn = (root: Element) => [...root.querySelectorAll<HTMLElement>("[data-row-key]")];

function copyOf(bubble: HTMLElement): HTMLElement {
  const box = bubble.getBoundingClientRect();
  const node = bubble.cloneNode(true) as HTMLElement;
  // it is a picture of what went: nothing may find it, read it or press it
  for (const el of [node, ...node.querySelectorAll<HTMLElement>("[id], [data-message-id], [data-row-key]")]) {
    el.removeAttribute("id");
    el.removeAttribute("data-message-id");
    el.removeAttribute("data-row-key");
  }
  node.setAttribute("aria-hidden", "true");
  node.setAttribute("data-dk-ghost", "");
  Object.assign(node.style, { position: "fixed", left: `${box.left}px`, top: `${box.top}px`, width: `${box.width}px`, height: `${box.height}px`, margin: "0", maxWidth: "none", pointerEvents: "none", zIndex: "5" });
  return node;
}

function look(root: HTMLElement, ids: readonly string[]): Plan {
  const screen = root.getBoundingClientRect();
  const tops = new Map<string, number>();
  for (const row of rowsIn(root)) tops.set(row.dataset.rowKey!, row.getBoundingClientRect().top);
  const ghosts: Plan["ghosts"] = [];
  for (const id of ids) {
    const bubble = root.querySelector<HTMLElement>(`article[data-message-id="${id.replace(/["\\]/g, "\\$&")}"]`);
    if (!bubble) continue;
    const box = bubble.getBoundingClientRect();
    if (box.bottom <= screen.top || box.top >= screen.bottom) continue;
    ghosts.push({ node: copyOf(bubble), side: box.left + box.width / 2 >= screen.left + screen.width / 2 ? 1 : -1 });
  }
  return { tops, screenHeight: screen.height, until: Date.now() + FOLLOW_MS, ghosts, sliding: new Map() };
}

export function useDkDeleteMotion({ enabled, rootRef, messages, conversationId }: { enabled: boolean; rootRef: React.RefObject<HTMLElement>; messages: readonly { id: string; deleted: boolean }[]; conversationId: string }): void {
  const plan = React.useRef<Plan | null>(null);
  const seen = React.useRef({ messages, conversationId });
  if (seen.current.messages !== messages || seen.current.conversationId !== conversationId) {
    const root = rootRef.current;
    if (enabled && root && seen.current.conversationId === conversationId && dkMoves()) {
      const gone = removalsOf(seen.current.messages, messages, isAnnouncedRemoval);
      if (gone.length) plan.current = look(root, gone.map((removal) => removal.id));
    } else plan.current = null;
    seen.current = { messages, conversationId };
  }

  useBrowserLayoutEffect(() => {
    const current = plan.current;
    const root = rootRef.current;
    if (!current || !root) return;
    if (Date.now() > current.until) {
      plan.current = null;
      return;
    }
    const timing = { duration: DK_MOTION.remove.ms, easing: DK_MOTION.remove.curve } as const;
    for (const ghost of current.ghosts.splice(0)) {
      if (typeof ghost.node.animate !== "function") continue;
      // beside the log, inside the conversation, so it keeps the conversation's looks
      (root.parentElement ?? root).appendChild(ghost.node);
      const gone = ghost.node.animate(shrinkFrames(ghost.side), { ...timing, fill: "forwards" });
      const remove = () => ghost.node.remove();
      gone.onfinish = remove;
      window.setTimeout(remove, DK_MOTION.remove.ms + 100);
    }
    for (const row of rowsIn(root)) {
      const before = current.tops.get(row.dataset.rowKey!);
      const content = row.firstElementChild as HTMLElement | null;
      if (before === undefined || !content || typeof content.animate !== "function") continue;
      const delta = settleOffset(before, row.getBoundingClientRect().top, current.screenHeight);
      const running = current.sliding.get(content);
      if (running ? Math.abs(running.delta - delta) < 1 : delta === 0) continue;
      running?.animation.cancel();
      current.sliding.set(content, { delta, animation: content.animate([{ transform: `translateY(${delta}px)` }, { transform: "translateY(0px)" }], timing) });
    }
  });
}
