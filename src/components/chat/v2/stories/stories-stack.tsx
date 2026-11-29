"use client";

import React, { useEffect, useRef } from "react";
import { Plus } from "lucide-react";
import { Avatar } from "@/components/ui/avatar";
import { ct } from "@/lib/chat/text";
import { hasUnseen, type Rings } from "@/lib/chat/v2/stories/model";
import type { StoriesFeedDto, StoryPersonDto } from "@/lib/chat/v2/stories/types";
import { cn } from "@/lib/utils";

/**
 * «القصص» on a phone (the owner, 2026-11-29: «غير مكان القصة لانها معوقة الشاشة»), as Telegram keeps them: no row above the chats. A little stack of faces
 * stands in the top bar beside the name; a press opens the row of rings under the bar, over the chats, and a press anywhere else puts it away.
 */
export const STACK_FACES = 3;

/** Whose faces the stack shows, the first of them on top: the ones with something unseen first (the row's own order), then my own. */
export function stackFaces(rings: Rings): StoryPersonDto[] {
  return [...rings.others, ...(rings.mine ? [rings.mine] : [])].slice(0, STACK_FACES);
}

export function StoriesStack({ me, rings, seen, open, onToggle }: { me: StoriesFeedDto["me"]; rings: Rings; seen: ReadonlySet<string>; open: boolean; onToggle: () => void }) {
  const faces = stackFaces(rings);
  return (
    <button
      type="button"
      data-stories-stack=""
      aria-expanded={open}
      aria-label={ct("tgstories.row.label")}
      title={ct("tgstories.row.label")}
      onClick={onToggle}
      className="flex h-11 min-w-11 shrink-0 items-center justify-center rounded-full px-1 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent"
    >
      {faces.length ? (
        faces.map((person, index) => (
          <span
            key={person.userId}
            data-story-ring={!person.mine && hasUnseen(person, seen) ? "unseen" : "seen"}
            className={cn("relative grid place-items-center rounded-full border-2 bg-surface p-px", !person.mine && hasUnseen(person, seen) ? "border-accent" : "border-border", index > 0 && "-ms-3")}
            style={{ zIndex: STACK_FACES - index }}
          >
            <Avatar name={person.name} src={person.avatarUrl} className="size-6 text-[0.65rem]" />
          </span>
        ))
      ) : (
        <span className="relative grid place-items-center">
          <Avatar name={me.name} src={me.avatarUrl} className="size-7 text-xs" />
          <span aria-hidden="true" className="absolute -bottom-0.5 -end-1 grid size-4 place-items-center rounded-full border-2 border-surface bg-accent text-accent-fg">
            <Plus className="size-3" />
          </span>
        </span>
      )}
    </button>
  );
}

/** What stays the stack's own: the stack itself, the opened row, and a menu the row opened (it is drawn at the end of the page). */
const OWN = "[data-stories-stack], [data-stories-panel], [role=menu], [data-radix-popper-content-wrapper]";

/** The row, opened under the bar. A press anywhere else, a scroll of the chats and Escape put it away. */
export function StoriesPanel({ onClose, children }: { onClose: () => void; children: React.ReactNode }) {
  const live = useRef(onClose);
  live.current = onClose;
  useEffect(() => {
    const elsewhere = (event: Event) => {
      const target = event.target as Element | null;
      if (target?.closest?.(OWN)) return;
      live.current();
    };
    const escape = (event: KeyboardEvent) => {
      if (event.key === "Escape") live.current();
    };
    document.addEventListener("pointerdown", elsewhere, true);
    document.addEventListener("scroll", elsewhere, true);
    document.addEventListener("keydown", escape);
    return () => {
      document.removeEventListener("pointerdown", elsewhere, true);
      document.removeEventListener("scroll", elsewhere, true);
      document.removeEventListener("keydown", escape);
    };
  }, []);
  return (
    <div data-stories-panel="" className="absolute inset-x-0 top-full overflow-hidden rounded-b-2xl bg-surface shadow-lg">
      {children}
    </div>
  );
}
