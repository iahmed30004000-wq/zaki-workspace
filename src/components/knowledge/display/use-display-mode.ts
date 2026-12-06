"use client";

import { useCallback, useEffect, useState } from "react";
import { BUILT_IN, choiceKey, isModeOf, resolveMode, type DisplayDefaults, type ModeOf, type Place } from "@/lib/knowledge/display";

/**
 * The look of one place for one person: their own choice (kept on their device, per place) beats the owner's default, which beats the built-in one. The first
 * paint uses the owner's default (the server knows it), and the person's choice replaces it as soon as it is read — a person who never chose sees no change.
 */
export function useDisplayMode<P extends Place>(place: P, userId: string, ownerDefaults: DisplayDefaults): { mode: ModeOf<P>; setMode: (m: ModeOf<P>) => void } {
  const owner = ownerDefaults[place];
  const [choice, setChoice] = useState<unknown>(null);
  useEffect(() => {
    try {
      const saved = localStorage.getItem(choiceKey(userId, place));
      if (isModeOf(place, saved)) setChoice(saved);
    } catch {
      /* the choice just is not remembered */
    }
  }, [userId, place]);
  const setMode = useCallback(
    (m: ModeOf<P>) => {
      setChoice(m);
      try {
        localStorage.setItem(choiceKey(userId, place), m);
      } catch {
        /* not remembered */
      }
    },
    [userId, place],
  );
  return { mode: resolveMode(place, choice, owner) ?? (BUILT_IN[place] as ModeOf<P>), setMode };
}
