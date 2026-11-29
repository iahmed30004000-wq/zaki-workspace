"use client";

import React from "react";
import { DK_MOTION } from "@/lib/chat/v2/desktop/motion.desktop";
import { dkMoves } from "@/lib/chat/v2/desktop/motion-level";
import { tabSlideFrames } from "@/lib/chat/v2/desktop/tab-slide";

/**
 * The computer's change of folder (the reference, movement 4): the new folder's rows come 24 px from their side while they fade in, 300. On a right-to-left page
 * the next folder stands at the left. `at` is the folder's place in the strip; `root` holds the rows (`[data-chat-rows]`). Where nothing may move, and on a
 * phone, nothing does.
 */
export function useDkFolderSlide(at: number, root: React.RefObject<HTMLElement>, on: boolean): void {
  const before = React.useRef(at);
  React.useLayoutEffect(() => {
    const from = before.current;
    before.current = at;
    if (!on || from === at || from < 0 || at < 0 || !dkMoves()) return;
    const rows = root.current?.querySelector<HTMLElement>("[data-chat-rows]");
    if (!rows || typeof rows.animate !== "function") return;
    // the reference's folders move 24 whatever the level
    const frames = tabSlideFrames("med", at > from ? "next" : "prev", getComputedStyle(rows).direction !== "ltr", rows.clientWidth);
    if (frames) rows.animate(frames.incoming, { duration: DK_MOTION.folderSwitch.ms, easing: DK_MOTION.folderSwitch.curve });
  }, [at, on, root]);
}
