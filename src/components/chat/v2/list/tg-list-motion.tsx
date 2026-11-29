"use client";

import React, { useCallback, useEffect, useRef, useState } from "react";
import { TG_MOTION } from "@/lib/chat/v2/phone/motion";
import { roomToFold, scrollDirection } from "@/lib/chat/v2/list-scroll";

/**
 * «تيليجرام على التلفون»: the two movements of the chat list. Another folder slides in from its side and its pictures fade in after it; scrolling down puts
 * the search pill and the round button away, scrolling back up returns them. The stylesheet (`app/tg-phone.css`) draws both; this only says when.
 */

/** Which way the folders turned last, for as long as the slide and the fade take; null the rest of the time (so a row scrolled into view never replays). */
export function useFolderTurn(at: number, on: boolean): "next" | "prev" | null {
  const before = useRef(at);
  const [way, setWay] = useState<"next" | "prev" | null>(null);
  useEffect(() => {
    const from = before.current;
    before.current = at;
    if (!on || from === at || from < 0 || at < 0) return;
    setWay(at > from ? "next" : "prev");
    const timer = setTimeout(() => setWay(null), TG_MOTION.folderSwitchMs + TG_MOTION.folderAvatarsMs);
    return () => clearTimeout(timer);
  }, [at, on]);
  return way;
}

/** The box that slides. With the switch off it is no box at all. */
export function FolderTurn({ on, folder, way, children }: { on: boolean; folder: string; way: "next" | "prev" | null; children: React.ReactNode }) {
  if (!on) return <>{children}</>;
  return (
    <div className="flex min-h-0 flex-1 flex-col overflow-x-clip">
      <div key={folder} className="flex min-h-0 flex-1 flex-col" {...(way ? { "data-tg-folder-way": way } : {})}>
        {children}
      </div>
    </div>
  );
}

/**
 * «القصص» go away with the search pill (the owner, 2026-11-29): scrolling the chats down folds the row, scrolling back up (or reaching the top) returns it.
 * With the switch off it is no box at all.
 */
export function StoriesFold({ on, away, children }: { on: boolean; away: boolean; children: React.ReactNode }) {
  if (!on) return <>{children}</>;
  return (
    <div data-stories-fold="" data-away={away ? "" : undefined} aria-hidden={away ? true : undefined} {...(away ? ({ inert: "" } as Record<string, string>) : {})} className={`grid shrink-0 ${away ? "grid-rows-[0fr] opacity-0" : "grid-rows-[1fr] opacity-100"}`}>
      <div className="min-h-0 overflow-hidden">{children}</div>
    </div>
  );
}

/** Is the list scrolled down and still going that way (and did it have the room to fold more away when it set off)? Another folder starts at its top. */
export function useListScroll(on: boolean, folder: string): { down: boolean; foldable: boolean; onScroll: (event: React.UIEvent) => void } {
  const [down, setDown] = useState(false);
  const [roomy, setRoomy] = useState(false);
  const last = useRef(0);
  const wasDown = useRef(false);
  useEffect(() => {
    last.current = 0;
    wasDown.current = false;
    setDown(false);
  }, [folder]);
  const onScroll = useCallback(
    (event: React.UIEvent) => {
      const target = event.target as HTMLElement;
      if (!on || !target.hasAttribute?.("data-chat-rows")) return;
      const next = scrollDirection(last.current, target.scrollTop);
      if (next === null) return;
      last.current = target.scrollTop;
      // asked once, as it sets off: after the fold the rows are taller and would answer differently
      if (next && !wasDown.current) setRoomy(roomToFold(target.scrollHeight, target.clientHeight));
      wasDown.current = next;
      setDown(next);
    },
    [on],
  );
  return { down: on && down, foldable: on && down && roomy, onScroll };
}
