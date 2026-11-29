"use client";

import React from "react";
import { ArrowRight, Menu, Search, X } from "lucide-react";
import { ListSearchPanel } from "@/components/chat/v2/info/list-search-results";
import { ct } from "@/lib/chat/text";
import { useFrameBridge } from "@/lib/chat/v2/phone/frame-bridge";
import { useTgPhoneOn } from "@/components/shell/tg-phone";
import { ThemeOnBarContext } from "@/components/chat/v2/list/list-menu";
import { ThemeSwitch } from "@/components/theme/theme-switch";

const iconButton =
  "grid size-11 shrink-0 place-items-center rounded-full text-fg hover:bg-surface-2 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent";

/**
 * C2.8 — THE PHONE'S LIST SCREEN BAR: 56 px under the notch. «☰» at the start (it opens the app's drawer, which the frame hands over through
 * `useFrameBridge`; with the new menu OFF the frame hands nothing and NO «☰» is drawn: the old bottom bar is the way around), the title — the folder
 * the person is in, or «ذكي» for «الكل» — and a search icon that EXPANDS to a full-width field («→» folds it back and clears it; Esc too). The folders and
 * the rows are under it, in the list's own column. The words typed narrow the rows exactly as the computer's search field does (the list holds the state).
 * The frame's own top bar is hidden on the phone while a chat screen is up (app-shell.tsx), so this bar owns the notch.
 *
 * C3d: while the field is open and holds two letters, the chats, people and messages the server found (`GET /api/search?scope=chat`) are drawn as a panel under the
 * bar, over the rows; opening one folds the field.
 */
/** «تيليجرام»: the search as a pill. */
export function PhoneSearchPill({ onOpen, tucked = false }: { onOpen: () => void; /** folded away: not reached by the keyboard or a screen reader */ tucked?: boolean }) {
  return (
    <button type="button" data-tg-search-pill="" tabIndex={tucked ? -1 : 0} aria-hidden={tucked ? true : undefined} onClick={onOpen} className="mx-3 mb-2 flex min-h-11 w-[calc(100%-1.5rem)] items-center gap-2 rounded-full bg-surface-2 px-4 text-start text-sm text-fg-muted">
      <Search aria-hidden="true" className="size-4 shrink-0" />
      <span className="truncate">{ct("chatui.search.placeholder")}</span>
    </button>
  );
}

export function PhoneListBar({ title, query, onQuery, searchId, menu, scrolled = false, pillBelow = false, searchOpen, onSearchOpen, stories, under }: { title: string; query: string; onQuery: (value: string) => void; searchId: string; /** S6.6 «شكل تيليجرام»: the list's main «⋮» menu */ menu?: React.ReactNode; /** «تيليجرام»: the search pill is away, so the bar shows the search picture */ scrolled?: boolean; /** «تيليجرام»: the list draws the pill itself, as the first thing that scrolls with the chats; the search picture is then always here and the stylesheet shows it once the pill is gone */ pillBelow?: boolean; /** the field's state, when the list keeps it (it draws the pill) */ searchOpen?: boolean; onSearchOpen?: (open: boolean) => void; /** «القصص»: the little stack of faces beside the name */ stories?: React.ReactNode; /** what hangs under the bar over the chats (the row of stories, opened) */ under?: React.ReactNode }) {
  const bridge = useFrameBridge();
  const tg = useTgPhoneOn();
  // the field stays open while it holds words (a rebuilt list must not close what the person is typing)
  const [ownOpen, setOwnOpen] = React.useState(query !== "");
  const open = searchOpen ?? ownOpen;
  const setOpen = onSearchOpen ?? setOwnOpen;
  const input = React.useRef<HTMLInputElement>(null);
  const expanded = open || query !== "";
  React.useEffect(() => {
    if (open) input.current?.focus();
  }, [open]);
  const fold = () => {
    onQuery("");
    setOpen(false);
  };
  // «تيليجرام» (the owner, 28/11): the app's name at one side; at the other, as icons with no words, the «⋮», the day and night switch (it slides), the notifications
  // and the «☰»
  const openDrawer = bridge?.openDrawer ?? null;
  const tidy = tg && menu !== undefined && openDrawer !== null;

  // «تيليجرام»: the search is a pill under the title; where the list does not draw it (it would scroll with the chats), the bar folds it away itself
  const pill =
    tg && !expanded && !pillBelow ? (
      <div data-tg-search-pill-row="" className={`grid ${scrolled ? "grid-rows-[0fr] opacity-0" : "grid-rows-[1fr] opacity-100"}`}>
        <div className="min-h-0 overflow-hidden">
          <PhoneSearchPill onOpen={() => setOpen(true)} tucked={scrolled} />
        </div>
      </div>
    ) : null;

  const head = (
    <header data-chat-phone-bar="" className="relative shrink-0 border-b border-border bg-surface pt-[env(safe-area-inset-top)]">
      {expanded ? (
        <div data-chat-phone-search="open" className={tg ? "mx-2 my-1.5 flex h-11 items-center gap-1 rounded-full bg-surface-2" : "flex h-14 items-center gap-1 px-1"}>
          <button type="button" aria-label={ct("chatui.phone.search.close")} onClick={fold} className={iconButton}>
            <ArrowRight aria-hidden="true" className="size-5" />
          </button>
          <label htmlFor={searchId} className="sr-only">
            {ct("chatui.search.label")}
          </label>
          <input
            id={searchId}
            ref={input}
            type="search"
            value={query}
            onChange={(event) => onQuery(event.currentTarget.value)}
            onKeyDown={(event) => {
              if (event.key === "Escape") {
                event.preventDefault();
                fold();
              }
            }}
            placeholder={ct("chatui.search.placeholder")}
            autoComplete="off"
            enterKeyHint="search"
            className="h-11 min-w-0 flex-1 bg-transparent px-2 text-base text-fg placeholder:text-fg-muted focus-visible:outline-none [&::-webkit-search-cancel-button]:hidden"
          />
          {query ? (
            <button type="button" aria-label={ct("chatui.search.clear")} onClick={() => onQuery("")} className={iconButton}>
              <X aria-hidden="true" className="size-5" />
            </button>
          ) : null}
        </div>
      ) : (
        <div data-chat-phone-search="closed" className="flex h-14 items-center gap-1 px-1">
          {bridge?.openDrawer && !tidy ? (
            <button type="button" data-chat-drawer-open="" aria-label={ct("chatui.phone.menu")} onClick={bridge.openDrawer} className={iconButton}>
              <Menu aria-hidden="true" className="size-6" />
            </button>
          ) : null}
          {/* both sides are padded: on the mirrored row a padding at the «start» alone lands on the wrong side and the word touches the screen's edge */}
          <Beside stories={stories}>
          <h1 className={`min-w-0 truncate text-lg font-semibold leading-tight text-fg ${stories ? "shrink" : "flex-1"} ${bridge?.openDrawer && !tidy ? "" : "px-3"}`}>
            {tidy && title === ct("chatui.phone.title") ? (
              // the owner's wordmark where the app's own name stands (inside a folder the bar says the folder's name); the name stays for a screen reader.
              // Two drawings, one for the light looks and one for the dark: the stylesheet shows the one that suits the page
              <>
                <span className="sr-only">{title}</span>
                {/* eslint-disable-next-line @next/next/no-img-element -- our own small drawing from /brand */}
                <img data-wordmark="day" src="/brand/wordmark/zaki-day.png" alt="" width={59} height={31} draggable={false} />
                {/* eslint-disable-next-line @next/next/no-img-element -- our own small drawing from /brand */}
                <img data-wordmark="night" src="/brand/wordmark/zaki-night.png" alt="" width={59} height={31} draggable={false} />
              </>
            ) : (
              title
            )}
          </h1>
          </Beside>
          {tg && !scrolled && !pillBelow ? null : (
            <button type="button" data-chat-phone-search-open="" aria-label={ct("chatui.phone.search.open")} onClick={() => setOpen(true)} className={iconButton}>
              <Search aria-hidden="true" className="size-5" />
            </button>
          )}
          <ThemeOnBarContext.Provider value={tidy}>{menu}</ThemeOnBarContext.Provider>
          {tidy ? (
            // the switch reads its sides from an Arabic page: on this mirrored row it is told so again, or its knob leaves the track
            <span data-chat-theme="" dir="rtl" className="flex shrink-0 items-center">
              <ThemeSwitch />
            </span>
          ) : null}
          {bridge?.trailing ? (
            <div data-chat-phone-trailing="" className="flex shrink-0 items-center">
              {bridge.trailing}
            </div>
          ) : null}
          {tidy && openDrawer !== null ? (
            <button type="button" data-chat-drawer-open="" aria-label={ct("chatui.phone.menu")} onClick={openDrawer} className={iconButton}>
              <Menu aria-hidden="true" className="size-6" />
            </button>
          ) : null}
        </div>
      )}
      {pill}
      {expanded ? <ListSearchPanel query={query} onPick={fold} /> : null}
      {under}
    </header>
  );
  return head;
}

/** The name with the stories' faces right after it, the two sharing the bar's free room; with no faces the name has it alone. */
function Beside({ stories, children }: { stories: React.ReactNode; children: React.ReactNode }) {
  if (!stories) return <>{children}</>;
  return (
    <div className="flex min-w-0 flex-1 items-center">
      {children}
      {stories}
    </div>
  );
}
