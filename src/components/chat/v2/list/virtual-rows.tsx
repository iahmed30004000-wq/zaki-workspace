"use client";

import React, { useCallback, useEffect, useRef, useState, type KeyboardEvent } from "react";
import { useVirtualizer } from "@tanstack/react-virtual";
import type { ListItem } from "@/lib/chat/list-folders";
import type { GroupRowModel } from "@/lib/chat/v2/groups";
import { ct } from "@/lib/chat/text";
import { useFlipRows } from "@/lib/chat/v2/phone/use-flip";
import type { RowMenuContext } from "@/components/chat/v2/row-menu";
import { ChatRowItem, RAIL_ROW_HEIGHT, ROW_HEIGHT, ROW_HEIGHT_PHONE, SECTION_HEIGHT } from "./chat-row";
import { GroupRowItem } from "./group-row";

/**
 * C2.2 — the rows of the list, VIRTUAL: only the rows on the screen (and eight beyond each edge) exist in the page, so a company with a thousand
 * conversations scrolls like one with ten. Rows are 72 px, 76 px on the phone (fixed, so nothing measures the page while scrolling).
 *
 * `initialRect` is what the virtualizer believes before the browser has measured: it makes the very first paint (and a server render, as in the
 * tests) already hold the first screenful instead of an empty box.
 *
 * Keyboard: with the focus on a row, ↑ and ↓ move to the previous and next row (scrolling it into view), Enter opens it (the row IS a link).
 */
export const OVERSCAN = 8;
const INITIAL_RECT = { width: 360, height: 720 } as const;
const useBrowserLayoutEffect = typeof window !== "undefined" ? React.useLayoutEffect : React.useEffect;

export function VirtualRows({
  items,
  tall,
  rail = false,
  selectedId,
  userId,
  menu,
  label,
  day,
  onOpenGroup,
  rowPx,
  renderRow,
  head,
  tail,
  pageKey,
  way = null,
  peek = null,
}: {
  items: readonly ListItem[];
  tall: boolean;
  /** the list is folded to a rail of pictures (computer only) */
  rail?: boolean;
  selectedId: string | null;
  userId: string;
  menu: RowMenuContext;
  label: string;
  /** the local date (`useDayKey`): the rows' time labels roll over at midnight */
  day: string;
  /** «مجموعات المواضيع»: a tap on a group row (null: «عام») */
  onOpenGroup?: (group: GroupRowModel) => void;
  /** a screen with rows of its own (the phone's topics screen): their height, and how a row or a group is drawn (nothing given: the list's own) */
  rowPx?: number;
  renderRow?: (item: ListItem) => React.ReactNode | undefined;
  /**
   * «تيليجرام على التلفون»: what stands above the chats and scrolls WITH them, in the same scroller, so the browser itself moves it under the finger (the folders'
   * strip inside it stays at the top: `[data-tg-stick]`). With it given, the rows are a «page» of their own that a sideways finger drags.
   */
  head?: React.ReactNode;
  /** what the page says when it has no rows to draw */
  tail?: React.ReactNode;
  /** another folder is another page */
  pageKey?: string;
  /** the side this page comes in from, when a tap on a tab brought it */
  way?: "next" | "prev" | null;
  /** the folder beside this one while a finger drags the page: its first rows, drawn at that side */
  peek?: { way: "next" | "prev"; items: readonly ListItem[] } | null;
}) {
  const scrollRef = useRef<HTMLDivElement>(null);
  const pageRef = useRef<HTMLDivElement>(null);
  const headed = head !== undefined;
  // how far down the rows begin under what scrolls with them
  const [margin, setMargin] = useState(0);
  useBrowserLayoutEffect(() => {
    const box = scrollRef.current;
    const page = pageRef.current;
    if (!headed || !box || !page) return;
    const measure = () => setMargin((was) => (was === page.offsetTop ? was : page.offsetTop));
    measure();
    if (typeof ResizeObserver === "undefined") return;
    const watch = new ResizeObserver(measure);
    for (const el of box.children) if (el !== page) watch.observe(el);
    return () => watch.disconnect();
  });
  // another folder begins at its top; what is above the folders' strip stays where the person left it
  const lastPage = useRef(pageKey);
  useBrowserLayoutEffect(() => {
    if (lastPage.current === pageKey) return;
    lastPage.current = pageKey;
    const box = scrollRef.current;
    if (!box) return;
    const stuck = box.querySelector<HTMLElement>(":scope > [data-tg-pill-wrap]")?.offsetHeight ?? 0;
    if (box.scrollTop > stuck) box.scrollTop = stuck;
  }, [pageKey]);
  const rowHeight = rowPx ?? (rail ? RAIL_ROW_HEIGHT : tall ? ROW_HEIGHT_PHONE : ROW_HEIGHT);
  const sizeOf = useCallback((index: number) => (items[index]?.type === "section" ? SECTION_HEIGHT : rowHeight), [items, rowHeight]);
  const keyOf = useCallback((index: number) => items[index]?.key ?? index, [items]);
  const virtualizer = useVirtualizer({
    count: items.length,
    getScrollElement: () => scrollRef.current,
    estimateSize: sizeOf,
    getItemKey: keyOf,
    overscan: OVERSCAN,
    initialRect: INITIAL_RECT,
    scrollMargin: margin,
  });

  // the sizes are fixed per row height: if it changes while the list is mounted (a screen that crosses the phone's width) the offsets are worked out again
  useEffect(() => {
    virtualizer.measure();
  }, [rowHeight, margin, virtualizer]);

  // C2.8: a row that moves (a new message sends its chat to the top) slides 150 ms to its place (FLIP) instead of jumping; nothing under reduced motion.
  // The offsets of the rows drawn now are compared with the render before; a change of the row height (a screen that crosses the phone's width) slides nothing.
  const virtualItems = virtualizer.getVirtualItems();
  const starts = new Map<string | number, number>(virtualItems.map((virtual) => [virtual.key as string | number, virtual.start - margin]));
  useFlipRows(
    starts,
    // the element of a row that moved, found by its place in the window (only asked for the rows that moved)
    (key) => {
      const at = virtualItems.find((virtual) => virtual.key === key);
      return at ? scrollRef.current?.querySelector<HTMLElement>(`[data-row-index="${at.index}"]`) : null;
    },
    rowHeight,
  );

  // C2.6: a shortcut (Alt+↓) can open a chat that is outside the window: the selected row is brought into view, and only when it is not already
  useEffect(() => {
    if (!selectedId) return;
    const index = items.findIndex((item) => item.type === "row" && item.id === selectedId);
    if (index >= 0) virtualizer.scrollToIndex(index, { align: "auto" });
    // the list is scrolled to the selection when the selection moves, not when the rows change
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [selectedId]);

  const move = useCallback(
    (from: number, step: 1 | -1) => {
      let next = from + step;
      while (next >= 0 && next < items.length && items[next]!.type !== "row") next += step;
      if (next < 0 || next >= items.length) return;
      virtualizer.scrollToIndex(next);
      // the row may not exist yet (it was outside the window): focus it once it has been drawn
      requestAnimationFrame(() => requestAnimationFrame(() => scrollRef.current?.querySelector<HTMLElement>(`[data-row-index="${next}"] [data-row-link]`)?.focus()));
    },
    [items, virtualizer],
  );

  const onKeyDown = (event: KeyboardEvent<HTMLDivElement>) => {
    if (event.key !== "ArrowDown" && event.key !== "ArrowUp") return;
    // only from a row's own link: the «⋮» beside it is a menu button, and the arrows belong to its menu
    const target = event.target as HTMLElement;
    if (!target.closest<HTMLElement>("[data-row-link]")) return;
    const holder = target.closest<HTMLElement>("[data-row-index]");
    if (!holder) return;
    event.preventDefault();
    move(Number(holder.dataset["rowIndex"]), event.key === "ArrowDown" ? 1 : -1);
  };

  const draw = (item: ListItem) =>
    renderRow?.(item) ?? (item.type === "section" ? (
      <div className="flex h-full items-center border-b border-border/60 px-3 text-xs font-semibold text-fg-muted">{ct("chath.archived", { n: item.count })}</div>
    ) : item.type === "group" ? (
      <GroupRowItem group={item.group} tall={tall} now={new Date()} onOpen={(group) => onOpenGroup?.(group)} />
    ) : (
      <ChatRowItem id={item.id} selected={selectedId === item.id} tall={tall} rail={rail} userId={userId} menu={menu} day={day} />
    ));

  const height = virtualizer.getTotalSize();
  const drawn = virtualItems.map((virtual) => {
    const item = items[virtual.index];
    if (!item) return null;
    return (
      <div key={virtual.key} role="listitem" data-row-index={virtual.index} className="absolute start-0 top-0 w-full" style={{ height: virtual.size, transform: `translateY(${virtual.start - margin}px)` }}>
        {draw(item)}
      </div>
    );
  });

  if (!headed)
    return (
      <div ref={scrollRef} onKeyDown={onKeyDown} data-chat-rows="" className="min-h-0 flex-1 overflow-y-auto overscroll-contain" role="list" aria-label={label}>
        <div className="relative w-full" style={{ height }}>
          {drawn}
        </div>
      </div>
    );

  return (
    <div ref={scrollRef} onKeyDown={onKeyDown} data-chat-rows="" data-tg-scroller="" className="relative min-h-0 flex-1 overflow-y-auto overflow-x-hidden overscroll-contain">
      {head}
      <div key={pageKey} ref={pageRef} data-tg-page="" {...(way ? { "data-tg-folder-way": way } : {})} className="relative w-full">
        {tail ?? (
          <div className="relative w-full" style={{ height }} role="list" aria-label={label}>
            {drawn}
          </div>
        )}
        {peek ? <PeekPage way={peek.way} items={peek.items} rowHeight={rowHeight} top={Math.max(0, (scrollRef.current?.scrollTop ?? 0) - margin)} draw={draw} /> : null}
      </div>
    </div>
  );
}

/** how many rows of the folder beside are drawn: a screenful */
const PEEK_ROWS = 10;

/** The folder beside the one being dragged: it hangs off the page's side, level with what is on the screen, and travels with it. */
function PeekPage({ way, items, rowHeight, top, draw }: { way: "next" | "prev"; items: readonly ListItem[]; rowHeight: number; top: number; draw: (item: ListItem) => React.ReactNode }) {
  return (
    <div data-tg-peek={way} aria-hidden="true" className="pointer-events-none absolute inset-x-0" style={{ top, transform: `translateX(${way === "next" ? 100 : -100}%)` }}>
      {items.slice(0, PEEK_ROWS).map((item) => (
        <div key={item.key} className="w-full" style={{ height: item.type === "section" ? SECTION_HEIGHT : rowHeight }}>
          {draw(item)}
        </div>
      ))}
    </div>
  );
}
