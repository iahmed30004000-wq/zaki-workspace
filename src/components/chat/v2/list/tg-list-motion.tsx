"use client";

import React, { useCallback, useEffect, useRef, useState } from "react";
import { TG_MOTION } from "@/lib/chat/v2/phone/motion";
import { scrollDirection } from "@/lib/chat/v2/list-scroll";
import { foldShift } from "@/lib/chat/v2/phone/list-fold";

/**
 * «تيليجرام على التلفون»: the movements of the chat list. Another folder slides in from its side and its pictures fade in after it; the search pill and what
 * stands with it move with the chats; scrolling down puts the round buttons away, scrolling back up returns them. The stylesheet (`app/tg-phone.css`) draws both; this only says when.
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

/** A part of the list's top that moves with the chats (`lib/chat/v2/phone/list-fold.ts`). With the switch off it is no box at all. */
export function FoldPart({ on, part, mark, children }: { on: boolean; part: "before" | "tabs" | "after"; mark?: React.Ref<HTMLDivElement>; children: React.ReactNode }) {
  if (!on) return <>{children}</>;
  return (
    <div ref={mark} data-tg-fold={part} className="flex shrink-0 flex-col">
      {children}
    </div>
  );
}

const heightOf = (box: HTMLElement, part: string): number => [...box.querySelectorAll<HTMLElement>(`:scope > [data-tg-fold="${part}"]`)].reduce((sum, el) => sum + el.offsetHeight, 0);

/**
 * Measures the parts above the rows and moves them as the rows are scrolled (straight on the elements: no re-draw per frame). `lift` is the room the rows take
 * under those parts; `mark` goes on the folders' part, whose box holds them all. `reset` names what the list shows: another folder starts at its top.
 */
export function useListFold(on: boolean, reset: string): { lift: number; pillGone: boolean; mark: React.RefObject<HTMLDivElement>; scrolled: (rows: HTMLElement) => void } {
  const mark = useRef<HTMLDivElement>(null);
  const sizes = useRef({ before: 0, after: 0 });
  const at = useRef(0);
  const [lift, setLift] = useState(0);
  const [pillGone, setPillGone] = useState(false);
  const apply = useCallback((scrollTop: number) => {
    at.current = scrollTop;
    const box = mark.current?.parentElement;
    if (!box) return;
    const shift = foldShift(scrollTop, sizes.current.before, sizes.current.after);
    box.style.setProperty("--fold-a", `${shift.a}px`);
    box.style.setProperty("--fold-b", `${shift.b}px`);
    box.style.setProperty("--fold-fade", String(shift.fade));
    setPillGone(shift.pillGone);
  }, []);
  useEffect(() => {
    const box = mark.current?.parentElement;
    if (!on || !box || typeof ResizeObserver === "undefined") return;
    const measure = () => {
      sizes.current = { before: heightOf(box, "before"), after: heightOf(box, "after") };
      setLift(sizes.current.before + sizes.current.after);
      apply(at.current);
    };
    const watch = new ResizeObserver(measure);
    box.querySelectorAll<HTMLElement>(':scope > [data-tg-fold]:not([data-tg-fold="tabs"])').forEach((el) => watch.observe(el));
    measure();
    return () => watch.disconnect();
  }, [on, apply]);
  useEffect(() => {
    apply(0);
  }, [reset, apply]);
  const scrolled = useCallback((rows: HTMLElement) => apply(rows.scrollTop), [apply]);
  return { lift: on ? lift : 0, pillGone: on && pillGone, mark, scrolled };
}

/** Is the list scrolled down and still going that way? Another folder starts at its top. `also` hears every scroll of the rows (the list's top moves with them). */
export function useListScroll(on: boolean, folder: string, also?: (rows: HTMLElement) => void): { down: boolean; onScroll: (event: React.UIEvent) => void } {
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
      also?.(target);
      const next = scrollDirection(last.current, target.scrollTop);
      if (next === null) return;
      last.current = target.scrollTop;
      setDown(next);
    },
    [on, also],
  );
  return { down: on && down, onScroll };
}
