"use client";

import React from "react";
import { dkMoves, onComputer } from "@/lib/chat/v2/desktop/motion-level";

/**
 * Scrolling a conversation on a computer («حركات تيليجرام ويب، الجزء 2»، area 6): how long the day stays after the scroll rests, how the «go to the newest»
 * button comes and goes, and the way down to the newest message — a glide of about 400 ms that slows at its end, from near if the way is very long.
 */
export const DK_SCROLL = {
  dayStayMs: 800,
  dayFadeMs: 300,
  /** the button rises from this far below, 250 with a small bounce; its colour comes in 200 */
  jumpRisePx: 72,
  jumpMs: 250,
  glideMs: 400,
  /** further than this many screens: jump to one screen away first, then glide */
  farScreens: 2,
} as const;

/** How long the day stays: the computer's time on a computer, the screen's own elsewhere. */
export const dayStayMs = (otherwise: number): number => (onComputer() ? DK_SCROLL.dayStayMs : otherwise);

/** Where the glide starts from. */
export function glideStart(from: number, end: number, screen: number): number {
  return end - from > screen * DK_SCROLL.farScreens ? end - screen : from;
}

export const easeOut = (t: number): number => 1 - (1 - t) ** 3;

/** Glides a scrolling box to its end and then calls `done`. The end is asked at every frame (rows are measured as they appear). A hand on the wheel stops it. */
export function glideToEnd(box: HTMLElement, done: () => void): () => void {
  const endNow = () => box.scrollHeight - box.clientHeight;
  const start = glideStart(box.scrollTop, endNow(), box.clientHeight);
  box.scrollTop = start;
  let frame = 0;
  let first: number | null = null;
  const stop = () => {
    cancelAnimationFrame(frame);
    box.removeEventListener("wheel", stop);
    box.removeEventListener("pointerdown", stop);
  };
  const step = (now: number) => {
    first ??= now;
    const t = Math.min(1, (now - first) / DK_SCROLL.glideMs);
    box.scrollTop = start + (endNow() - start) * easeOut(t);
    if (t < 1) frame = requestAnimationFrame(step);
    else {
      stop();
      done();
    }
  };
  box.addEventListener("wheel", stop, { passive: true });
  box.addEventListener("pointerdown", stop, { passive: true });
  frame = requestAnimationFrame(step);
  return stop;
}

/**
 * Keeps what was last shown for `ms` after it is gone, where it may move, so it can leave the way it came. `leaving` is true during that time. On a computer only, unless `anywhere`
 * (the phone's «to the newest» button also leaves the way it came: Android, 280 ms).
 */
export function useLingering<T>(value: T | null, ms: number, anywhere = false): { shown: T | null; leaving: boolean } {
  const last = React.useRef<T | null>(value);
  if (value !== null) last.current = value;
  const [gone, setGone] = React.useState(value === null);
  const here = value !== null;
  React.useEffect(() => {
    if (here) {
      setGone(false);
      return;
    }
    if ((!anywhere && !onComputer()) || !dkMoves()) {
      setGone(true);
      return;
    }
    const timer = window.setTimeout(() => setGone(true), ms);
    return () => window.clearTimeout(timer);
  }, [here, ms]);
  if (here) return { shown: value, leaving: false };
  if (gone || (!anywhere && !onComputer()) || !dkMoves()) return { shown: null, leaving: false };
  return { shown: last.current, leaving: true };
}
