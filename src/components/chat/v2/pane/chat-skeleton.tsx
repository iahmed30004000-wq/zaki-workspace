import React from "react";
import { ct } from "@/lib/chat/text";
import { cn } from "@/lib/utils";

/**
 * «شاشة المواضيع» (the owner's addendum of 2026-11-28): on a phone with Telegram's look nothing opens onto an empty page. While a conversation is on its
 * way its shape is already there: grey bubbles on both sides (and, where nothing of the screen is up yet, the header and the box to write in). The words
 * «جارٍ تحميل المحادثة…» stay for a screen reader only.
 */
const BUBBLES: readonly { mine: boolean; width: string; height: string }[] = [
  { mine: false, width: "w-3/5", height: "h-12" },
  { mine: false, width: "w-2/5", height: "h-9" },
  { mine: true, width: "w-1/2", height: "h-12" },
  { mine: false, width: "w-4/5", height: "h-20" },
  { mine: true, width: "w-2/5", height: "h-9" },
  { mine: true, width: "w-3/5", height: "h-14" },
  { mine: false, width: "w-1/2", height: "h-12" },
];

const BAR = "animate-pulse bg-surface-1 shadow-sm motion-reduce:animate-none";

function Bubbles() {
  return (
    <div aria-hidden="true" className="flex min-h-0 flex-1 flex-col justify-end gap-2 overflow-hidden px-3 pb-3" dir="ltr">
      {BUBBLES.map((bubble, i) => (
        <div key={i} className={cn("shrink-0 rounded-2xl", BAR, bubble.width, bubble.height, bubble.mine ? "self-end" : "self-start")} />
      ))}
    </div>
  );
}

export function ChatSkeleton({ frame = false, className }: { /** the header and the box to write in, too */ frame?: boolean; className?: string }) {
  return (
    <div data-chat-skeleton="" className={cn("flex min-h-0 flex-col", className)}>
      <p role="status" className="sr-only">
        {ct("chatc.loading")}
      </p>
      {frame ? (
        <div aria-hidden="true" dir="ltr" className="flex h-14 shrink-0 items-center gap-2 px-2 pt-1">
          <div className={cn("size-11 rounded-full", BAR)} />
          <div className={cn("h-11 w-1/2 rounded-full", BAR)} />
        </div>
      ) : null}
      <Bubbles />
      {frame ? <div aria-hidden="true" className={cn("mx-2 mb-2 h-12 shrink-0 rounded-full", BAR)} /> : null}
    </div>
  );
}
