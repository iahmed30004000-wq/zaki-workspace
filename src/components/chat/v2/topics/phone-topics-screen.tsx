"use client";

import React, { useEffect, useId, useLayoutEffect, useMemo, useRef, useState } from "react";
import Link from "next/link";
import { useQuery } from "@tanstack/react-query";
import { ArrowRight, ArrowUpDown, BellOff, Building2, FolderPlus, MessageSquarePlus, MoreVertical, Search, X } from "lucide-react";
import { NewTopicDialog } from "@/components/chat/home/new-topic-dialog";
import { ArrangeRows } from "@/components/chat/v2/list/group-arrange";
import { MoveToGroupDialog, NewTopicGroupDialog } from "@/components/chat/v2/list/group-dialogs";
import { GroupTopicsPane, type GroupPick } from "@/components/chat/v2/list/group-topics-pane";
import { VirtualRows } from "@/components/chat/v2/list/virtual-rows";
import type { RowMenuContext } from "@/components/chat/v2/row-menu";
import { TopicStrip } from "@/components/chat/v2/topics/topic-strip";
import { TopicGroupRow, TopicRow, TopicsSkeleton } from "@/components/chat/v2/topics/topic-row";
import { Avatar } from "@/components/ui/avatar";
import { Button } from "@/components/ui/button";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { headerQueryOptions } from "@/lib/chat/cache/queries";
import { useChatList, useChatSpace } from "@/lib/chat/cache/selectors";
import type { ChatRowDto, ConversationHeaderDto } from "@/lib/chat/cache/types";
import { forumItems, forumRows, listRows, normalizeQuery, type ListItem } from "@/lib/chat/list-folders";
import { ct, ctCount } from "@/lib/chat/text";
import { groupedForumItems, groupOfRow } from "@/lib/chat/v2/groups";
import { attachTopicsGestures } from "@/lib/chat/v2/phone/topics-gestures";
import { buildCollapse, type Collapse } from "@/lib/chat/v2/phone/topics-collapse";
import { TG_MOTION, TG_TOPICS_EASE, prefersReducedMotion, tgMotionVars } from "@/lib/chat/v2/phone/motion";
import { navTrail } from "@/lib/chat/v2/phone/nav-trail";
import { stripNeighbour, stripRows, swapWay, TOPICS_SIZE } from "@/lib/chat/v2/phone/topics";
import { usePhoneBack } from "@/lib/chat/v2/phone/use-phone-back";
import { chatHref } from "@/lib/chat/v2/routes";
import { fabHiddenAfter } from "@/lib/chat/v2/topic-icon";
import { useDayKey } from "@/lib/chat/v2/use-day";
import { useChatOrders } from "@/lib/chat/v2/use-orders";
import { useGroupActions, useSpaceGroups } from "@/lib/chat/v2/use-space-groups";
import { useSpaceSections } from "@/lib/chat/v2/use-space-sections";
import { useWarmSpaces } from "@/lib/chat/v2/use-warm-spaces";
import { effectOn } from "@/lib/motion/effects";
import { cn } from "@/lib/utils";
import "@/components/chat/v2/tg-sheets.css";

/**
 * «شاشة المواضيع» (the owner's addendum of 2026-11-28; only a phone with «تيليجرام على التلفون»): a space opens as Telegram's forum does. The header says
 * the space; at the left a strip of the spaces' pictures (the chat list, folded); beside it the topics of the open one. A tap on another picture, or a finger
 * going sideways over the topics, changes the space; a swipe from the left edge goes back to the list and the movement follows the finger.
 *
 * It shows what the forum view shows (the same cache, the same server answers, the same doors for what a manager may do): a computer and a company without
 * the switch keep `ForumView`. The space that is open is the address (`/chat/s/<id>`), so both widths agree on it.
 */
export interface PhoneTopicsScreenProps {
  spaceId: string;
  userId: string;
  guest: boolean;
  rowMenu: boolean;
  canPurge: boolean;
  selectedId: string | null;
  /** counts the arrivals from the chat list: each one plays the collapse (0: the screen was there already) */
  arrival: number;
  /** the address is the list again: the collapse plays backwards, then `onGone` */
  leaving: boolean;
  onGone: () => void;
  /** the chat list under the screen: what collapses */
  listRef: React.RefObject<HTMLElement>;
}

const headerStyle: React.CSSProperties = { height: `calc(${TOPICS_SIZE.headerPx}px + env(safe-area-inset-top))` };
const underHeader: React.CSSProperties = { top: `calc(${TOPICS_SIZE.headerPx}px + env(safe-area-inset-top))` };
const iconButton = "grid size-11 shrink-0 place-items-center rounded-full text-fg hover:bg-surface-2 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent";

/** How many people the space has: the audience of one of its open topics, as that topic's header says it. `asking`: the answer is on its way. */
function useSpaceMembers(rows: readonly ChatRowDto[]): { count: number | null; asking: boolean } {
  const open = rows.find((row) => row.kind === "TOPIC" && !row.restricted && !row.teamId && !row.archived);
  const query = useQuery({ ...headerQueryOptions(open?.id ?? ""), enabled: !!open, select: (header: ConversationHeaderDto) => (header.audience?.type === "SPACE" ? header.audience.count : null) });
  return { count: query.data ?? null, asking: !!open && query.isPending && !query.isError };
}

export function PhoneTopicsScreen({ spaceId, userId, guest, rowMenu, canPurge, selectedId, arrival, leaving, onGone, listRef }: PhoneTopicsScreenProps) {
  const day = useDayKey();
  const searchId = useId();
  const root = useRef<HTMLDivElement>(null);
  const { go, onLinkClick } = usePhoneBack();
  const { space, rows, isPending, isError, refetch } = useChatSpace(spaceId);
  const list = useChatList("all");
  const orders = useChatOrders(!guest);

  const listed = useMemo(() => listRows(list.rows, { scope: list.scope, spaceId: list.spaceId, folder: "all", orders }), [list.rows, list.scope, list.spaceId, orders]);
  const strip = useMemo(() => stripRows(listed, spaceId, space ? { id: space.id, name: space.name } : null), [listed, spaceId, space]);
  const ids = useMemo(() => strip.map((entry) => entry.id), [strip]);
  const here = strip.find((entry) => entry.id === spaceId);
  const title = space?.name ?? here?.title ?? "";

  const [searching, setSearching] = useState(false);
  const [query, setQuery] = useState("");
  const [creating, setCreating] = useState(false);
  const [open, setOpen] = useState<GroupPick | null>(null);
  // the group is on its way back out, to the side it came from
  const [groupLeaving, setGroupLeaving] = useState(false);
  const [arranging, setArranging] = useState(false);
  const [newGroup, setNewGroup] = useState(false);
  const [moving, setMoving] = useState<ChatRowDto | null>(null);
  const [fabHidden, setFabHidden] = useState(false);
  const scrolledTo = useRef(0);
  // another space: what was open belongs to the one before; the new topics come from the side of its picture
  const [shown, setShown] = useState<{ id: string; way: "next" | "prev" | null }>({ id: spaceId, way: null });
  if (shown.id !== spaceId) {
    setShown({ id: spaceId, way: swapWay(ids, shown.id, spaceId) });
    setSearching(false);
    setQuery("");
    setCreating(false);
    setOpen(null);
    setGroupLeaving(false);
    setArranging(false);
    setNewGroup(false);
    setMoving(null);
    setFabHidden(false);
  }

  const words = normalizeQuery(query);
  const topics = useMemo(() => forumRows(rows, spaceId, orders, words), [rows, spaceId, orders, words]);
  const { groups } = useSpaceGroups(spaceId);
  const canManage = space?.canModerate === true;
  const groupMode = groups.length > 0 && !words;
  const generalName = ct("chatgrp.general");
  const items = useMemo(() => (groupMode ? groupedForumItems(topics, groups, generalName, { showEmpty: canManage }) : forumItems(topics)), [groupMode, topics, groups, generalName, canManage]);
  const menu = useMemo<RowMenuContext>(
    () => ({ enabled: rowMenu, canPurge, canModerate: canManage, ...(groupMode && canManage ? { onMoveToGroup: (row: ChatRowDto) => setMoving(row) } : {}) }),
    [rowMenu, canPurge, canManage, groupMode],
  );
  const { reorder } = useGroupActions(spaceId);
  const { sections, settled } = useSpaceSections(spaceId, creating);
  const members = useSpaceMembers(rows);

  // grey bars while a space's topics are on their way; the rows that replace them fade in
  const waited = useRef(new Set<string>());
  const waiting = isPending && !space;
  if (waiting) waited.current.add(spaceId);

  // the topics of the spaces in the strip are asked for before anyone taps them
  useWarmSpaces(ids);

  // another space replaces this screen's address, so «back» still goes to where the person came from
  const goTo = (id: string) => {
    if (id === spaceId) return;
    navTrail.replacing();
    window.history.replaceState(null, "", chatHref.forum(id));
  };

  /* ───────── the collapse: in on arrival, out when the address is the list again ───────── */
  const dragged = useRef(false);
  // the arrival that may still be playing: a way back in the middle of it starts from a clean screen
  const coming = useRef<Collapse | null>(null);
  useLayoutEffect(() => {
    const el = root.current;
    if (!el || arrival === 0) return;
    dragged.current = false;
    if (!effectOn("transitions")) return;
    const collapse = buildCollapse(el, listRef.current, { duration: TG_MOTION.topicsCollapseMs, easing: TG_TOPICS_EASE });
    coming.current = collapse;
    void collapse.play().then(collapse.clear);
    return collapse.clear;
  }, [arrival, listRef]);
  const gone = useRef(onGone);
  gone.current = onGone;
  useLayoutEffect(() => {
    const el = root.current;
    if (!leaving || !el) return;
    // the finger already took the screen away, or this device asks for no movement
    if (dragged.current || !effectOn("transitions")) {
      gone.current();
      return;
    }
    let stillHere = true;
    coming.current?.clear();
    const collapse = buildCollapse(el, listRef.current, { duration: TG_MOTION.topicsCollapseMs, easing: TG_TOPICS_EASE });
    void collapse.reverse().then(() => {
      if (stillHere) gone.current();
    });
    return () => {
      stillHere = false;
      collapse.clear();
    };
  }, [leaving, listRef]);

  /* ───────── the fingers ───────── */
  const live = useRef({ ids, spaceId, goTo, go });
  live.current = { ids, spaceId, goTo, go };
  useEffect(() => {
    const el = root.current;
    if (!el) return;
    return attachTopicsGestures(el, {
      list: () => listRef.current,
      onBack: () => {
        dragged.current = true;
        live.current.go(chatHref.list);
      },
      onSwipe: (way) => {
        const next = stripNeighbour(live.current.ids, live.current.spaceId, way);
        if (next) live.current.goTo(next);
      },
    });
  }, [listRef]);

  const onScrollCapture = (event: React.UIEvent) => {
    const el = event.target as HTMLElement;
    if (!el.hasAttribute?.("data-chat-rows")) return;
    const before = scrolledTo.current;
    scrolledTo.current = el.scrollTop;
    setFabHidden((hidden) => fabHiddenAfter(before, el.scrollTop, hidden));
  };

  const renderRow = (item: ListItem) => {
    if (item.type === "row") return <TopicRow id={item.id} userId={userId} selected={selectedId === item.id} menu={menu} />;
    if (item.type === "group")
      return (
        <TopicGroupRow
          group={item.group}
          onOpen={(group) => {
            setGroupLeaving(false);
            setOpen({ id: group.id, name: group.name, emoji: group.emoji });
          }}
        />
      );
    return undefined;
  };

  /* ───────── one group's topics: in the panel, beside the strip; they come from its side and go back to it ───────── */
  const dropGroup = () => {
    setOpen(null);
    setGroupLeaving(false);
  };
  const closeGroup = () => {
    if (prefersReducedMotion() || !effectOn("transitions")) dropGroup();
    else setGroupLeaving(true);
  };
  // should the end of the movement never be heard (a screen put away in the middle of it), the group still goes
  useEffect(() => {
    if (!groupLeaving) return;
    const timer = setTimeout(dropGroup, TG_MOTION.topicsSwapMs + 80);
    return () => clearTimeout(timer);
    // dropGroup only sets state
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [groupLeaving]);

  // a topic's row is laid out for this screen, whose lines run left to right; the group's pane reads right to left, so its rows are told again
  const renderGroupRow = (item: ListItem) => {
    const drawn = renderRow(item);
    return drawn === undefined ? undefined : <div className="h-full [direction:ltr]">{drawn}</div>;
  };

  const muted = here?.muted === true;
  // the line stays empty until the number of people is in, so it never says one thing and then another; a space that cannot tell it says how many topics
  const subtitle = members.count !== null ? ctCount("chattopics.members", members.count) : space && !members.asking ? ctCount("chatui.forum.topics", rows.filter((row) => !row.archived).length) : " ";
  const canArrange = canManage && groupMode && groups.length > 1;

  return (
    <div
      ref={root}
      data-chat-forum=""
      data-topics-screen=""
      data-space-id={spaceId}
      {...(leaving ? ({ "aria-hidden": true, "data-leaving": "" } as Record<string, unknown>) : {})}
      onScrollCapture={onScrollCapture}
      className={cn("absolute inset-0 z-40 touch-pan-y overflow-hidden text-fg [direction:ltr]", leaving && "pointer-events-none")}
      style={tgMotionVars(["topicsSwapMs", "topicsSwapShiftPx", "topicsRowsFadeMs"])}
    >
      {/* the strip's ground: it comes in over the list's rows while they fold away */}
      <div data-topics-ground="" aria-hidden="true" className="absolute bottom-0 start-0 border-e border-border bg-surface" style={{ width: TOPICS_SIZE.stripPx, ...underHeader }}>
        <div data-topics-pill="" className="absolute inset-y-[7px] rounded-2xl bg-surface-1" style={{ insetInline: TOPICS_SIZE.marginPx }} />
      </div>

      <header data-topics-header="" className="absolute inset-x-0 top-0 flex items-center gap-1 border-b border-border bg-surface-1 px-1 pt-[env(safe-area-inset-top)]" style={headerStyle}>
        <Link href={chatHref.list} scroll={false} prefetch aria-label={ct("chatui.forum.back")} onClick={onLinkClick(chatHref.list)} className={iconButton}>
          <ArrowRight className="size-5" aria-hidden="true" />
        </Link>
        {searching ? (
          <>
            <label htmlFor={searchId} className="sr-only">
              {ct("chattopics.search")}
            </label>
            <input
              id={searchId}
              type="search"
              autoFocus
              value={query}
              onChange={(event) => setQuery(event.currentTarget.value)}
              placeholder={ct("chattopics.search")}
              autoComplete="off"
              enterKeyHint="search"
              dir="rtl"
              className="h-11 min-w-0 flex-1 bg-transparent px-2 text-base text-fg placeholder:text-fg-muted focus-visible:outline-none [&::-webkit-search-cancel-button]:hidden"
            />
            <button
              type="button"
              aria-label={ct("chattopics.search_close")}
              onClick={() => {
                setSearching(false);
                setQuery("");
              }}
              className={iconButton}
            >
              <X className="size-5" aria-hidden="true" />
            </button>
          </>
        ) : (
          <>
            {/* a space's name fades in over the one before it */}
            <div key={spaceId} data-topics-title="" data-way={shown.way ?? undefined} className="flex min-w-0 flex-1 items-center gap-3">
              {title ? <Avatar name={title} className="size-[45px] rounded-[13px] text-base text-on-photo" /> : <span className="size-[45px] shrink-0" />}
              <div className="min-w-0 flex-1 text-start">
                <h2 className="flex min-w-0 items-center gap-1.5 text-[17px] font-medium leading-6">
                  <span dir="rtl" className="min-w-0 truncate">
                    <bdi>{title}</bdi>
                  </span>
                  {muted ? <BellOff className="size-3.5 shrink-0 text-fg-muted" role="img" aria-label={ct("chatui.row.muted")} /> : null}
                </h2>
                <p dir="rtl" data-topics-subtitle="" className="truncate text-end text-sm leading-5 text-fg-muted">
                  {subtitle}
                </p>
              </div>
            </div>
            <button type="button" aria-label={ct("chattopics.search")} data-topics-search="" onClick={() => setSearching(true)} className={iconButton}>
              <Search className="size-5" aria-hidden="true" />
            </button>
          </>
        )}
        {!guest || canManage || space?.canCreateTopic ? (
          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <button type="button" aria-label={ct("chattopics.menu")} data-topics-menu="" className={iconButton}>
                <MoreVertical className="size-5" aria-hidden="true" />
              </button>
            </DropdownMenuTrigger>
            <DropdownMenuContent align="start">
              {space?.canCreateTopic ? (
                <DropdownMenuItem onSelect={() => setCreating(true)}>
                  <MessageSquarePlus className="size-4" aria-hidden="true" />
                  {ct("chath.topic.new")}
                </DropdownMenuItem>
              ) : null}
              {canManage ? (
                <DropdownMenuItem data-new-group-button="" onSelect={() => setNewGroup(true)}>
                  <FolderPlus className="size-4" aria-hidden="true" />
                  {ct("chatgrp.new")}
                </DropdownMenuItem>
              ) : null}
              {canArrange ? (
                <DropdownMenuItem data-groups-arrange="" onSelect={() => setArranging((on) => !on)}>
                  <ArrowUpDown className="size-4" aria-hidden="true" />
                  {ct(arranging ? "chatgrp.arrange_done" : "chatgrp.arrange")}
                </DropdownMenuItem>
              ) : null}
              {!guest ? (
                <DropdownMenuItem asChild>
                  <Link href={`/spaces/${encodeURIComponent(spaceId)}`}>
                    <Building2 className="size-4" aria-hidden="true" />
                    {ct("chattopics.open_space")}
                  </Link>
                </DropdownMenuItem>
              ) : null}
            </DropdownMenuContent>
          </DropdownMenu>
        ) : null}
      </header>

      <TopicStrip spaces={strip} currentId={spaceId} onPick={goTo} style={underHeader} />

      <div data-topics-panel="" className="absolute bottom-0 end-0 overflow-hidden bg-surface-1" style={{ left: TOPICS_SIZE.stripPx, ...underHeader }}>
        <div key={spaceId} data-topics-swap={shown.way ?? undefined} className="flex h-full min-h-0 flex-col">
          {waiting ? (
            <TopicsSkeleton />
          ) : isError && !space ? (
            <div dir="rtl" className="p-3">
              <p role="alert" className="text-sm text-danger">
                {ct("chatui.forum.not_found")}
              </p>
              <button type="button" onClick={() => void refetch()} className="mt-2 inline-flex min-h-11 items-center underline">
                {ct("chath.retry")}
              </button>
            </div>
          ) : arranging && groupMode ? (
            <div dir="rtl" className="flex min-h-0 flex-1 flex-col">
              <button type="button" onClick={() => setArranging(false)} className="min-h-11 border-b border-border text-sm font-semibold text-accent">
                {ct("chatgrp.arrange_done")}
              </button>
              <ArrangeRows listId={`groups-${spaceId}`} entries={groups.map((g) => ({ id: g.id, label: g.name, emoji: g.emoji, imageUrl: g.imageUrl ?? null }))} onReorder={(order) => reorder.mutate(order)} />
            </div>
          ) : items.length === 0 ? (
            <p role="status" dir="rtl" className="px-4 py-6 text-center text-sm text-fg-muted">
              {words ? ct("chatui.empty.search", { query: words }) : ct("chath.no_topics")}
            </p>
          ) : (
            <div data-topics-rows="" data-fresh={waited.current.has(spaceId) ? "" : undefined} className="flex min-h-0 flex-1 flex-col">
              <VirtualRows items={items} tall selectedId={selectedId} userId={userId} menu={menu} label={ct("chatui.forum.rows")} day={day} rowPx={TOPICS_SIZE.rowPx} renderRow={renderRow} />
            </div>
          )}
          {isError && space ? (
            <button type="button" dir="rtl" onClick={() => void refetch()} className="min-h-11 text-sm text-danger underline">
              {ct("chath.load_failed")} {ct("chath.retry")}
            </button>
          ) : null}
        </div>
        {open ? (
          <div
            dir="rtl"
            data-topics-group={groupLeaving ? "out" : "in"}
            onAnimationEnd={(event) => {
              if (groupLeaving && event.target === event.currentTarget) dropGroup();
            }}
            className="absolute inset-0 z-30 bg-surface-1 [direction:rtl]"
          >
            <GroupTopicsPane spaceId={spaceId} group={open} rows={rows} groups={groups} orders={orders} canManage={canManage} variant="screen" userId={userId} menu={menu} selectedId={selectedId} onBack={closeGroup} onEdited={(next) => setOpen((now) => (now ? { ...now, ...next } : now))} rowPx={TOPICS_SIZE.rowPx} renderRow={renderGroupRow} />
          </div>
        ) : null}
        {space?.canCreateTopic && !arranging ? (
          <Button
            type="button"
            variant="fab"
            data-forum-fab=""
            data-topics-fab=""
            data-hidden={fabHidden ? "" : undefined}
            aria-label={ct("chath.topic.new")}
            title={ct("chath.topic.new")}
            tabIndex={fabHidden ? -1 : 0}
            onClick={() => setCreating(true)}
            className="tg-forum-fab absolute bottom-4 end-4 z-20"
            style={tgMotionVars(["barSlideMs"])}
          >
            <MessageSquarePlus className="size-6" aria-hidden="true" />
          </Button>
        ) : null}
      </div>

      {/* the sheets read right to left, as everywhere */}
      <div dir="rtl" className="contents [direction:rtl]">
        {newGroup ? <NewTopicGroupDialog spaceId={spaceId} onClose={() => setNewGroup(false)} /> : null}
        {moving ? <MoveToGroupDialog row={moving} spaceId={spaceId} groups={groups} current={groupOfRow(moving, groups)} onClose={() => setMoving(null)} /> : null}
        {space?.canCreateTopic && creating && settled ? <NewTopicDialog open onOpenChange={setCreating} space={{ id: spaceId, name: space.name, sections }} /> : null}
      </div>
    </div>
  );
}
