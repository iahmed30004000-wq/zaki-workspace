"use client";

import { useRef, useState, type KeyboardEvent as ReactKeyboardEvent, type PointerEvent as ReactPointerEvent, type ReactNode } from "react";
import Link from "next/link";
import { cn } from "@/lib/utils";
import { InstallAppButton } from "@/components/pwa/install-hint";
import { PanelRightClose, PanelRightOpen } from "lucide-react";
import { ZakiMark } from "@/components/logo";
import { useI18n } from "@/lib/i18n";
import type { NavModel, NavRole, PlaceKey } from "@/lib/nav/places";
import { AvatarMenu, type AvatarUser } from "./avatar-menu";
import { ariaCurrent } from "./current";
import { NavIcon } from "./nav-icons";
import { NavOptions, NavOrderButton, SettingsDoor, useSettingsOneDoor } from "./nav-options";
import { SortableItem, SortableList } from "./nav-sort";
import { PlaceBadge } from "./place-badge";
import { RAIL_BADGE_POSITION, railCellClass } from "./rail-style";
import { RAIL, RAIL_VARS, clampRailWidth, railOpensAt } from "./rail-metrics";
import { SpaceSwitcher, type ShellSpace } from "./space-switcher";

/**
 * THE RAIL — the computer's menu on the new map (switch `navV2`, from `md`), the owner's mock-up: a 72px column on the START side, the logo (the accent
 * tile with the gold star) at the top, the places as an icon over a 12px label (the current one accent on accent-soft), the unread number as a round
 * badge on «الدردشة», and at the foot «⋯» (the guide, «ترتيب»), the space the person is in (its counts open from it) and the avatar. It is not foldable:
 * there is nothing wider to fold to. The old side menu stays for `navV2` OFF (src/components/shell/sidebar.tsx).
 *
 * On the chat pages the frame draws no global bar (src/lib/nav/shell-v2.ts `chatChromeOf`), so what the bar and the bottom strip carried is drawn HERE, in
 * the same cells: `tools` (the search, «جديد», the bell) and `dock` (who is online), just above the foot.
 *
 * C2's chat shell reuses THIS rail as it is (it must not make a second one): `listSlot` is drawn beside the rail, the column of the chat list, and
 * the rail itself does not change. `data-tour="places"` on the list (the guide's tour stop; the drawer's button carries it on a phone).
 *
 * «ترتيب»: while `editing`, each place is dragged by the whole cell (the grip is its hint); the shell draws «تم» and «رجّع» once, for rail and drawer.
 */
export function Rail({
  nav,
  current,
  pathname,
  user,
  rank,
  isGuest,
  orgName,
  space = null,
  canOverview = false,
  badges = {},
  editing = false,
  onEditStart,
  onReorder,
  orderLocked = false,
  settingsHref,
  listSlot,
  tools,
  dock,
  open = false,
  onOpenChange,
}: {
  nav: NavModel;
  current: PlaceKey | null;
  pathname: string;
  user: AvatarUser;
  rank: NavRole;
  isGuest: boolean;
  /** The company's name, for the mark's name. */
  orgName?: string;
  /** The space the person is in: the switcher wears its mark. */
  space?: ShellSpace | null;
  canOverview?: boolean;
  /** Unread numbers per place (today «الدردشة» only). */
  badges?: Partial<Record<PlaceKey, number>>;
  editing?: boolean;
  onEditStart?: () => void;
  /** The new order of the place keys. */
  onReorder?: (keys: string[]) => void;
  /** The company's order of the menu is set (D-N5): «⋯» shows its ⚠️ + 🔧 note instead of «ترتيب». */
  orderLocked?: boolean;
  settingsHref?: string;
  /** The column of the chat list (C2), drawn beside the rail. Left out: nothing. */
  listSlot?: ReactNode;
  /** The tools of the bar the chat does not draw (the search, «جديد», the bell): rail cells above the foot. Left out: nothing. */
  tools?: ReactNode;
  /** The roster of the bottom strip the chat does not draw (a rail cell). Left out: nothing. */
  dock?: ReactNode;
  /** A5: the rail is OPEN: the name of every place stands beside its icon, and the company's name beside the logo. Left out: closed, the 72 px column it always was. */
  open?: boolean;
  /** A5: the person opened or closed it (the button, the edge, or a drag let go). The shell remembers it. Left out: the rail cannot be opened. */
  onOpenChange?: (open: boolean) => void;
}) {
  const { t } = useI18n();
  const aside = useRef<HTMLElement | null>(null);
  // while the edge is dragged the width follows the pointer (no transition); null = not dragging
  const [dragWidth, setDragWidth] = useState<number | null>(null);
  const drag = useRef<{ startX: number; moved: boolean } | null>(null);
  const resizable = Boolean(onOpenChange);
  // the names stand beside the icons while the rail is open, and DURING a drag as soon as it is pulled past closed by `DRAG_REVEAL_PX` (so the drag shows what it opens)
  const shown = dragWidth !== null ? dragWidth >= RAIL.CLOSED_PX + RAIL.DRAG_REVEAL_PX : open;

  const widthAt = (clientX: number): number => {
    const box = aside.current?.getBoundingClientRect();
    if (!box) return open ? RAIL.OPEN_PX : RAIL.CLOSED_PX;
    // the rail sits at the START side: the free edge is the one facing the page, whichever way the page reads
    const rtl = aside.current ? getComputedStyle(aside.current).direction === "rtl" : true;
    return clampRailWidth(rtl ? box.right - clientX : clientX - box.left);
  };
  const onEdgeDown = (event: ReactPointerEvent<HTMLDivElement>) => {
    if (!onOpenChange || event.button !== 0) return;
    event.currentTarget.setPointerCapture(event.pointerId);
    drag.current = { startX: event.clientX, moved: false };
  };
  const onEdgeMove = (event: ReactPointerEvent<HTMLDivElement>) => {
    const d = drag.current;
    if (!d) return;
    if (!d.moved && Math.abs(event.clientX - d.startX) < RAIL.DRAG_CLICK_PX) return;
    d.moved = true;
    setDragWidth(widthAt(event.clientX));
  };
  const onEdgeUp = (event: ReactPointerEvent<HTMLDivElement>) => {
    const d = drag.current;
    drag.current = null;
    if (!d || !onOpenChange) return;
    if (!d.moved) onOpenChange(!open); // a click on the edge toggles
    else onOpenChange(railOpensAt(widthAt(event.clientX)));
    setDragWidth(null);
  };
  const onEdgeKey = (event: ReactKeyboardEvent<HTMLDivElement>) => {
    if (!onOpenChange) return;
    if (event.key === "Enter" || event.key === " ") {
      event.preventDefault();
      onOpenChange(!open);
    }
  };
  // S3.1: «الإعدادات» is ONE door: one gear cell in the foot replaces «⋯» (the guide, «ترتيب», «إعداداتي»), and «ترتيب» is a small icon button at the top
  const oneDoor = useSettingsOneDoor();
  const home = nav.places[0]?.href ?? "/";
  const brand = space?.name ?? orgName ?? t("app.brand");
  return (
    <>
      <aside
        ref={aside}
        id="zk-rail"
        data-shell="rail"
        data-rail-open={shown ? "true" : "false"}
        data-rail-dragging={dragWidth === null ? undefined : "true"}
        style={{ ...RAIL_VARS, ...(dragWidth !== null ? { width: dragWidth } : open ? { width: RAIL.OPEN_PX } : {}) }}
        className={cn(
          // 72 px closed (the width the tests and the old screens know); the inline width above takes over while it is open or dragged, and CLASS and NUMBER are one constant (rail-metrics.ts)
          "relative hidden h-full min-h-0 w-[72px] shrink-0 flex-col items-center overflow-x-hidden border-e border-border bg-surface-1 py-2 md:flex",
          // the width takes 200 ms to change (RAIL.MS) and does not move at all under reduced motion or with the person's transitions switch off (desktop.css)
          "transition-[width] duration-200 ease-out motion-reduce:transition-none",
          dragWidth !== null && "!transition-none",
        )}
      >
        {/* the strip scrolls when the window is too short for it (the edge below stays put): nothing is squeezed, shrunk or hidden to make it fit */}
        <div data-shell="rail-scroll" className="flex min-h-0 w-full flex-1 flex-col items-center overflow-y-auto overflow-x-hidden overscroll-contain">
        <div data-shell="rail-head" className={cn("mb-2 flex w-full shrink-0 items-center", shown ? "gap-2 px-3" : "flex-col gap-[var(--rail-gap)]")}>
          <Link href={home} aria-label={brand} title={brand} className="flex min-w-0 items-center gap-2.5 rounded-xl focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent">
            <span data-brand-mark aria-hidden="true" className="relative grid size-10 shrink-0 place-items-center">
              <ZakiMark className="size-full" />
            </span>
            {shown ? (
              <span data-rail-name="" aria-hidden="true" className="min-w-0 truncate whitespace-nowrap font-brand text-xl leading-tight text-fg">
                <bdi>{t("app.nameAr")}</bdi>
              </span>
            ) : null}
          </Link>
          {resizable ? (
            <button
              type="button"
              data-rail-toggle=""
              aria-expanded={open}
              aria-controls="zk-rail"
              aria-label={t(open ? "rail.collapse" : "rail.expand")}
              title={t(open ? "rail.collapse" : "rail.expand")}
              onClick={() => onOpenChange?.(!open)}
              className={cn(
                "grid shrink-0 place-items-center rounded-lg text-fg-muted transition-colors hover:bg-surface-2 hover:text-fg focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent",
                // closed: one more cell of the column, under the logo
                shown ? "ms-auto size-8" : "size-[var(--rail-cell)]",
              )}
            >
              {open ? <PanelRightClose aria-hidden="true" className="size-5" /> : <PanelRightOpen aria-hidden="true" className="size-5" />}
            </button>
          ) : null}
        </div>
        {oneDoor ? <NavOrderButton orderLocked={orderLocked} onEditStart={editing ? undefined : onEditStart} className="mb-1" /> : null}

        <nav aria-label={t("shell.places")} data-tour="places" className="w-full flex-1 shrink-0 px-1">
          {editing && onReorder ? (
            <SortableList id="nav-places-rail" axis="vertical" entries={nav.places.map((place) => ({ id: place.key, label: t(place.labelKey) }))} onReorder={onReorder}>
              <ul aria-label={t("navorder.places_label")} className="flex flex-col items-center gap-0.5">
                {nav.places.map((place) => {
                  const label = t(place.labelKey);
                  return (
                    <SortableItem key={place.key} id={place.key} className="w-full">
                      {({ props }) => (
                        <div
                          {...props}
                          aria-label={t("navorder.grip", { label })}
                          className="flex min-h-14 w-full touch-none cursor-grab flex-col items-center justify-center gap-0.5 rounded-xl border border-dashed border-border px-0.5 py-1 text-center text-xs font-semibold leading-tight text-fg focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent"
                        >
                          <NavIcon icon={place.icon} className="size-6 shrink-0" />
                          <span className="max-w-full break-words">{label}</span>
                        </div>
                      )}
                    </SortableItem>
                  );
                })}
              </ul>
            </SortableList>
          ) : (
            <ul className="flex flex-col items-center gap-0.5">
              {nav.places.map((place) => {
                const active = place.key === current;
                const label = t(place.labelKey);
                return (
                  <li key={place.key} className="flex w-full justify-center">
                    <Link href={place.href} title={label} aria-label={label} aria-current={ariaCurrent(active, place.href, pathname)} className={railCellClass(active)}>
                      <NavIcon icon={place.icon} className="size-6 shrink-0" />
                      <PlaceBadge count={badges[place.key]} place={place.key} className={RAIL_BADGE_POSITION} />
                      <span className="max-w-full break-words">{label}</span>
                    </Link>
                  </li>
                );
              })}
            </ul>
          )}
        </nav>

        {/* the foot: it never shrinks and never overlaps the places above it */}
        <div data-shell="rail-foot" className="relative z-10 flex w-full shrink-0 flex-col items-center gap-1 bg-surface-1 px-1 pt-2">
          {tools ? (
            <div data-shell="rail-tools" className="flex flex-col items-center gap-0.5">
              {tools}
            </div>
          ) : null}
          {dock}
          <InstallAppButton collapsed />
          {oneDoor ? <SettingsDoor variant={shown ? "sidebar" : "rail"} pathname={pathname} /> : <NavOptions variant="rail" orderLocked={orderLocked} onEditStart={editing ? undefined : onEditStart} settingsHref={settingsHref} />}
          <SpaceSwitcher variant={shown ? "sidebar" : "rail"} isGuest={isGuest} current={space} canOverview={canOverview} showCounts />
          <AvatarMenu user={user} rank={rank} variant={shown ? "sidebar" : "rail"} />
        </div>
        </div>
        {resizable ? (
          // the edge that faces the page: drag it to open or close, click it to toggle (the button above does the same); a separator for the keyboard
          <div
            role="separator"
            aria-orientation="vertical"
            aria-controls="zk-rail"
            aria-label={t("rail.resize")}
            tabIndex={0}
            data-rail-edge=""
            onPointerDown={onEdgeDown}
            onPointerMove={onEdgeMove}
            onPointerUp={onEdgeUp}
            onPointerCancel={onEdgeUp}
            onKeyDown={onEdgeKey}
            className="absolute inset-y-0 end-0 z-20 w-1.5 cursor-col-resize touch-none hover:bg-accent/20 focus-visible:bg-accent/30 focus-visible:outline-none"
          />
        ) : null}
      </aside>
      {listSlot ? (
        <div data-shell="list-slot" className="hidden h-full min-h-0 shrink-0 border-e border-border bg-surface md:flex">
          {listSlot}
        </div>
      ) : null}
    </>
  );
}
