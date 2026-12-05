"use client";

import React, { useMemo, useState } from "react";
import Link from "next/link";
import { useQueryClient } from "@tanstack/react-query";
import { BellOff, Lock, Megaphone, Pin, Users } from "lucide-react";
import { RowActionsMenu, rowHasMenu, useRowMenuGestures, type RowMenuContext } from "@/components/chat/v2/row-menu";
import { GroupFace } from "@/components/chat/v2/list/group-face";
import { prefetchConversation } from "@/lib/chat/cache/prefetch";
import { useChatPersonalState, useChatRow } from "@/lib/chat/cache/selectors";
import { hasUnread } from "@/lib/chat/cache/unread";
import type { ChatRowDto } from "@/lib/chat/cache/types";
import type { GroupRowModel } from "@/lib/chat/v2/groups";
import { ct, ctCount } from "@/lib/chat/text";
import { rowChannelWord, rowMarks, rowPinned, rowPreview, rowTimeLabel, unreadText, type RowMark, type RowPreview } from "@/lib/chat/row-preview";
import { chatHref } from "@/lib/chat/v2/routes";
import { TOPICS_SIZE } from "@/lib/chat/v2/phone/topics";
import { topicColourOf } from "@/lib/chat/v2/topic-icon";
import { useRowDraft } from "@/lib/chat/v2/use-draft";
import { useTyping } from "@/lib/realtime/use-realtime";
import { fmtTime12 } from "@/lib/format";
import { cn } from "@/lib/utils";

/**
 * «شاشة المواضيع» — one row of it, as in the target screenshot: the topic's own emoji or a coloured «#» and its name at the LEFT (beside the strip), the time
 * at the right; under them «المرسل: آخر رسالة» on one line, and the unread number at the right. 69 px. The words are Arabic and run right to left inside
 * their own boxes. The row's menu opens with a long press, as on the list.
 */
const PLAIN_EMOJI = "\u{1F4AC}";

function TopicIcon({ row }: { row: ChatRowDto }) {
  const own = row.emoji && row.emoji !== PLAIN_EMOJI ? row.emoji : null;
  // Android: a 28 round bubble at the start of the row; the topic's own emoji stands in it, else a «#» on the topic's colour; the space's «عام» keeps a plain grey «#»
  if (own && !row.system) {
    return (
      <span aria-hidden="true" data-topic-icon={row.id} className="grid size-7 shrink-0 place-items-center text-2xl leading-none">
        {own}
      </span>
    );
  }
  return (
    <span
      aria-hidden="true"
      data-topic-icon={row.id}
      className={cn("grid size-7 shrink-0 place-items-center rounded-full text-base font-bold leading-none", row.system ? "text-fg-muted" : cn("text-on-photo", topicColourOf(row.id)))}
    >
      #
    </span>
  );
}

const MARK_ICON = { muted: BellOff, restricted: Lock, team: Users, announcements: Megaphone, closed: Lock, archived: Lock } as const;

/** the time as the phone says it: «6:49 م» today, the day's name or the date before that */
function whenOf(at: string | undefined): string {
  const label = rowTimeLabel(at);
  return label.includes(":") && at ? fmtTime12(at) : label;
}

function TimeText({ at, strong }: { at: string | undefined; strong: boolean }) {
  const when = whenOf(at);
  if (!when) return null;
  return (
    <time dir="rtl" className={cn("ms-auto shrink-0 ps-2 text-xs tabular-nums", strong ? "text-accent" : "text-fg-muted")}>
      {when}
    </time>
  );
}

function PreviewLine({ preview }: { preview: RowPreview }) {
  return (
    // the line starts at the icon's side, whichever way its words run (Android: «المرسل: النص» hugs the picture's side)
    <p dir="rtl" data-row-preview={preview.tone} className={cn("min-w-0 flex-1 truncate text-[15px] leading-6 text-start", preview.tone === "typing" ? "text-accent" : "text-fg-muted", preview.tone === "deleted" && "italic")}>
      {preview.tone === "draft" ? <span className="text-danger">{ct("chatui.row.draft")} </span> : null}
      {preview.author ? <span className="text-fg">{preview.author}: </span> : null}
      <bdi>{preview.text}</bdi>
    </p>
  );
}

function UnreadPill({ count, muted }: { count: number; muted: boolean }) {
  return (
    <span data-unread-pill="" className={cn("grid h-[22px] min-w-[22px] shrink-0 place-items-center rounded-full px-1.5 text-xs font-semibold leading-none tabular-nums", muted ? "bg-fg-muted/60 text-surface-1" : "bg-accent text-accent-fg")}>
      {count > 0 ? unreadText(count) : <span className="sr-only">{ct("chatui.row.marked_unread")}</span>}
    </span>
  );
}

function Mention() {
  return (
    <span role="img" aria-label={ct("chatui.row.mention")} className="grid size-[22px] shrink-0 place-items-center rounded-full bg-accent text-xs font-semibold leading-none text-accent-fg">
      @
    </span>
  );
}

const ROW_BOX = "relative flex w-full items-center gap-3 overflow-hidden border-b border-border/60 ps-3 pe-3 text-start text-fg";

export function TopicRowView({ row, selected, preview, menu }: { row: ChatRowDto; selected: boolean; preview: RowPreview; menu?: React.ReactNode }) {
  const qc = useQueryClient();
  const unread = hasUnread(row);
  // the mark of an archived topic is the section it stands under
  const marks = rowMarks(row).filter((mark): mark is RowMark => mark.key !== "archived");
  const channel = rowChannelWord(row);
  return (
    <div data-chat-row="" data-topic-row="" data-row-id={row.id} data-kind={row.kind} data-selected={selected ? "true" : "false"} dir="rtl" className={cn(ROW_BOX, selected && "bg-surface-2")} style={{ height: TOPICS_SIZE.rowPx }}>
      <TopicIcon row={row} />
      <div className="flex min-w-0 flex-1 flex-col justify-center gap-0.5">
        <div className="flex min-w-0 items-center gap-1.5">
          <Link
            href={chatHref.conversation(row.id)}
            scroll={false}
            prefetch
            data-row-link=""
            aria-current={selected ? "page" : undefined}
            // the finger is on it: the messages are asked for before the screen opens
            onPointerDown={() => void prefetchConversation(qc, row.id)}
            className="min-w-0 truncate text-base font-bold leading-6 after:absolute after:inset-0 focus-visible:outline-none focus-visible:after:ring-2 focus-visible:after:ring-inset focus-visible:after:ring-accent"
          >
            <bdi>{row.title}</bdi>
          </Link>
          {marks.map((mark) => {
            const Icon = MARK_ICON[mark.key];
            return <Icon key={mark.key} className="size-3.5 shrink-0 text-fg-muted" aria-label={ct(mark.labelKey)} role="img" />;
          })}
          {channel ? <span className="shrink-0 text-xs font-medium text-accent">{channel}</span> : null}
          <TimeText at={row.lastMessage?.at} strong={false} />
        </div>
        <div className="flex min-w-0 items-center gap-2">
          <PreviewLine preview={preview} />
          {row.mentionsUnread > 0 ? <Mention /> : null}
          {unread ? <UnreadPill count={row.unread} muted={row.muted} /> : rowPinned(row) ? <Pin className="size-4 shrink-0 text-fg-muted" aria-label={ct("chath.pinned")} role="img" /> : null}
        </div>
      </div>
      {menu}
    </div>
  );
}

/** The row as the screen draws it: it subscribes to itself by id, so a new message draws this row again and no other. */
export function TopicRow({ id, userId, selected, menu: given }: { id: string; userId: string; selected: boolean; menu: RowMenuContext }) {
  const row = useChatRow(id);
  if (!row) return null;
  return <ConnectedTopicRow row={row} userId={userId} selected={selected} menu={given} />;
}

function ConnectedTopicRow({ row, userId, selected, menu: given }: { row: ChatRowDto; userId: string; selected: boolean; menu: RowMenuContext }) {
  const personal = useChatPersonalState();
  const menu = useMemo<RowMenuContext>(() => ({ ...given, personal: given.personal !== false && personal }), [given, personal]);
  const typing = useTyping(row.id);
  const draft = useRowDraft(userId, row.id, { selected, enabled: true });
  const [open, setOpen] = useState(false);
  const has = rowHasMenu(row, menu);
  const gestures = useRowMenuGestures(() => setOpen(true), has);
  return (
    <div {...gestures} className="contents">
      <TopicRowView row={row} selected={selected} preview={rowPreview(row, { typingNames: typing.typingNames, draft })} menu={has ? <RowActionsMenu row={row} ctx={menu} open={open} onOpenChange={setOpen} openConversationId={selected ? row.id : null} /> : null} />
    </div>
  );
}

/** «مجموعات المواضيع»: a group of topics as one row of the same shape as a topic's (the icon first, the bold name over the newest line, the time at the far end); a tap opens its topics. */
export function TopicGroupRow({ group, onOpen }: { group: GroupRowModel; onOpen: (group: GroupRowModel) => void }) {
  const preview = rowPreview({ kind: "TOPIC", lastMessage: group.last } as ChatRowDto);
  return (
    <button type="button" dir="rtl" data-group-row={group.id ?? "general"} onClick={() => onOpen(group)} aria-label={ct("chatgrp.open_label", { name: group.name })} className={cn(ROW_BOX, "focus-visible:outline focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-accent")} style={{ height: TOPICS_SIZE.rowPx }}>
      <GroupFace emoji={group.emoji} imageUrl={group.imageUrl ?? null} fallback={group.id === null ? "\u{1F5C2}\u{FE0F}" : "\u{1F4C1}"} className="size-7 text-xl" />
      <span className="flex min-w-0 flex-1 flex-col justify-center gap-0.5">
        <span className="flex min-w-0 items-center gap-1.5">
          <span className="min-w-0 truncate text-base font-bold leading-6">
            <bdi>{group.name}</bdi>
          </span>
          {group.restricted ? <Lock className="size-3.5 shrink-0 text-fg-muted" role="img" aria-label={ct("chatgrp.restricted")} /> : null}
          <TimeText at={group.last?.at} strong={false} />
        </span>
        <span className="flex min-w-0 items-center gap-2">
          <PreviewLine preview={group.last ? preview : { tone: "empty", author: null, text: ctCount("chatui.forum.topics", group.topicCount) }} />
          {group.mentions > 0 ? <Mention /> : null}
          {group.unread > 0 ? <UnreadPill count={group.unread} muted={group.muted} /> : null}
        </span>
      </span>
    </button>
  );
}

/** Grey bars in the shape of the rows, while a space's topics are on their way: never a blank screen. */
export function TopicsSkeleton() {
  return (
    <div role="status" aria-label={ct("chath.loading")} data-chat-loading="" data-topics-skeleton="" className="min-h-0 flex-1 overflow-hidden">
      {Array.from({ length: 9 }, (_, i) => (
        <div key={i} aria-hidden="true" className="flex flex-col justify-center gap-2.5 border-b border-border/60 px-3" style={{ height: TOPICS_SIZE.rowPx }}>
          <div className="h-3.5 w-2/5 animate-pulse rounded bg-surface-2 motion-reduce:animate-none" />
          <div className="h-3 w-4/5 animate-pulse rounded bg-surface-2 motion-reduce:animate-none" />
        </div>
      ))}
    </div>
  );
}
