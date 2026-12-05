"use client";

import React, { useEffect, useRef } from "react";
import { Avatar } from "@/components/ui/avatar";
import { cn } from "@/lib/utils";
import { ct, ctCount } from "@/lib/chat/text";
import { unreadText } from "@/lib/chat/row-preview";
import { tgMotionVars } from "@/lib/chat/v2/phone/motion";
import { TOPICS_SIZE, type stripRows } from "@/lib/chat/v2/phone/topics";
import { chatHref } from "@/lib/chat/v2/routes";

/**
 * «شاشة المواضيع» — the strip of pictures at the left: the spaces that have topics, in the chat list's order, 55 px rounded squares 75 px apart, each with
 * its unread number on its bottom corner. A 4 px bar on the screen's edge stands beside the open one and slides to another when it is chosen.
 */
const TOP_PX = 4;
const inset = (TOPICS_SIZE.pitchPx - TOPICS_SIZE.barHeightPx) / 2;

export function TopicStrip({ spaces, currentId, onPick, style }: { spaces: ReturnType<typeof stripRows>; currentId: string; onPick: (id: string) => void; style?: React.CSSProperties }) {
  const box = useRef<HTMLElement>(null);
  const at = spaces.findIndex((space) => space.id === currentId);
  // a space chosen by a swipe may stand below the screen's edge: it is brought into the strip
  useEffect(() => {
    const el = box.current;
    if (!el || at < 0) return;
    const top = TOP_PX + at * TOPICS_SIZE.pitchPx;
    if (top < el.scrollTop) el.scrollTop = top - TOP_PX;
    else if (top + TOPICS_SIZE.pitchPx > el.scrollTop + el.clientHeight - 96) el.scrollTop = top + TOPICS_SIZE.pitchPx - el.clientHeight + 96;
  }, [at]);
  return (
    <nav ref={box} data-topics-strip="" aria-label={ct("chattopics.strip")} className="absolute bottom-0 start-0 overflow-y-auto overflow-x-hidden overscroll-contain [scrollbar-width:none] [&::-webkit-scrollbar]:hidden" style={{ width: TOPICS_SIZE.stripPx, ...style }}>
      <ul className="relative pb-24" style={{ paddingTop: TOP_PX }}>
        {at >= 0 ? (
          <li
            role="presentation"
            aria-hidden="true"
            data-topics-bar=""
            className="absolute start-0 rounded-e-full bg-accent"
            style={{ top: TOP_PX + inset, width: TOPICS_SIZE.barPx, height: TOPICS_SIZE.barHeightPx, transform: `translateY(${at * TOPICS_SIZE.pitchPx}px)`, ...tgMotionVars(["topicsBarMs"]) }}
          />
        ) : null}
        {spaces.map((space) => (
          <li key={space.id} className="flex items-center justify-center" style={{ height: TOPICS_SIZE.pitchPx }}>
            <a
              href={chatHref.forum(space.id)}
              data-strip-item={space.id}
              aria-current={space.id === currentId ? "page" : undefined}
              aria-label={space.unread > 0 ? [space.title, ctCount("chatui.row.unread", space.unread)].join(" - ") : space.title}
              onClick={(event) => {
                if (event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
                event.preventDefault();
                onPick(space.id);
              }}
              className="relative flex flex-col items-center gap-0.5 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent"
              style={{ width: TOPICS_SIZE.stripPx - TOPICS_SIZE.marginPx * 2 }}
            >
              <span data-strip-face="" className="block" style={{ width: TOPICS_SIZE.avatarPx, height: TOPICS_SIZE.avatarPx, borderRadius: TOPICS_SIZE.avatarRadiusPx }}>
                <Avatar name={space.title} colorKey={space.id} className="size-full rounded-full text-sm text-on-photo" />
              </span>
              <span data-strip-label="" className={cn("w-full truncate text-center leading-3", space.id === currentId ? "text-accent" : "text-fg-muted")} style={{ fontSize: TOPICS_SIZE.labelPx }}>
                {space.title}
              </span>
              {space.unread > 0 ? (
                <span data-strip-badge="" aria-hidden="true" className="zk-topics-badge absolute -top-1 end-0 grid place-items-center rounded-full px-1 text-xs font-semibold leading-none tabular-nums" style={{ height: TOPICS_SIZE.badgePx, minWidth: TOPICS_SIZE.badgePx }}>
                  {unreadText(space.unread)}
                </span>
              ) : null}
            </a>
          </li>
        ))}
      </ul>
    </nav>
  );
}
