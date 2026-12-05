"use client";

import React, { useCallback, useEffect, useRef, useState } from "react";
import { TG_MOTION, prefersReducedMotion } from "@/lib/chat/v2/phone/motion";
import { scrollDirection } from "@/lib/chat/v2/list-scroll";
import { pullRevealsArchive } from "@/lib/chat/v2/phone/archive-pull";
import { attachFolderPager, type PagerBox, type PagerWay } from "@/lib/chat/v2/phone/folder-pager";

/**
 * «تيليجرام على التلفون»: the movements of the chat list. The search pill, the folders and what stands under them are INSIDE the rows' own scroller
 * (`list/virtual-rows.tsx`, `head`), so the browser moves them under the finger and no script runs for it; this only says, once each time it changes, that the
 * pill has gone and that the list is going down. A sideways finger drags the folder's chats with it (`lib/chat/v2/phone/folder-pager.ts`); a tap on a tab
 * brings the folder in from its side. The stylesheet (`app/tg-phone.css`) draws all of it.
 */

/** this far down the list, the pill is away: the bar shows its search picture instead */
export const PILL_GONE_PX = 40;

/**
 * Which side a folder comes in from, for as long as the slide and the fade take; null the rest of the time (so a row scrolled into view never replays).
 * `dragged`: the finger brought this folder in itself, so it arrives with no slide of its own.
 */
export function useFolderTurn(at: number, on: boolean, dragged?: React.MutableRefObject<boolean>): "next" | "prev" | null {
  const before = useRef(at);
  const [way, setWay] = useState<"next" | "prev" | null>(null);
  useEffect(() => {
    const from = before.current;
    before.current = at;
    if (!on || from === at || from < 0 || at < 0) return;
    if (dragged?.current) {
      dragged.current = false;
      setWay(null);
      return;
    }
    setWay(at > from ? "next" : "prev");
    const timer = setTimeout(() => setWay(null), TG_MOTION.folderSwitchMs + TG_MOTION.folderAvatarsMs);
    return () => clearTimeout(timer);
  }, [at, on, dragged]);
  return way;
}

/**
 * Two marks on the list's box, set straight on the element so that a scroll draws nothing again: `data-tg-pill-gone` (the bar shows its search picture) and
 * `data-tg-scrolled` (going down: the round buttons step away).
 */
export function useTgListTop(on: boolean, box: React.RefObject<HTMLElement>, folder: string): (event: React.UIEvent) => void {
  const last = useRef(0);
  useEffect(() => {
    const el = box.current;
    if (!el) return;
    const top = el.querySelector("[data-tg-scroller]")?.scrollTop ?? 0;
    last.current = top;
    el.removeAttribute("data-tg-scrolled");
    el.toggleAttribute("data-tg-pill-gone", on && top >= PILL_GONE_PX);
  }, [on, folder, box]);
  return useCallback(
    (event: React.UIEvent) => {
      const rows = event.target as HTMLElement;
      if (!on || !rows.hasAttribute?.("data-chat-rows")) return;
      box.current?.toggleAttribute("data-tg-pill-gone", rows.scrollTop >= PILL_GONE_PX);
      const down = scrollDirection(last.current, rows.scrollTop);
      if (down === null) return;
      last.current = rows.scrollTop;
      box.current?.toggleAttribute("data-tg-scrolled", down);
    },
    [on, box],
  );
}

/** The finger that drags a folder's chats, listening on the list's box. */
export function useTgFolderPager(on: boolean, box: React.RefObject<HTMLElement>, turns: { has: (way: PagerWay) => boolean; onPeek: (way: PagerWay | null) => void; onTurn: (way: PagerWay) => void }): void {
  const live = useRef(turns);
  live.current = turns;
  useEffect(() => {
    const el = box.current;
    if (!on || !el) return;
    return attachFolderPager(el as unknown as PagerBox, {
      page: () => el.querySelector<HTMLElement>("[data-tg-page]"),
      width: () => el.clientWidth,
      rtl: () => getComputedStyle(el).direction === "rtl",
      still: () => prefersReducedMotion() || (document.documentElement.getAttribute("data-fx-off") ?? "").split(" ").includes("transitions"),
      has: (way) => live.current.has(way),
      rowOpen: () => document.querySelector('[data-row-swipe-open="true"]') !== null,
      onPeek: (way) => live.current.onPeek(way),
      onTurn: (way) => live.current.onTurn(way),
    });
  }, [on, box]);
}

/** The computer: is the list scrolled down and still going that way? Another folder starts at its top. */
export function useListScroll(on: boolean, folder: string): { down: boolean; onScroll: (event: React.UIEvent) => void } {
  const [down, setDown] = useState(false);
  const last = useRef(0);
  useEffect(() => {
    last.current = 0;
    setDown(false);
  }, [folder]);
  const onScroll = useCallback(
    (event: React.UIEvent) => {
      const target = event.target as HTMLElement;
      if (!on || !target.hasAttribute?.("data-chat-rows")) return;
      const next = scrollDirection(last.current, target.scrollTop);
      if (next === null) return;
      last.current = target.scrollTop;
      setDown(next);
    },
    [on],
  );
  return { down: on && down, onScroll };
}

/**
 * «تيليجرام»: the archive's row is hidden until the person pulls the list down from its top (`pullRevealsArchive`). A finger only; it listens on the list's box and
 * reads the scroller's own `scrollTop` at the touch's start. `onReveal` is called once per pull.
 */
export function useArchivePull(on: boolean, box: React.RefObject<HTMLElement>, rowPx: number, onReveal: () => void): void {
  const reveal = useRef(onReveal);
  reveal.current = onReveal;
  useEffect(() => {
    const el = box.current;
    if (!on || !el) return;
    let from: { x: number; y: number } | null = null;
    const start = (event: TouchEvent) => {
      const scroller = (event.target as Element | null)?.closest?.("[data-tg-scroller]");
      const touch = event.touches[0];
      from = scroller && touch && scroller.scrollTop <= 0 ? { x: touch.clientX, y: touch.clientY } : null;
    };
    const move = (event: TouchEvent) => {
      const touch = event.touches[0];
      if (!from || !touch) return;
      if (pullRevealsArchive({ dy: touch.clientY - from.y, dx: touch.clientX - from.x, scrollTop: 0, rowPx })) {
        from = null;
        reveal.current();
      }
    };
    const stop = () => {
      from = null;
    };
    el.addEventListener("touchstart", start, { passive: true });
    el.addEventListener("touchmove", move, { passive: true });
    el.addEventListener("touchend", stop, { passive: true });
    el.addEventListener("touchcancel", stop, { passive: true });
    return () => {
      el.removeEventListener("touchstart", start);
      el.removeEventListener("touchmove", move);
      el.removeEventListener("touchend", stop);
      el.removeEventListener("touchcancel", stop);
    };
  }, [on, box, rowPx]);
}
