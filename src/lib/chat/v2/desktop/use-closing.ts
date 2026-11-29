"use client";

import React from "react";
import { DK_TOKENS } from "@/lib/chat/v2/desktop/motion.desktop";
import { dkMoves } from "@/lib/chat/v2/desktop/motion-level";

/**
 * The info panel's way out on a computer: for the 300 ms after it is closed it stays drawn, the shell's column says `data-leaving` (the stylesheet takes it out
 * of the row and slides it away), and then it is gone. Where nothing may move, and on a phone, it is gone at once.
 */
export function useClosing(open: boolean, computer: boolean, slot: HTMLElement | null): boolean {
  const [shown, setShown] = React.useState(open);
  if (open && !shown) setShown(true);
  const closing = shown && !open && computer;
  React.useLayoutEffect(() => {
    if (open || !shown) return;
    if (!computer || !slot || !dkMoves()) {
      setShown(false);
      return;
    }
    slot.setAttribute("data-leaving", "");
    const timer = window.setTimeout(() => setShown(false), DK_TOKENS.layer.ms);
    return () => {
      window.clearTimeout(timer);
      slot.removeAttribute("data-leaving");
    };
  }, [open, shown, computer, slot]);
  return closing;
}
