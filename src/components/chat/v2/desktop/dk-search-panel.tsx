"use client";

import React, { useEffect, useState } from "react";
import Link from "next/link";
import { LoaderCircle, Search } from "lucide-react";
import type { ChatListSearchDto } from "@/server/chat/search";
import type { ChatRowDto } from "@/lib/chat/cache/types";
import { Avatar } from "@/components/ui/avatar";
import { BotFatherFound } from "@/components/chat/botfather-find";
import { ListSearchResults, SearchWords } from "@/components/chat/v2/info/list-search-results";
import { asksForBotFather } from "@/lib/chat/botfather";
import { ct } from "@/lib/chat/text";
import { useListSearch } from "@/lib/chat/v2/info/use-list-search";
import { listSearchWords } from "@/lib/chat/v2/info/list-search";
import { chatHref } from "@/lib/chat/v2/routes";
import { DK_SEARCH_TABS, dkRecentPeople, dkTabData, type DkSearchTab } from "@/lib/chat/v2/desktop/search-tabs";
import { addRecent, readRecent, writeRecent, type RecentHit } from "@/lib/chat/v2/desktop/recent-search";
import { cn } from "@/lib/utils";

/**
 * THE COMPUTER'S SEARCH, the whole of it (the reference 5.3): while the field is entered the list gives its place to a grey page with a floating strip of tabs.
 * Before anything is typed it shows the people last written with and what was last opened from here; while typing, what the server found, cut to the tab. The
 * tabs are the three kinds our one search answers (`GET /api/search?scope=chat`): nothing here asks for anything new, and the server still decides who sees what.
 * With one letter typed the page steps aside: the list's own rows, narrowed by that letter, are what there is to show.
 */
export function DkSearchPanel({ query, userId, rows, onPick }: { query: string; userId: string; rows: readonly ChatRowDto[]; onPick: () => void }) {
  const [tab, setTab] = useState<DkSearchTab>("all");
  const [recent, setRecent] = useState<RecentHit[]>([]);
  useEffect(() => setRecent(readRecent(userId)), [userId]);
  const typed = query.trim() !== "";
  const asked = listSearchWords(query) !== null;
  const { data, failed, pending } = useListSearch(query);
  if (typed && !asked) return null;

  const keep = (list: RecentHit[]) => {
    setRecent(list);
    writeRecent(userId, list);
  };
  // what is opened from the page is remembered: a chat or a person with an address (a message is a place inside a chat, not a chat)
  const remember = (event: React.MouseEvent) => {
    const link = (event.target as Element).closest?.("a[data-list-search-chat], a[data-list-search-person], a[data-dk-recent]");
    const href = link?.getAttribute("href");
    const title = (link?.querySelector("bdi")?.textContent ?? "").trim();
    if (href && title) keep(addRecent(recent, { href, title }));
  };

  return (
    <div data-dk-search="" role="region" aria-label={ct("chatls.panel")} onClickCapture={remember} className="absolute inset-x-0 bottom-0 top-16 z-30 flex flex-col bg-surface">
      <div role="tablist" aria-label={ct("chatls.tabs.label")} data-dk-search-tabs="" className="mx-2 flex shrink-0 gap-1 overflow-x-auto">
        {DK_SEARCH_TABS.map((key) => (
          <button
            key={key}
            type="button"
            role="tab"
            aria-selected={tab === key}
            data-dk-search-tab={key}
            // the field keeps the typing: a press on a tab does not take it away
            onMouseDown={(event) => event.preventDefault()}
            onClick={() => setTab(key)}
            className={cn("flex-1 whitespace-nowrap rounded-full px-3 text-sm font-medium focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent", tab === key ? "bg-accent/10 text-accent" : "text-fg-muted hover:bg-surface-2")}
          >
            {ct(`chatls.tab.${key}`)}
          </button>
        ))}
      </div>
      <div key={tab} data-dk-search-body="" className="min-h-0 flex-1 overflow-y-auto overscroll-contain px-2 pb-2 pt-2">
        {!typed ? (
          <DkSearchStart tab={tab} userId={userId} rows={rows} recent={recent} onClear={() => keep([])} onPick={onPick} />
        ) : failed ? (
          <p role="alert" data-dk-card="" className="bg-surface-1 p-4 text-sm text-fg-muted">
            {ct("chatls.failed")}
          </p>
        ) : pending || !data ? (
          <p role="status" className="flex items-center justify-center gap-2 py-6 text-sm text-fg-muted">
            <LoaderCircle aria-hidden="true" className="size-5 animate-spin motion-reduce:animate-none" />
            {ct("chatls.searching")}
          </p>
        ) : (
          <DkSearchFound data={dkTabData(data, tab)} query={query} onPick={onPick} bot={(tab === "all" || tab === "chats") && asksForBotFather(query)} />
        )}
      </div>
    </div>
  );
}

function DkSearchFound({ data, query, bot, onPick }: { data: ChatListSearchDto; query: string; bot: boolean; onPick: () => void }) {
  const nothing = data.chats.length + data.people.length + data.messages.length === 0;
  if (nothing && !bot) {
    return (
      <p role="status" data-dk-search-none="" className="py-6 text-center text-sm text-fg-muted">
        {ct("chatls.none")}
      </p>
    );
  }
  return (
    <div data-dk-card="" className="overflow-hidden bg-surface-1 empty:hidden">
      {bot ? <BotFatherFound onPick={onPick} /> : null}
      {nothing ? null : (
        <SearchWords.Provider value={query}>
          <ListSearchResults data={data} onPick={onPick} />
        </SearchWords.Provider>
      )}
    </div>
  );
}

/** Before a word is typed: the faces last written with, and what was last opened from the search. */
function DkSearchStart({ tab, userId, rows, recent, onClear, onPick }: { tab: DkSearchTab; userId: string; rows: readonly ChatRowDto[]; recent: readonly RecentHit[]; onClear: () => void; onPick: () => void }) {
  const people = tab === "messages" ? [] : dkRecentPeople(rows, userId);
  return (
    <>
      {people.length > 0 ? (
        <ul data-dk-card="" data-dk-recent-people="" className="mb-2 flex gap-1 overflow-x-auto bg-surface-1 p-2">
          {people.map((person) => (
            <li key={person.id} className="shrink-0">
              <Link href={chatHref.conversation(person.id)} onClick={onPick} className="flex w-[4.5rem] flex-col items-center gap-1 rounded-xl py-1 hover:bg-surface-2 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent">
                <Avatar name={person.title} src={person.avatarUrl ?? null} className="size-[54px] text-base" />
                <bdi className="w-full truncate text-center text-xs">{person.title}</bdi>
              </Link>
            </li>
          ))}
        </ul>
      ) : null}
      {recent.length > 0 ? (
        <section data-dk-card="" data-dk-recent-list="" className="overflow-hidden bg-surface-1 py-1">
          <header className="flex items-center justify-between px-4 py-1">
            <h3 className="text-sm font-medium text-fg-muted">{ct("chatls.recent")}</h3>
            <button type="button" data-dk-recent-clear="" onMouseDown={(event) => event.preventDefault()} onClick={onClear} className="min-h-9 rounded-full px-3 text-sm font-medium text-accent hover:bg-accent/10 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent">
              {ct("chatls.recent_clear")}
            </button>
          </header>
          <ul>
            {recent.map((hit) => (
              <li key={hit.href}>
                <Link href={hit.href} data-dk-recent="" onClick={onPick} className="flex min-h-12 items-center gap-3 px-4 text-sm hover:bg-surface-2 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent">
                  <Avatar name={hit.title} src={null} className="size-9 text-xs" />
                  <bdi className="min-w-0 flex-1 truncate font-medium">{hit.title}</bdi>
                </Link>
              </li>
            ))}
          </ul>
        </section>
      ) : null}
      {people.length === 0 && recent.length === 0 ? (
        <p className="flex flex-col items-center gap-2 py-8 text-center text-sm text-fg-muted">
          <Search aria-hidden="true" className="size-6" />
          {ct("chatls.start_hint")}
        </p>
      ) : null}
    </>
  );
}
