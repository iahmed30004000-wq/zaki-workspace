"use client";

import { setEconomy } from "@/lib/economy";
import { useEffect, useMemo, useRef, useState, type ReactNode } from "react";
import dynamic from "next/dynamic";
import { usePathname } from "next/navigation";
import { useI18n } from "@/lib/i18n";
import { cn } from "@/lib/utils";
import type { Audience } from "@/lib/guide/audience";
import { browserStore } from "@/lib/guide/storage";
import { locate, type NavModel, type NavRole } from "@/lib/nav/places";
import { applyNavOrder, hasOrder, withPlaceOrder, withTabOrder, type NavOrder } from "@/lib/nav/order";
import { chatChromeOf, holdsNoWork, tabIsDrawn } from "@/lib/nav/shell-v2";
import { useOptionalToast } from "@/components/ui/toast";
import type { NewActionKey } from "@/lib/nav/new-actions";
import { AvatarMenu, type AvatarUser } from "@/components/shell/avatar-menu";
import { TelegramTabBar } from "@/components/shell/telegram-tab-bar";
import { NotificationBell } from "@/components/notification-bell";
import { AppBar } from "@/components/shell/app-bar";
import { BottomNav } from "@/components/shell/bottom-nav";
import { Drawer } from "@/components/shell/drawer";
import { DrawerChromeContext, SettingsOneDoorContext } from "@/components/shell/nav-options";
import { NavOrderControls } from "@/components/shell/nav-sort";
import { PeopleDock } from "@/components/shell/people-dock";
import { useWorkWaiting } from "@/components/shell/place-badge";
import { PlaceTabs } from "@/components/shell/place-tabs";
import { Rail } from "@/components/shell/rail";
import { RailTools } from "@/components/shell/rail-tools";
import { Sidebar } from "@/components/shell/sidebar";
import { NoWorkSpace, SpaceBanner } from "@/components/shell/space-banner";
import { SpaceSwitcher, useCurrentSpace, useSpaces, type ShellSpace } from "@/components/shell/space-switcher";
import { TopBar } from "@/components/shell/top-bar";
import { SwitchFxProvider } from "@/components/theme/switch-fx-provider";
import { readSidebarCollapsed, writeSidebarCollapsed } from "@/components/shell/sidebar-state";
import { readRailOpen, writeRailOpen, writeRailCookie } from "@/components/shell/rail-state";
import { useChatUnread } from "@/lib/chat/use-chat-unread";
import { useIsDesktop } from "@/lib/chat/v2/use-media";
import { FrameBridgeContext, type FrameBridge } from "@/lib/chat/v2/phone/frame-bridge";
import { useKeyboardInset } from "@/lib/chat/v2/phone/use-keyboard-inset";
import { parseSidebarCookie, writeSidebarCookie } from "@/components/shell/sidebar-cookie";
import { TgPhoneProvider, TgPhoneScope } from "@/components/shell/tg-phone";

/**
 * F1.3 — the two floating helpers are their own chunks, fetched after the page is up and only by somebody who may have them
 * (the quick chat's round button, the owner's guide). Client only: both read the browser (events, voice, the live line), and both
 * are `position: fixed`, so a frame without them first moves nothing. The people row stays in the first paint (it is a row of the
 * page, and a late row would push the page up). The reorder code (`nav-sort`) is imported by the three lists themselves.
 */
const QuickChat = dynamic(() => import("@/components/shell/quick-chat").then((m) => m.QuickChat), { ssr: false, loading: () => null });
const SiteGuide = dynamic(() => import("@/components/site-guide/site-guide").then((m) => m.SiteGuide), { ssr: false, loading: () => null });

export interface AppShellProps {
  user: AvatarUser;
  /** The person's map, computed on the server from their rank and switches (src/lib/nav/places.ts), in the code's order. */
  nav: NavModel;
  /** The person's own saved order of it («ترتيبي», src/lib/nav/order.ts): the server read it, so the first paint has it. */
  navOrder?: NavOrder | null;
  /** The rank in the active organization, shown in Arabic in the avatar menu. */
  rank: NavRole;
  /** The guide level («؟» picks the read-only line for an external partner). */
  audience: Audience;
  /** An external partner: never offered to open a space. */
  isGuest?: boolean;
  /** What the server read from the `zk-sidebar` cookie: the first frame is already the right width. */
  defaultCollapsed?: boolean;
  /** A5: what the server read from the `zk-rail` cookie: the rail (navV2's menu) opens with the names of the places, or stays the 72 px column. */
  defaultRailOpen?: boolean;
  /** What «جديد» offers this person (`newActionsFor`, on the server). */
  newActions?: readonly NewActionKey[];
  /** The active company's name, under the wordmark. */
  orgName?: string;
  /** The space the person is in (src/server/services/current-space.ts): its name sits at the top. */
  space?: ShellSpace | null;
  /** The owner and the admins: «كل المساحات» in the space menu. */
  canOverview?: boolean;
  /** The company's «شريط الموجودين» switch (`src/lib/features.ts`): off, the row is not drawn. */
  peopleDock?: boolean;
  /** The company's «الدردشة السريعة» switch: off, the floating button is not drawn. */
  quickChat?: boolean;
  /** «تيليجرام على التلفون» (`tgPhone`): Telegram's look and motion on a phone. Left out: off. */
  tgPhone?: boolean;
  /** «شريط تيليجرام السفلي» (`tgTabBar`): a phone's bottom bar is Telegram's four tabs instead of the places bar. Off (the default): nothing of it is drawn. */
  tgTabBar?: boolean;
  /** «المرشد»: the owner guide (its switch is on and the person is the owner). */
  siteGuide?: boolean;
  /** The company's «وضع التوفير» (`src/lib/features.ts`): the screen's repeated refreshes wait longer (`src/lib/economy.ts`). */
  economy?: boolean;
  /** «مظهر المفتاح»: the `zk-switch` cookie the server read (the person's look of the light/dark switch). */
  themeSwitch?: string;
  /** The company's `themeSwitchFx` switch (`src/lib/features.ts`): off, only the plain switch, no effect code and no tint. */
  themeSwitchFx?: boolean;
  /**
   * N1.2 — the company's switch `navV2` is ON for this person (the map in `nav` is `PLACES_V2`): the frame draws the rail (computer) and the drawer
   * (phone) with the per-place app bar and «المزيد» in the tab strip, and matches the page against the new map. OFF (the default, as merged): the old
   * side menu, top bar and bottom bar, exactly as before.
   */
  navV2?: boolean;
  /** S3.1 — the company's switch `settingsOneDoor` (and the one control panel it needs) is ON: «الإعدادات» is ONE door in the drawer, the rail, the side menu and the avatar menu; «ترتيب» is a small icon button. */
  settingsOneDoor?: boolean;
  /** D-N5: the company's order of the menu is set, so `navOrder` is THE COMPANY'S and the person's own «ترتيب» shows ⚠️ + 🔧 instead of reordering. */
  orderLocked?: boolean;
  /** D-N3: the person has no space that holds projects (only «الشركة»): «الشغل» says who to ask instead of showing empty lists. */
  noWorkSpace?: boolean;
  /**
   * The company's `chatLayoutV2` switch (the new chat screen) is ON: on the CHAT pages the computer draws no global bar and no bottom strip — the chat's list
   * column is the page's own bar, as in the owner's mock-up — and their tools (search, «جديد», the bell, who is online) move into the rail
   * (`chatChromeOf`, src/lib/nav/shell-v2.ts). Only with `navV2` (the old menu has no rail to hold them). A phone keeps the bar.
   */
  chatBare?: boolean;
  /** C2: the chat list column (beside the rail) and its folders (in the drawer) — drawn by the SAME rail and drawer, which are never made twice. */
  listSlot?: ReactNode;
  children: ReactNode;
}

/**
 * THE FRAME OF EVERY SIGNED-IN PAGE — the five places of the owner's plan, mobile first, right to left.
 *
 *   phone (< md)       the top bar (mark, «ليل/نهار», «؟», bell, «جديد», avatar; the search under them), the tab strip of the current place,
 *                      the page, and the places in a bar fixed along the bottom (no side menu).
 *   computer (>= md)   the side menu on the start side (the places, the spaces, the avatar; it folds to
 *                      an icon rail and remembers that on this device), the top bar (the place's name, search,
 *                      «ليل/نهار», «؟», bell, «جديد»),
 *                      the tab strip, the page.
 *
 * Both the bottom bar and the side menu are in the page; CSS shows one. The map comes from the server
 * (`buildNav` in the (app) layout): the frame only draws it, and the server still decides every request.
 * Theme tokens only, logical CSS only; the decoration is in the side menu's header and nowhere else.
 */
/** The frame, inside «مظهر المفتاح»'s provider (the choice of the top bar's switch and the tint layer over the app). */
export function AppShell(props: AppShellProps) {
  return (
    <SwitchFxProvider initial={props.themeSwitch} enabled={props.themeSwitchFx ?? false} economy={props.economy ?? false}>
      <SettingsOneDoorContext.Provider value={props.settingsOneDoor === true}>
        {/* P2.1: the new map has the phone's drawer, so the two floating helpers (lazy chunks, props pinned by tests/lazy-shell.test.ts) read this instead of a new prop */}
        <DrawerChromeContext.Provider value={props.navV2 === true}>
          <TgPhoneProvider on={props.tgPhone === true}>
            <TgPhoneScope on={props.tgPhone === true} bar={props.tgTabBar === true && !props.isGuest}>
              <AppShellFrame {...props} />
            </TgPhoneScope>
          </TgPhoneProvider>
        </DrawerChromeContext.Provider>
      </SettingsOneDoorContext.Provider>
    </SwitchFxProvider>
  );
}

function AppShellFrame({ user, nav: defaultNav, navOrder = null, rank, audience, isGuest = false, defaultCollapsed = false, defaultRailOpen = false, newActions = [], orgName, space: initialSpace = null, canOverview = false, peopleDock = true, quickChat = true, tgTabBar = false, siteGuide = false, economy = false, navV2 = false, orderLocked = false, noWorkSpace = false, chatBare = false, listSlot, children }: AppShellProps) {
  // set while rendering, on purpose: the shell renders before its children, so every timer below reads the right period
  setEconomy(economy);
  const { t } = useI18n();
  const toast = useOptionalToast();
  // «ترتيبي»: the person's own order, drawn over the map they may see (never adds or hides anything)
  const [order, setOrder] = useState<NavOrder | null>(navOrder);
  const orderRef = useRef<NavOrder | null>(navOrder);
  const [editing, setEditing] = useState(false);
  const nav = useMemo(() => applyNavOrder(defaultNav, order), [defaultNav, order]);
  const queue = useRef<Promise<unknown>>(Promise.resolve());
  // saves go one after the other, so the last drop is the one that stays; a refused save puts the screen back
  const save = (next: NavOrder | null) => {
    const before = orderRef.current;
    orderRef.current = next;
    setOrder(next);
    queue.current = queue.current.then(async () => {
      try {
        const res = await fetch("/api/me/nav-order", {
          method: next ? "PUT" : "DELETE",
          headers: { "content-type": "application/json" },
          credentials: "same-origin",
          ...(next ? { body: JSON.stringify(next) } : {}),
        });
        if (!res.ok) throw new Error(String(res.status));
      } catch {
        if (orderRef.current === next) {
          orderRef.current = before;
          setOrder(before);
        }
        toast?.toast(t("navorder.save_failed"), "error");
      }
    });
  };
  const reorderPlaces = (keys: string[]) => save(withPlaceOrder(orderRef.current, defaultNav, keys));
  const reorderTabs = (placeKey: string, keys: string[]) => save(withTabOrder(orderRef.current, defaultNav, placeKey, keys));
  const resetOrder = () => save(null);
  // the space the person is in (the layout's answer, then the server's after each navigation)
  const space = useCurrentSpace(initialSpace);
  const pathname = usePathname() ?? "/";
  // the chat on a computer: no bar, no strip — the rail carries their tools (decided here, so exactly one copy of each tool is ever mounted)
  const desktop = useIsDesktop();
  // A3: on a phone the page itself knows when a keyboard is up (`<html data-keyboard="open">`): the bottom bars step aside and nothing pads the keyboard's own place
  useKeyboardInset(desktop === false);
  const chrome = chatChromeOf({ navV2, chatBare, pathname, desktop });
  // the page against the person's own map: the new one when the company's switch is on («اليوم» is matched by its path, «/?view=today» is «/»)
  const here = locate(pathname, navV2 ? "v2" : "v1");
  // a page of a place this person is not offered (a guest who typed /files) marks nothing
  const place = nav.places.find((p) => p.key === here.place) ?? null;
  // a tab marks itself when it is drawn: in the strip, or under «المزيد» (the new map)
  const tab = place && tabIsDrawn(place, here.tab) ? here.tab : null;

  // N1.2 — the phone's drawer: opened by «☰», closed by any navigation
  const [drawerOpen, setDrawerOpen] = useState(false);
  useEffect(() => setDrawerOpen(false), [pathname]);
  // C2.8: the phone's chat list screen draws its own bar and asks the frame to open the drawer through this (only with the new menu: with it off there is no drawer, so no «☰»)
  // (the frame's own top bar is hidden on those screens, so the bell, and the account menu where there is no drawer, ride along in `trailing`)
  const bridge = useMemo<FrameBridge>(
    () => ({
      openDrawer: navV2 ? () => setDrawerOpen(true) : null,
      trailing: (
        <>
          <NotificationBell />
          {navV2 ? null : <AvatarMenu user={user} rank={rank} variant="bar" />}
        </>
      ),
    }),
    [navV2, user, rank],
  );
  // «الإعدادات»: only where the person's map offers the page (as a tab or under «المزيد»)
  const settings = nav.places.flatMap((p) => [...p.tabs, ...(p.more ?? [])]).find((x) => x.key === "settings");
  // D-N3: «الشركة» keeps no projects, so somebody put only there has no work space. The shell's own spaces query answers once it has arrived; the server's guess first.
  const spacesQuery = useSpaces();
  const mine = spacesQuery.data?.organizations?.[0]?.workspaces;
  const noWork = navV2 && !isGuest && (mine ? holdsNoWork(mine) : noWorkSpace);
  const showNoWork = noWork && place?.key === "work";
  // the project list of a person with no project space is empty by construction: the notice takes its place; «مهامي» spans every space, so its page stays
  const noWorkInstead = showNoWork && here.tab === "projects";
  // P2.1: something still floats over the page from `md` up (the quick chat's bubble, the owner's compass): the page keeps room under it. A phone has none (the bubble is not drawn there and the
  // compass is in the drawer), the chat's own screens lay themselves out, and the old map is as it was.
  const floatsOverPage = navV2 && !isGuest && place?.key !== "chat" && (quickChat || siteGuide);
  // the unread messages behind «الدردشة», on every page (only when the chat is one of this person's places)
  const chatUnread = useChatUnread(nav.places.some((p) => p.key === "chat"));
  // W1.4: the number on «الشغل» is what waits for the person in «الطلبات» (the spaces query already says it: no second request). «الطلبات» is a page of the new map only,
  // so the old menu draws no number there (and with the company's switch `workRequests` off the answer is 0 anyway)
  const workWaiting = useWorkWaiting();
  const badges = { chat: chatUnread, work: navV2 ? workWaiting : 0 };

  // The folded state starts from the `zk-sidebar` COOKIE the server layout read: no 256px flash and
  // no animated shrink after the first paint. localStorage stays as a second memory for a device
  // whose cookies were cleared, and is only honoured when it DISAGREES after the page has loaded.
  const [collapsed, setCollapsed] = useState(defaultCollapsed);
  // the width only animates once the person has toggled the menu in this visit — never on first paint
  const [animated, setAnimated] = useState(false);
  useEffect(() => {
    const stored = readSidebarCollapsed(browserStore());
    if (stored !== defaultCollapsed) setCollapsed(stored);
    // the cookie is the truth from now on; this only back-fills a device whose cookie was lost
    writeSidebarCookie(stored || defaultCollapsed ? true : false, document);
  }, [defaultCollapsed]);
  // A5: the rail's own memory: the cookie the server read is the truth for the first frame; localStorage only back-fills a browser whose cookie was lost
  const [railOpen, setRailOpenState] = useState(defaultRailOpen);
  useEffect(() => {
    const stored = readRailOpen(browserStore());
    if (stored !== null && stored !== defaultRailOpen) setRailOpenState(stored);
    writeRailCookie(stored ?? defaultRailOpen, document);
  }, [defaultRailOpen]);
  const setRailOpen = (next: boolean) => {
    setRailOpenState(next);
    writeRailOpen(browserStore(), next);
    writeRailCookie(next, document);
  };
  const toggleSidebar = () => {
    const next = !collapsed;
    setCollapsed(next);
    setAnimated(true);
    writeSidebarCollapsed(browserStore(), next);
    writeSidebarCookie(next, document);
  };

  return (
    <FrameBridgeContext.Provider value={bridge}>
    {/* `group/frame` (C2.8): a page can ask the frame to hide its bars on a phone with `data-frame-bars` ("hide-top": the top bar; "hide-all": also the bottom bar and the people row), through `group-has-*` classes. Nothing here knows who asks (the chat's phone screens do). */}
    <div className="group/frame relative flex h-dvh overflow-clip bg-surface">
      <a
        href="#zk-main"
        className="sr-only focus:not-sr-only focus:fixed focus:start-2 focus:top-2 focus:z-[100] focus:rounded-xl focus:bg-surface-1 focus:px-4 focus:py-3 focus:text-sm focus:font-semibold focus:text-fg focus:shadow-lg"
      >
        {t("shell.skip")}
      </a>

      {navV2 ? (
        <Rail
          nav={nav}
          current={place?.key ?? null}
          pathname={pathname}
          user={user}
          rank={rank}
          isGuest={isGuest}
          orgName={orgName}
          space={space}
          canOverview={canOverview}
          badges={badges}
          editing={editing}
          onEditStart={() => setEditing(true)}
          onReorder={reorderPlaces}
          orderLocked={orderLocked}
          settingsHref={settings?.href}
          listSlot={listSlot}
          open={railOpen}
          onOpenChange={setRailOpen}
          tools={chrome === "moved" ? <RailTools nav={nav} place={place?.key ?? null} newActions={isGuest ? [] : newActions} /> : undefined}
          dock={chrome === "moved" ? <PeopleDock variant="rail" enabled={!isGuest && peopleDock} /> : undefined}
        />
      ) : (
        <Sidebar
          nav={nav}
          current={place?.key ?? null}
          pathname={pathname}
          user={user}
          rank={rank}
          isGuest={isGuest}
          orgName={orgName}
          space={space}
          canOverview={canOverview}
          collapsed={collapsed}
          onToggle={toggleSidebar}
          animated={animated}
          badges={badges}
          editing={editing}
          onEditStart={() => setEditing(true)}
          onEditDone={() => setEditing(false)}
          onReorder={reorderPlaces}
          onReset={resetOrder}
          canReset={hasOrder(order)}
        />
      )}

      <div className="flex min-w-0 flex-1 flex-col">
        <div className="contents group-has-[[data-frame-bars]]/frame:max-md:hidden">
        {navV2 ? (
          chrome === "moved" ? null : (
          <AppBar
            hideOnDesktop={chrome === "pending"}
            tabs={<PlaceTabs embedded place={place} tab={tab} pathname={pathname} editing={editing} onReorder={reorderTabs} />}
            nav={nav}
            place={place?.key ?? null}
            pathname={pathname}
            audience={audience}
            user={user}
            rank={rank}
            title={place ? t(place.labelKey) : undefined}
            space={space}
            newActions={isGuest ? [] : newActions}
            onOpenDrawer={() => setDrawerOpen(true)}
            guide={!isGuest && siteGuide}
          />
          )
        ) : (
          <TopBar
            nav={nav}
            pathname={pathname}
            audience={audience}
            user={user}
            rank={rank}
            title={place ? t(place.labelKey) : undefined}
            space={space}
            newActions={isGuest ? [] : newActions}
          />
        )}
        </div>
        {/* the new map draws the tabs INSIDE its page bar (above); the old map keeps its own strip under the top bar */}
        {navV2 ? null : (
          <PlaceTabs
            place={place}
            tab={tab}
            pathname={pathname}
            editing={editing}
            onReorder={reorderTabs}
            end={
              // the old phone has no side menu, so «الشغل» carries the space switcher; the new one has it in the drawer's header
              place?.key === "work" ? (
                <div className="shrink-0 border-s border-border px-1 md:hidden">
                  <SpaceSwitcher variant="strip" isGuest={isGuest} current={space} canOverview={canOverview} />
                </div>
              ) : null
            }
          />
        )}
        {/* N1.3: a thing of another space says so in one line instead of switching the app's space by itself */}
        {navV2 ? <SpaceBanner /> : null}
        {/* on the old phone the content stops above the fixed bottom bar (its 56px, its border and the home-indicator inset); the drawer has no bar */}
        <div className={navV2 ? "flex min-h-0 flex-1 flex-col pb-[env(safe-area-inset-bottom)] md:pb-0" : "flex min-h-0 flex-1 flex-col pb-[calc(3.5rem+1px+env(safe-area-inset-bottom))] md:pb-0"}>
          <main id="zk-main" tabIndex={-1} className={cn("zk-safe-x min-w-0 flex-1 overflow-y-auto focus:outline-none focus-visible:ring-0 focus-visible:ring-offset-0", floatsOverPage && "md:pb-24", tgTabBar && !isGuest && "max-md:pb-[4.25rem]")}>
            {showNoWork && !noWorkInstead ? <NoWorkSpace canCreate={canOverview} /> : null}
            {noWorkInstead ? <NoWorkSpace canCreate={canOverview} /> : children}
          </main>
          {/* who is here and who is at their screen: its own 40px row above the phone's bar, so it covers no page (never for a guest). P2.1: with the new map a phone has NO such row (the drawer's header holds a dot and a count); the computer keeps it */}
          {navV2 && chrome === "pending" ? null : (
            <div className={chrome === "pending" ? "contents group-has-[[data-frame-bars=hide-all]]/frame:max-md:hidden md:hidden" : "contents group-has-[[data-frame-bars=hide-all]]/frame:max-md:hidden"}>
              {/* the chat on a computer holds the roster in the rail instead (a second copy would ask the same question twice) */}
              {chrome === "moved" ? null : <PeopleDock enabled={!isGuest && peopleDock} hideOnPhone={navV2} />}
            </div>
          )}
        </div>
      </div>

      {navV2 ? (
        <>
          <Drawer
            open={drawerOpen}
            onOpenChange={setDrawerOpen}
            nav={nav}
            current={place?.key ?? null}
            pathname={pathname}
            user={user}
            rank={rank}
            isGuest={isGuest}
            space={space}
            canOverview={canOverview}
            badges={badges}
            editing={editing}
            onEditStart={() => setEditing(true)}
            onEditDone={() => setEditing(false)}
            onReset={resetOrder}
            canReset={hasOrder(order)}
            onReorder={reorderPlaces}
            orderLocked={orderLocked}
            settingsHref={settings?.href}
            listSlot={listSlot}
            presence={<PeopleDock variant="drawer" enabled={!isGuest && peopleDock} />}
            guide={!isGuest && siteGuide}
          />
          {/* «ترتيب»: «تم» / «رجّع» for the rail (the drawer, being modal, carries its own inside it); never while the company's order is set: the mode cannot start */}
          {editing && !orderLocked && !drawerOpen ? (
            <div className="fixed end-0 start-0 bottom-[calc(1rem+env(safe-area-inset-bottom))] z-40 mx-auto w-[min(22rem,calc(100vw-2rem))] rounded-2xl border border-border bg-surface-1 p-3 shadow-lg">
              <NavOrderControls onDone={() => setEditing(false)} onReset={resetOrder} canReset={hasOrder(order)} />
            </div>
          ) : null}
        </>
      ) : tgTabBar && !isGuest ? null : (
        <BottomNav
          places={nav.places}
          current={place?.key ?? null}
          pathname={pathname}
          badges={badges}
          editing={editing}
          onEditStart={() => setEditing(true)}
          onEditDone={() => setEditing(false)}
          onReorder={reorderPlaces}
          onReset={resetOrder}
          canReset={hasOrder(order)}
        />
      )}

      {tgTabBar && !isGuest ? <TelegramTabBar pathname={pathname} chatUnread={chatUnread} user={{ name: user.name, avatarUrl: user.avatarUrl ?? null }} /> : null}

      {/* the round quick chat in the corner (the owner's ask, 2026-10-30); the chat page itself is the full
          conversation, so the button stays out of its way, and never for a guest (no DMs at all) */}
      {/* the outer condition decides whether the chunk is fetched at all; the prop is the component's own rule, worded as the tests of quick-chat and site-guide pin it */}
      {!isGuest && quickChat ? <QuickChat enabled={!isGuest && quickChat && place?.key !== "chat"} /> : null}
      {!isGuest && siteGuide ? <SiteGuide enabled={!isGuest && siteGuide} /> : null}
    </div>
    </FrameBridgeContext.Provider>
  );
}
