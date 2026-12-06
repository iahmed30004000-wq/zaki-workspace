import React from "react";
import { LoadingSpot } from "@/components/ui/loading-spot";
import { ct } from "@/lib/chat/text";
import { cn } from "@/lib/utils";

/**
 * «شاشة المواضيع» / A4: while a conversation is on its way and the device has nothing of it, the screen shows ONE small spinner in the middle,
 * never grey bubbles that pulse (a conversation the device already holds opens from the cache and never reaches this, A1). `frame` (the route's
 * own loading page, where no header or box is up yet) keeps its room for them, drawn as nothing. The words «جارٍ تحميل المحادثة…» are for a screen reader.
 */
export function ChatSkeleton({ frame = false, className }: { /** the header and the box to write in, too */ frame?: boolean; className?: string }) {
  return (
    <div data-chat-skeleton="" className={cn("flex min-h-0 flex-col", className)}>
      {frame ? <div aria-hidden="true" className="invisible h-14 shrink-0" /> : null}
      <LoadingSpot label={ct("chatc.loading")} className="min-h-0" />
      {frame ? <div aria-hidden="true" className="invisible mx-2 mb-2 h-12 shrink-0" /> : null}
    </div>
  );
}
