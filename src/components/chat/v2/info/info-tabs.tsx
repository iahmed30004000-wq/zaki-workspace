"use client";

import React from "react";
import dynamic from "next/dynamic";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { CheckCircle2, FileText, Film, Headphones, Image as ImageIcon, ImagePlay, Link2, Music, Pin, Play, Ticket, Users } from "lucide-react";
import type { ConversationHeaderDto } from "@/server/chat/dto";
import type { LinkItemDto, MediaItemDto, MediaPageDto, WorkTaskDto, WorkTicketDto } from "@/server/chat/media";
import { Avatar } from "@/components/ui/avatar";
import { VerifiedBadge } from "@/components/ui/verified-badge";
import { VoicePlayer } from "@/components/chat/message/voice-player";
import { MediaViewerContext, MediaViewerProvider, safeMediaUrl, viewerItemsOfMedia } from "@/components/chat/v2/media-viewer";
import { useInfoJump } from "@/components/chat/v2/info/info-jump";
import { useSlidingChip } from "@/components/chat/v2/list/folder-tabs";
import { runTabSlide, stillCopyOf, type TabSide } from "@/lib/chat/v2/desktop/tab-slide";
import { ct, ctCount } from "@/lib/chat/text";
import { durationLabel, memberTagKeyOf, membersTabOf, type MembersTab } from "@/lib/chat/v2/info/info-model";
import { activeTabOf, counterKeyOf, emptyKeyOf, isPagedTab, orderTabs, phoneActiveTabOf, safeLinkHref, swipeTabOf, tabAfterKey, tabsOf, type InfoTab, type InfoTabId, type PagedTab } from "@/lib/chat/v2/info/info-tabs";
import { groupLinksByMonth, mergeLinkPages } from "@/lib/chat/v2/info/link-list";
import { EDGE_PX } from "@/lib/chat/v2/phone/edge-swipe";
import { tgMotionVars } from "@/lib/chat/v2/phone/motion";
import type { CommonGroupDto } from "@/server/chat/common-groups";
import { useCommonGroups, useConversationWork, useMediaCounts, useMediaPages, useRefreshOnMessages } from "@/lib/chat/v2/info/use-info-tabs";
import type { PaneMembers } from "@/lib/chat/v2/pane/composer-detail";
import { chatHref } from "@/lib/chat/v2/routes";
import { fmtShort, fmtSize, fmtTime, dayDiff } from "@/lib/format";
import { GifThumb } from "@/components/chat/v2/bubble/gif-image";
import { isGifAttachment } from "@/lib/chat/gifs";
import "@/components/chat/v2/tg-sheets.css";

// the ticket's own window (comments and activity) is heavy and only opened by a tap
const TicketDetailModal = dynamic(() => import("@/components/ticket-detail-modal").then((m) => m.TicketDetailModal), { ssr: false });

const rowBox = "flex min-h-11 w-full items-center gap-3 rounded-lg px-2 py-1.5 text-start text-sm hover:bg-surface-2 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent";
const pillButton = "inline-flex min-h-11 w-full items-center justify-center rounded-lg border border-border px-4 text-sm hover:bg-surface-2 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent";

const whenOf = (at: string): string => (dayDiff(at) === 0 ? fmtTime(at) : fmtShort(at));
const NO_MESSAGES: never[] = [];

/**
 * C3d + S5.4 — THE INFO PANEL'S TABS «الوسائط · الملفات · الروابط · الموسيقى · الصوتيات · الصور المتحركة · الأعضاء · الشغل · المثبّتة».
 *
 * S5.4: the first four are ALWAYS drawn and each says in its own words when there is nothing (a count of zero asks the server for nothing and says it at once; a
 * count that is not known yet says «عم نحمّل…», never «empty» from a guess); «الأعضاء» is drawn for a topic or a group; the old «الشغل» and «المثبّتة» are drawn only
 * with data. A tab's list is asked for only while it is the one shown, newest first, with «عرض المزيد».
 *
 * «اعرض بالمحادثة» scrolls the open conversation to the message (the pane provides how; the phone's info screen has no pane, so it goes to `/chat/<id>?m=<message>`).
 * The server decided what each list holds; nothing here filters a privacy rule again — except that the members come from `membersTabOf`, which lists only what the
 * conversation's own rule allows.
 *
 * `phone` («تيليجرام على التلفون», the phone's info page): the members first, pills that scroll sideways and are swiped between, links under their month with a
 * letter tile, voice notes in the app's own player; `onCounter` hands the page's bar the active tab's line («85 رابطًا»).
 */
export function InfoTabs({ header, people = null, initialTab, phone = false, onCounter, desk = false }: { header: ConversationHeaderDto; people?: PaneMembers | null; initialTab?: InfoTabId; phone?: boolean; onCounter?: (line: string | null) => void; /** the computer's panel: the tabs are a floating pill that sticks under the panel's head */ desk?: boolean }) {
  const router = useRouter();
  const provided = useInfoJump();
  const jump = React.useCallback(
    (messageId: string) => {
      if (provided) provided(messageId);
      else router.push(`${chatHref.conversation(header.id)}?m=${encodeURIComponent(messageId)}`);
    },
    [provided, router, header.id],
  );
  useRefreshOnMessages(header.id);
  const counts = useMediaCounts(header.id);
  const work = useConversationWork(header.id);
  const common = useCommonGroups(header.id, header.kind === "DM");
  const pinned = header.pinnedMessages ?? NO_MESSAGES;
  const membersTab = membersTabOf(header, people);
  const tabs = orderTabs(
    tabsOf({
      counts,
      work: work.data ? { tasks: work.data.tasks.length, tickets: work.data.tickets.length } : null,
      pinned: pinned.length,
      members: membersTab?.total ?? null,
      common: common?.length ?? null,
    }),
    phone,
  );
  const [chosen, setChosen] = React.useState<InfoTabId | null>(initialTab ?? null);
  const active = phone ? phoneActiveTabOf(tabs, chosen) : activeTabOf(tabs, chosen);
  /** which side the new tab's content slides in from (null: nothing was changed yet, nothing slides) */
  const [from, setFrom] = React.useState<TabSide | null>(null);
  const list = React.useRef<HTMLDivElement>(null);
  // the computer's panel: one filled chip that slides to the chosen tab, and the lists that slide as it changes
  const chip = useSlidingChip(list, desk);
  const panel = React.useRef<HTMLDivElement>(null);
  const leaving = React.useRef<{ ghost: HTMLElement; side: TabSide } | null>(null);
  React.useLayoutEffect(() => {
    const change = leaving.current;
    leaving.current = null;
    if (!change || !panel.current) return;
    return runTabSlide(panel.current, change.ghost, change.side);
  }, [chosen]);
  const finger = React.useRef<{ x: number; y: number } | null>(null);
  // the line of the bar follows the active tab; a number that is not known yet is not said
  const shownTab = tabs.find((t) => t.id === active);
  const countKnown = shownTab !== undefined && (shownTab.id === "members" || shownTab.id === "pinned" || shownTab.id === "groups" || (shownTab.id === "work" ? Boolean(work.data) : counts !== null));
  const counter = shownTab && countKnown ? ct(counterKeyOf(shownTab.id, shownTab.count), { n: shownTab.count }) : null;
  React.useEffect(() => {
    onCounter?.(counter);
  }, [counter, onCounter]);
  if (!active) return null;

  const choose = (next: InfoTabId) => {
    const order = tabs.map((t) => t.id);
    const side: TabSide = order.indexOf(next) > order.indexOf(active) ? "next" : "prev";
    setFrom(side);
    if (desk && next !== active) {
      const body = panel.current?.querySelector<HTMLElement>(":scope > [data-info-tab-body]");
      leaving.current = body ? { ghost: stillCopyOf(body), side } : null;
    }
    setChosen(next);
    if (!phone) return;
    // the chosen pill comes into view inside its own row (the page itself never moves)
    requestAnimationFrame(() => {
      const row = list.current;
      const pill = row?.querySelector<HTMLElement>(`[data-info-tab="${next}"]`);
      if (!row || !pill) return;
      const a = pill.getBoundingClientRect();
      const b = row.getBoundingClientRect();
      row.scrollBy({ left: a.left + a.width / 2 - (b.left + b.width / 2) });
    });
  };
  const swipe: React.HTMLAttributes<HTMLDivElement> = {
    onPointerDown: (event) => {
      // the screen's edges belong to the swipe back
      finger.current = event.pointerType === "touch" && event.clientX > EDGE_PX && event.clientX < window.innerWidth - EDGE_PX ? { x: event.clientX, y: event.clientY } : null;
    },
    onPointerUp: (event) => {
      const start = finger.current;
      finger.current = null;
      if (!start) return;
      const next = swipeTabOf(tabs, active, event.clientX - start.x, event.clientY - start.y, document.documentElement.dir !== "ltr");
      if (next) choose(next);
    },
    onPointerCancel: () => {
      finger.current = null;
    },
  };

  const onKeyDown = (event: React.KeyboardEvent) => {
    const next = tabAfterKey(tabs, active, event.key);
    if (!next) return;
    event.preventDefault();
    choose(next);
    // the roving focus follows the choice
    requestAnimationFrame(() => document.getElementById(`info-tab-${next}`)?.focus());
  };
  const known = (id: PagedTab): number | null => (counts ? tabs.find((t) => t.id === id)?.count ?? 0 : null);

  const body = isPagedTab(active) ? (
    <PagedPanel key={active} header={header} tab={active} jump={jump} count={known(active)} phone={phone} desk={desk} />
  ) : active === "groups" ? (
    <CommonPanel groups={common ?? []} />
  ) : active === "members" ? (
    <MembersPanel model={membersTab} pending={people === null} tags={header.tgLook !== false} phone={phone} />
  ) : active === "work" ? (
    <WorkPanel header={header} jump={jump} tasks={work.data?.tasks ?? []} tickets={work.data?.tickets ?? []} />
  ) : (
    <PinnedPanel pins={pinned} jump={jump} />
  );

  if (phone) {
    return (
      <section data-info-tabs data-info-tabs-phone="" className="mx-3 mb-3 mt-3">
        <div ref={list} role="tablist" aria-label={ct("chatinfo.tabs.label")} onKeyDown={onKeyDown} className="tg-no-scrollbar mx-auto flex w-fit max-w-full gap-1 overflow-x-auto rounded-full bg-surface-1 p-1 shadow-card">
          {tabs.map((tab) => (
            <TabButton key={tab.id} tab={tab} selected={tab.id === active} onSelect={() => choose(tab.id)} phone />
          ))}
        </div>
        <div role="tabpanel" id={`info-panel-${active}`} aria-labelledby={`info-tab-${active}`} data-info-tab-panel={active} {...swipe} className="mt-2 min-h-[50dvh] touch-pan-y overflow-hidden rounded-2xl bg-surface-1 shadow-card">
          <div key={active} data-from={from ?? undefined} className={from ? "tg-tab-in p-2" : "p-2"} style={tgMotionVars(["tabSwitchMs"])}>
            {body}
          </div>
        </div>
      </section>
    );
  }

  if (desk) {
    return (
      <section data-info-tabs data-info-tabs-desk="">
        <div data-info-sticky="">
          <div ref={list} role="tablist" aria-label={ct("chatinfo.tabs.label")} onKeyDown={onKeyDown} className="tg-no-scrollbar flex gap-1 overflow-x-auto">
            <span ref={chip} aria-hidden="true" data-dk-chip="" className="pointer-events-none absolute" />
            {tabs.map((tab) => (
              <TabButton key={tab.id} tab={tab} selected={tab.id === active} onSelect={() => choose(tab.id)} />
            ))}
          </div>
        </div>
        <div ref={panel} role="tabpanel" id={`info-panel-${active}`} aria-labelledby={`info-tab-${active}`} data-info-tab-panel={active} className="px-2 pb-3 pt-1">
          <div key={active} data-info-tab-body="">
            {body}
          </div>
        </div>
      </section>
    );
  }

  return (
    <section data-info-tabs className={header.tgLook !== false ? "mx-3 mb-3 mt-2 rounded-2xl bg-surface-1 shadow-card" : "mt-2 border-t border-border bg-surface-1"}>
      <div role="tablist" aria-label={ct("chatinfo.tabs.label")} onKeyDown={onKeyDown} className={header.tgLook !== false ? "m-2 flex flex-wrap gap-1 rounded-full bg-surface-2 p-1" : "flex flex-wrap gap-1 px-2 py-2"}>
        {tabs.map((tab) => (
          <TabButton key={tab.id} tab={tab} selected={tab.id === active} onSelect={() => choose(tab.id)} />
        ))}
      </div>
      <div role="tabpanel" id={`info-panel-${active}`} aria-labelledby={`info-tab-${active}`} data-info-tab-panel={active} className="px-2 pb-3 pt-1">
        {body}
      </div>
    </section>
  );
}

const TAB_ICONS = { media: ImageIcon, files: FileText, links: Link2, music: Music, voice: Headphones, gifs: ImagePlay, members: Users } as const;

function TabButton({ tab, selected, onSelect, phone = false }: { tab: InfoTab; selected: boolean; onSelect: () => void; /** a pill of the phone's row: its number is in the page's bar, not here */ phone?: boolean }) {
  return (
    <button
      type="button"
      role="tab"
      id={`info-tab-${tab.id}`}
      aria-selected={selected}
      aria-controls={`info-panel-${tab.id}`}
      tabIndex={selected ? 0 : -1}
      data-info-tab={tab.id}
      onClick={onSelect}
      className={`inline-flex min-h-11 items-center gap-1.5 rounded-full px-3 text-sm focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent ${phone ? "min-h-9 shrink-0 whitespace-nowrap px-4 " : ""}${selected ? "bg-accent/10 font-semibold text-accent" : "text-fg hover:bg-surface-2"}`}
    >
      <span className="flex-1">{ct(tab.labelKey)}</span>
      {tab.count > 0 && !phone ? (
        <span aria-hidden="true" className="text-sm tabular-nums text-fg-muted">
          {tab.count}
        </span>
      ) : null}
    </button>
  );
}

/** What a tab says when there is nothing in it: the tab's own icon and sentence. */
function Empty({ tab, children }: { tab: PagedTab | "members"; children?: React.ReactNode }) {
  return (
    <div data-info-empty={tab} className="flex flex-col items-center gap-2 px-4 py-8 text-center text-sm text-fg-muted">
      {React.createElement(TAB_ICONS[tab], { "aria-hidden": true, className: "size-8" })}
      <p>{ct(emptyKeyOf(tab))}</p>
      {children}
    </div>
  );
}

// ───────────────────────────── the paged tabs ─────────────────────────────

/** `count` is what the counts door said for this tab (null: not known yet). Zero asks for nothing and says «empty» at once. */
function PagedPanel({ header, tab, jump, count, phone, desk }: { header: ConversationHeaderDto; tab: PagedTab; jump: (messageId: string) => void; count: number | null; phone: boolean; desk: boolean }) {
  const query = useMediaPages(header.id, tab, count !== 0);
  // the computer: a list that had to be waited for fades in over its spinner (one that was already here only slides with its tab)
  const waited = React.useRef(false);
  if (count !== 0 && query.isPending) waited.current = true;
  const pages: MediaPageDto[] = query.data?.pages ?? [];
  const items = pages.flatMap((p) => p.items);
  const links = mergeLinkPages(pages.map((p) => p.links));
  const empty = items.length === 0 && links.length === 0;
  return (
    <div data-info-list={tab} {...(desk && waited.current && !query.isPending ? { "data-dk-arrived": "" } : {})}>
      {count === 0 ? (
        <Empty tab={tab} />
      ) : query.isError && empty ? (
        <p role="alert" className="flex flex-col items-center gap-2 p-3 text-center text-sm text-fg-muted">
          {ct("chatinfo.failed")}
          <button type="button" onClick={() => void query.refetch()} className={pillButton}>
            {ct("chatinfo.retry")}
          </button>
        </p>
      ) : query.isPending && desk ? (
        <p role="status" data-dk-wait="">
          <span aria-hidden="true" data-dk-spinner="" />
          <span className="sr-only">{ct("chatinfo.loading")}</span>
        </p>
      ) : query.isPending ? (
        <p role="status" className="p-3 text-center text-sm text-fg-muted">
          {ct("chatinfo.loading")}
        </p>
      ) : empty && !query.hasNextPage ? (
        <Empty tab={tab} />
      ) : tab === "media" ? (
        <MediaGrid header={header} items={items} />
      ) : tab === "gifs" ? (
        // «GIF»: the same grid and the same viewer, fed by the list of GIFs alone (the server chose them by what the file IS)
        <MediaGrid header={header} items={items} />
      ) : tab === "files" ? (
        <FileRows items={items} jump={jump} />
      ) : tab === "music" ? (
        <MusicRows items={items} jump={jump} />
      ) : tab === "voice" ? (
        phone ? <PhoneVoiceRows items={items} jump={jump} /> : <VoiceRows items={items} jump={jump} />
      ) : phone ? (
        <PhoneLinkRows links={links} jump={jump} />
      ) : (
        <LinkRows links={links} jump={jump} />
      )}
      {query.hasNextPage ? (
        <button type="button" data-info-more onClick={() => void query.fetchNextPage()} disabled={query.isFetchingNextPage} className={`${pillButton} mt-2`}>
          {query.isFetchingNextPage ? ct("chatinfo.loading") : ct("chatinfo.more")}
        </button>
      ) : null}
    </div>
  );
}

/** A tile's picture says when it is here: the computer's stylesheet fades it in (one the browser already had says so as it is drawn). */
const markLoaded = (img: HTMLImageElement) => img.setAttribute("data-loaded", "");
const markIfLoaded = (img: HTMLImageElement | null) => {
  if (img?.complete) markLoaded(img);
};

/** The grid of pictures and videos; a tap opens the viewer (the pane's own when there is one, so it also steps through what is loaded in the conversation). */
function MediaGrid({ header, items }: { header: ConversationHeaderDto; items: MediaItemDto[] }) {
  const source = React.useContext(MediaViewerContext);
  const jump = useInfoJump();
  const grid = <Tiles header={header} items={items} />;
  // outside a pane (the phone's info screen) the viewer is a provider of its own, fed only by the route
  return source ? grid : <MediaViewerProvider messages={NO_MESSAGES} conversationId={header.id} {...(jump ? { onShowInChat: jump } : {})}>{grid}</MediaViewerProvider>;
}

function Tiles({ header, items }: { header: ConversationHeaderDto; items: MediaItemDto[] }) {
  const source = React.useContext(MediaViewerContext);
  const viewerItems = React.useMemo(() => viewerItemsOfMedia(items), [items]);
  return (
    <ul data-info-media-grid className="grid grid-cols-3 gap-1">
      {items.map((item) => {
        const src = safeMediaUrl(item.attachment.url);
        if (!src) return null;
        const video = item.attachment.kind === "VIDEO";
        const length = video ? durationLabel(item.attachment.durationMs) : null;
        return (
          <li key={item.id}>
            <button
              type="button"
              data-info-media-item={item.id}
              aria-label={ct(video ? "chatinfo.media.video" : "chatinfo.media.open", { name: item.attachment.name })}
              onClick={() => source?.open?.({ startId: item.id, fallback: viewerItems, canReadImages: header.imageOcr === true })}
              className="relative grid aspect-square w-full place-items-center overflow-hidden rounded-lg bg-surface-2 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent"
            >
              {video ? (
                <>
                  {/* the icon is the fallback under the frame: a video the browser cannot read stays a tile with a film on it */}
                  <Film aria-hidden="true" className="absolute size-8 text-fg-muted" />
                  {/* a FRAME of the video (the first moment, from the file's beginning only: `preload="metadata"` asks for a range, never the whole file; no sound, no playing) */}
                  <video
                    src={`${src}#t=0.1`}
                    preload="metadata"
                    muted
                    playsInline
                    tabIndex={-1}
                    aria-hidden="true"
                    draggable={false}
                    data-info-video-frame=""
                    className="pointer-events-none relative size-full object-cover"
                  />
                  <span data-info-play="" aria-hidden="true" className="absolute inset-0 grid place-items-center">
                    <span className="grid size-9 place-items-center rounded-full bg-scrim text-on-photo">
                      <Play className="size-4" />
                    </span>
                  </span>
                  {length ? (
                    <span aria-hidden="true" data-info-length="" className="absolute bottom-1 start-1 rounded bg-scrim px-1 text-xs tabular-nums text-on-photo">
                      {length}
                    </span>
                  ) : null}
                </>
              ) : header.gifs === true && isGifAttachment(item.attachment) ? (
                <GifThumb src={src} alt="" />
              ) : (
                // eslint-disable-next-line @next/next/no-img-element -- our own attachment address (checked above); a small tile of the real file
                <img ref={markIfLoaded} onLoad={(event) => markLoaded(event.currentTarget)} onError={(event) => markLoaded(event.currentTarget)} src={src} alt="" loading="lazy" decoding="async" draggable={false} className="size-full object-cover" />
              )}
            </button>
          </li>
        );
      })}
    </ul>
  );
}

function Meta({ authorName, at }: { authorName: string; at: string }) {
  return (
    <span className="block truncate text-xs text-fg-muted">
      <bdi>{authorName}</bdi> · {whenOf(at)}
    </span>
  );
}

function ShowButton({ messageId, jump }: { messageId: string; jump: (messageId: string) => void }) {
  return (
    <button type="button" data-info-show={messageId} onClick={() => jump(messageId)} className="shrink-0 rounded-lg px-2 py-2 text-xs font-semibold text-accent hover:bg-surface-2 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent">
      {ct("chatinfo.show")}
    </button>
  );
}

function FileRows({ items, jump }: { items: MediaItemDto[]; jump: (messageId: string) => void }) {
  return (
    <ul className="divide-y divide-border">
      {items.map((item) => {
        const href = safeMediaUrl(item.attachment.url);
        return (
          <li key={item.id} className="flex items-center gap-1">
            {href ? (
              <a href={href} download={item.attachment.name} aria-label={ct("chatinfo.file.download", { name: item.attachment.name })} className={`${rowBox} min-w-0 flex-1`}>
                <FileText aria-hidden="true" className="size-6 shrink-0 text-fg-muted" />
                <span className="min-w-0 flex-1">
                  <bdi className="block truncate">{item.attachment.name}</bdi>
                  <span className="block truncate text-xs text-fg-muted">
                    {fmtSize(item.attachment.size)} · <bdi>{item.authorName}</bdi> · {whenOf(item.at)}
                  </span>
                </span>
              </a>
            ) : null}
            <ShowButton messageId={item.messageId} jump={jump} />
          </li>
        );
      })}
    </ul>
  );
}

function VoiceRows({ items, jump }: { items: MediaItemDto[]; jump: (messageId: string) => void }) {
  return (
    <ul className="divide-y divide-border">
      {items.map((item) => {
        const src = safeMediaUrl(item.attachment.url);
        return (
          <li key={item.id} className="flex flex-col gap-1 py-2">
            <span className="flex items-center gap-1">
              <span className="min-w-0 flex-1 px-2">
                <Meta authorName={item.authorName} at={item.at} />
              </span>
              <ShowButton messageId={item.messageId} jump={jump} />
            </span>
            {src ? <audio controls preload="none" src={src} aria-label={ct("chatinfo.voice.player", { name: item.attachment.name })} className="h-10 w-full" /> : null}
          </li>
        );
      })}
    </ul>
  );
}

/** «الموسيقى»: every sound that is not a recorded voice note, under its own name (a song has one; a voice note does not), played where it is listed. */
function MusicRows({ items, jump }: { items: MediaItemDto[]; jump: (messageId: string) => void }) {
  return (
    <ul data-info-music="" className="divide-y divide-border">
      {items.map((item) => {
        const src = safeMediaUrl(item.attachment.url);
        const length = durationLabel(item.attachment.durationMs);
        return (
          <li key={item.id} data-info-music-row={item.id} className="flex flex-col gap-1 py-2">
            <span className="flex items-center gap-3 px-2">
              <span aria-hidden="true" className="grid size-10 shrink-0 place-items-center rounded-full bg-accent/10 text-accent">
                <Music className="size-5" />
              </span>
              <span className="min-w-0 flex-1">
                <bdi className="block truncate text-sm font-semibold">{item.attachment.name}</bdi>
                <span className="block truncate text-xs text-fg-muted">
                  {length ? <>{length} · </> : null}
                  {fmtSize(item.attachment.size)} · <bdi>{item.authorName}</bdi> · {whenOf(item.at)}
                </span>
              </span>
              <ShowButton messageId={item.messageId} jump={jump} />
            </span>
            {src ? <audio controls preload="none" src={src} aria-label={ct("chatinfo.music.player", { name: item.attachment.name })} className="h-10 w-full" /> : null}
          </li>
        );
      })}
    </ul>
  );
}

/** The phone's voice tab: each note in the app's own player (one note at a time, the same speed as in the conversation). */
function PhoneVoiceRows({ items, jump }: { items: MediaItemDto[]; jump: (messageId: string) => void }) {
  return (
    <ul className="divide-y divide-border">
      {items.map((item) => {
        const src = safeMediaUrl(item.attachment.url);
        return (
          <li key={item.id} data-info-voice={item.id} className="px-2 py-2">
            {src ? <VoicePlayer src={src} peaks={item.attachment.peaks} durationMs={item.attachment.durationMs ?? 0} /> : null}
            <span className="flex items-center gap-1">
              <span className="min-w-0 flex-1">
                <Meta authorName={item.authorName} at={item.at} />
              </span>
              <ShowButton messageId={item.messageId} jump={jump} />
            </span>
          </li>
        );
      })}
    </ul>
  );
}

/** The phone's links: under the month they came in, a tile with a letter (or the card's picture), the name, the card's words and the address. */
function PhoneLinkRows({ links, jump }: { links: LinkItemDto[]; jump: (messageId: string) => void }) {
  return (
    <div data-info-links="">
      {groupLinksByMonth(links).map((month) => (
        <section key={month.key} data-info-month={month.key}>
          <h4 className="rounded-lg bg-surface-2 px-3 py-1 text-xs font-semibold text-fg-muted">{month.label}</h4>
          <ul className="divide-y divide-border">
            {month.links.map((link) => {
              const href = safeLinkHref(link.url);
              const picture = link.image && link.image.startsWith("/api/chat/messages/") ? link.image : null;
              const name = link.title ?? link.siteName ?? link.host ?? link.url;
              return (
                <li key={link.id} className="flex items-start gap-3 px-1 py-2.5">
                  <span aria-hidden="true" data-info-link-letter="" className="grid size-12 shrink-0 place-items-center overflow-hidden rounded-lg bg-surface-2 text-xl font-semibold uppercase text-fg-muted">
                    {picture ? (
                      // eslint-disable-next-line @next/next/no-img-element -- the card's picture, served by our own preview door
                      <img src={picture} alt="" loading="lazy" decoding="async" draggable={false} className="size-full object-cover" />
                    ) : (
                      ([...(link.host || name)][0] ?? "")
                    )}
                  </span>
                  <span className="min-w-0 flex-1">
                    <bdi className="block truncate text-[15px] font-semibold text-fg">{name}</bdi>
                    {link.description ? <bdi className="line-clamp-2 text-[13px] leading-5 text-fg">{link.description}</bdi> : null}
                    {href ? (
                      <a href={href} target="_blank" rel="noopener noreferrer nofollow" aria-label={ct("chatinfo.link.open", { url: link.url })} dir="ltr" className="block truncate py-0.5 text-end text-[13px] text-accent">
                        {link.url}
                      </a>
                    ) : (
                      <bdi className="block truncate text-[13px] text-fg-muted">{link.url}</bdi>
                    )}
                    <Meta authorName={link.authorName} at={link.at} />
                  </span>
                  <ShowButton messageId={link.messageId} jump={jump} />
                </li>
              );
            })}
          </ul>
        </section>
      ))}
    </div>
  );
}

/** Every address found in the messages: the host, and the card's title when a card was made for THAT address; otherwise the address itself. */
function LinkRows({ links, jump }: { links: LinkItemDto[]; jump: (messageId: string) => void }) {
  return (
    <ul data-info-links className="divide-y divide-border">
      {links.map((link) => {
        const href = safeLinkHref(link.url);
        const picture = link.image && link.image.startsWith("/api/chat/messages/") ? link.image : null;
        const text = (
          <>
            <span aria-hidden="true" className="grid size-10 shrink-0 place-items-center overflow-hidden rounded-lg bg-surface-2 text-fg-muted">
              {picture ? (
                // eslint-disable-next-line @next/next/no-img-element -- the card's picture, served by our own preview door
                <img src={picture} alt="" loading="lazy" decoding="async" draggable={false} className="size-full object-cover" />
              ) : (
                <Link2 className="size-5" />
              )}
            </span>
            <span className="min-w-0 flex-1">
              <bdi className="block truncate font-semibold">{link.title ?? link.url}</bdi>
              <bdi className="block truncate text-xs text-accent">{link.host || link.siteName || link.url}</bdi>
              <Meta authorName={link.authorName} at={link.at} />
            </span>
          </>
        );
        return (
          <li key={link.id} className="flex items-center gap-1">
            {href ? (
              <a href={href} target="_blank" rel="noopener noreferrer nofollow" aria-label={ct("chatinfo.link.open", { url: link.url })} className={`${rowBox} min-w-0 flex-1`}>
                {text}
              </a>
            ) : (
              // not an ordinary web address: shown, never a link
              <div className={`${rowBox} min-w-0 flex-1 hover:bg-transparent`}>{text}</div>
            )}
            <ShowButton messageId={link.messageId} jump={jump} />
          </li>
        );
      })}
    </ul>
  );
}

// ───────────────────────────── «مجموعات مشتركة» ─────────────────────────────

/** The groups and topics the two people of a private chat share; a row opens it. The server decided the list. */
function CommonPanel({ groups }: { groups: CommonGroupDto[] }) {
  return (
    <ul data-info-common="" className="divide-y divide-border">
      {groups.map((g) => (
        <li key={g.id}>
          <Link href={chatHref.conversation(g.id)} data-info-common-row={g.id} className={`${rowBox} min-h-14`}>
            <span aria-hidden="true" className="grid size-10 shrink-0 place-items-center rounded-full bg-surface-2 text-lg text-fg-muted">
              {g.emoji || <Users className="size-5" />}
            </span>
            <span className="min-w-0 flex-1">
              <bdi className="block truncate font-semibold">{g.title}</bdi>
              {g.spaceName ? <bdi className="block truncate text-xs text-fg-muted">{g.spaceName}</bdi> : null}
            </span>
          </Link>
        </li>
      ))}
    </ul>
  );
}

// ───────────────────────────── «الأعضاء» ─────────────────────────────

/**
 * The people of an open topic, a restricted topic (only the names the door gave) or a group. Nobody to list (a topic of a section, a restricted topic whose people
 * were not given, people not loaded yet) says so and shows the count the header carries — never a name from another list.
 */
function MembersPanel({ model, pending, tags, phone }: { model: MembersTab | null; pending: boolean; /** «شكل تيليجرام» (`tgLook`): the rank tag after a name */ tags: boolean; /** the phone's page: taller rows, «متصل» under the name, the list scrolls with the page */ phone: boolean }) {
  if (!model) return null;
  // the door's people have not come yet (a topic of a section never lists, so it never waits): say so, never «nobody»
  if (pending && model.names.length === 0 && model.state !== "team") {
    return (
      <p role="status" data-info-loading="members" className="p-3 text-center text-sm text-fg-muted">
        {ct("chatinfo.loading")}
      </p>
    );
  }
  if (model.names.length === 0) {
    return (
      <Empty tab="members">
        {model.total > 0 ? (
          <p data-info-total="" className="text-xs">
            {ctCount("chatc.members", model.total)}
          </p>
        ) : null}
      </Empty>
    );
  }
  return (
    <ul data-info-members className={phone ? "divide-y divide-border" : "max-h-96 divide-y divide-border overflow-y-auto"}>
      {model.names.map((m) => (
        <li key={m.id} className={phone ? "flex min-h-14 items-center gap-3 px-2 py-1.5" : "flex min-h-11 items-center gap-3 px-2 py-1"}>
          <Avatar name={m.name} src={m.avatarUrl ?? null} className={phone ? "size-11 text-sm" : "size-9 text-sm"} />
          {phone ? (
            <span className="min-w-0 flex-1">
              <bdi className="block truncate text-[15px]">{m.name}</bdi>
              {m.online ? <span className="block text-xs text-accent">{ct("chatprof.members.online")}</span> : null}
            </span>
          ) : (
            <bdi className="min-w-0 flex-1 truncate text-sm">{m.name}</bdi>
          )}
          {tags && memberTagKeyOf(m.role) ? (
            <span data-member-tag={m.role} className="shrink-0 rounded-full bg-accent/15 px-2 py-0.5 text-xs font-semibold text-accent">
              {ct(memberTagKeyOf(m.role)!)}
            </span>
          ) : null}
          {m.verified ? <VerifiedBadge /> : null}
          {m.online && !phone ? <span role="img" aria-label={ct("chatprof.members.online")} className="size-2.5 shrink-0 rounded-full bg-success" /> : null}
        </li>
      ))}
    </ul>
  );
}

// ───────────────────────────── «الشغل» and «المثبّتة» ─────────────────────────────

function WorkPanel({ header, jump, tasks, tickets }: { header: ConversationHeaderDto; jump: (messageId: string) => void; tasks: WorkTaskDto[]; tickets: WorkTicketDto[] }) {
  const [ticketId, setTicketId] = React.useState<string | null>(null);
  return (
    <div data-info-list="work" className="space-y-3">
      {tasks.length > 0 ? (
        <section data-info-work="tasks">
          <h4 className="px-2 py-1 text-xs font-semibold text-fg-muted">{ct("chatinfo.work.tasks")}</h4>
          <ul className="divide-y divide-border">
            {tasks.map((task) => (
              <li key={task.id} className="flex items-center gap-1">
                <Link href={`/tasks/${encodeURIComponent(task.id)}`} className={`${rowBox} min-w-0 flex-1`}>
                  {task.done ? <CheckCircle2 aria-hidden="true" className="size-5 shrink-0 text-success" /> : <span aria-hidden="true" className="size-5 shrink-0 rounded-full border border-border" />}
                  <span className="min-w-0 flex-1">
                    <bdi className={`block truncate ${task.done ? "text-fg-muted line-through" : ""}`}>{task.title}</bdi>
                    <span className="block truncate text-xs text-fg-muted">
                      <bdi>{task.key}</bdi>
                      {task.assigneeName ? <> · <bdi>{task.assigneeName}</bdi></> : null}
                      {task.done ? <> · {ct("chatinfo.work.done")}</> : null}
                    </span>
                  </span>
                </Link>
                <ShowButton messageId={task.messageId} jump={jump} />
              </li>
            ))}
          </ul>
        </section>
      ) : null}
      {tickets.length > 0 ? (
        <section data-info-work="tickets">
          <h4 className="px-2 py-1 text-xs font-semibold text-fg-muted">{ct("chatinfo.work.tickets")}</h4>
          <ul className="divide-y divide-border">
            {tickets.map((ticket) => (
              <li key={ticket.id} className="flex items-center gap-1">
                <button type="button" data-info-ticket={ticket.id} onClick={() => setTicketId(ticket.id)} className={`${rowBox} min-w-0 flex-1`}>
                  <Ticket aria-hidden="true" className="size-5 shrink-0 text-info" />
                  <span className="min-w-0 flex-1">
                    <bdi className="block truncate">{ticket.title}</bdi>
                    <span className="block truncate text-xs text-fg-muted">
                      <bdi>{ticket.key}</bdi> · {ct(`tickets.chip.${ticket.status.toLowerCase()}`)}
                      {ticket.assigneeName ? <> · {ct("tickets.chip.with")} <bdi>{ticket.assigneeName}</bdi></> : null}
                    </span>
                  </span>
                </button>
                <ShowButton messageId={ticket.messageId} jump={jump} />
              </li>
            ))}
          </ul>
        </section>
      ) : null}
      {ticketId && header.me.id ? <TicketDetailModal ticketId={ticketId} currentUserId={header.me.id} onClose={() => setTicketId(null)} /> : null}
    </div>
  );
}

function PinnedPanel({ pins, jump }: { pins: NonNullable<ConversationHeaderDto["pinnedMessages"]>; jump: (messageId: string) => void }) {
  return (
    <ul data-info-list="pinned" className="divide-y divide-border">
      {pins.map((pin) => (
        <li key={pin.id}>
          <button type="button" data-info-pinned={pin.id} onClick={() => jump(pin.id)} className={rowBox}>
            <Pin aria-hidden="true" className="size-5 shrink-0 text-fg-muted" />
            <span className="min-w-0 flex-1">
              <bdi className="block truncate text-xs text-fg-muted">{pin.authorName}</bdi>
              <span className="line-clamp-2 break-words">{pin.preview ?? ct("chatinfo.pinned.empty_preview")}</span>
            </span>
          </button>
        </li>
      ))}
    </ul>
  );
}
