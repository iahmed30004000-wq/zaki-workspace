"use client";

import React from "react";
import { DK_TOKENS } from "@/lib/chat/v2/desktop/motion.desktop";
import { dkMoves } from "@/lib/chat/v2/desktop/motion-level";

/**
 * «الرسائل القديمة تختفي والجديدة تظهر» (the reference, section 2): the computer's messages fade in, 200 ms, the first time a conversation's messages are on
 * screen. The old ones are gone at once (the pane holds one conversation), so only the arrival is drawn. A phone is not touched.
 */
export function useDkArrival(box: React.RefObject<HTMLElement>, conversationId: string, ready: boolean): void {
  const played = React.useRef<string | null>(null);
  React.useLayoutEffect(() => {
    if (!ready || played.current === conversationId) return;
    played.current = conversationId;
    if (!dkMoves()) return;
    box.current?.querySelector<HTMLElement>('[role="log"]')?.animate?.([{ opacity: 0 }, { opacity: 1 }], { duration: DK_TOKENS.fade.ms, easing: DK_TOKENS.fade.curve });
  }, [box, conversationId, ready]);
}
