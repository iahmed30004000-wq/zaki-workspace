"use client";

import React from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { Bell, Bookmark, CircleUserRound, Compass, Folder, Menu, MoonStar, MoreVertical, Settings, Sun, Users, UsersRound } from "lucide-react";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { useThemeToggle } from "@/components/theme/use-theme-toggle";
import { useTgPhoneOn } from "@/components/shell/tg-phone";
import { TG_MOTION } from "@/lib/chat/v2/phone/motion";
import { ct } from "@/lib/chat/text";
import { listMenuItemsOf } from "@/lib/chat/v2/list-menu";
import { openSavedId } from "@/lib/chat/v2/menu/menu-context";
import { cn } from "@/lib/utils";

/** What the phone's bar moves into the «⋮» when it draws neither «☰» nor a bell of its own (the owner's pictures show only the app's name and the «⋮»). */
export const ListMenuExtrasContext = React.createContext<{ openDrawer: () => void; openNotifications: () => void } | null>(null);

/**
 * The list's main «⋮» (Telegram's top-corner menu, under `tgLook`): «وضع النهار» / «وضع الليل» (the same switch as everywhere), «جهات الاتصال» (`/contacts`), «مجموعة جديدة» and
 * «الرسائل المحفوظة» (my own chat with myself, made on first use by the dm door). Nothing the app cannot do is offered (no proxy, no calls list).
 */
export function ListMenu({ guest, onNewGroup, variant = "more", folders = false }: { guest: boolean; onNewGroup?: () => void; /** «main»: the computer's «☰» at the start of the list's head, with the profile and the settings too */ variant?: "more" | "main"; /** the company's folders are on: the computer's menu opens where they are made */ folders?: boolean }) {
  const main = variant === "main";
  // «المرشد» floats over the list's card on a computer, so the chat's stylesheet puts its button away there: this menu presses it
  const [guide, setGuide] = React.useState<HTMLButtonElement | null>(null);
  const lookForGuide = (open: boolean) => {
    if (open && main) setGuide(document.querySelector<HTMLButtonElement>('[data-site-guide="root"] > button'));
  };
  const router = useRouter();
  const { dark, setDark } = useThemeToggle();
  const tg = useTgPhoneOn();
  const extras = React.useContext(ListMenuExtrasContext);
  const trigger = React.useRef<HTMLButtonElement>(null);
  const turnTheme = () => {
    if (!tg) return setDark(!dark);
    const box = trigger.current?.getBoundingClientRect();
    const origin = box ? { x: box.left + box.width / 2, y: box.top + box.height / 2 } : undefined;
    window.setTimeout(() => setDark(!dark, origin, false, "circle"), TG_MOTION.themeMenuMs);
  };
  const items = listMenuItemsOf({ guest, canGroup: onNewGroup !== undefined });
  const [missed, setMissed] = React.useState(false);
  const openSaved = async () => {
    const id = await openSavedId();
    if (id) router.push(`/chat/${encodeURIComponent(id)}`);
    else setMissed(true);
  };
  return (
    <>
      <DropdownMenu onOpenChange={lookForGuide}>
        <DropdownMenuTrigger asChild>
          <button
            ref={trigger}
            type="button"
            data-list-menu={main ? "main" : true}
            aria-label={ct("chatui.listmenu.label")}
            className={cn("grid shrink-0 place-items-center rounded-full text-fg hover:bg-surface-2 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent", main ? "size-10" : "size-11")}
          >
            {main ? <Menu aria-hidden="true" className="size-6" /> : <MoreVertical aria-hidden="true" className="size-5" />}
          </button>
        </DropdownMenuTrigger>
        <DropdownMenuContent align={main ? "start" : "end"} className="z-[60] min-w-56" {...(main ? { "data-dk-menu": "" } : {})}>
          {main ? (
            <DropdownMenuItem asChild data-list-menu-item="profile" className="gap-3">
              <Link href="/profile">
                <CircleUserRound aria-hidden="true" className="size-5 shrink-0 text-fg-muted" />
                {ct("chatui.listmenu.profile")}
              </Link>
            </DropdownMenuItem>
          ) : null}
          {extras ? (
            <>
              <DropdownMenuItem data-list-menu-item="drawer" className="gap-3" onSelect={extras.openDrawer}>
                <Menu aria-hidden="true" className="size-5 shrink-0 text-fg-muted" />
                {ct("chatui.phone.menu")}
              </DropdownMenuItem>
              <DropdownMenuItem data-list-menu-item="notifications" className="gap-3" onSelect={extras.openNotifications}>
                <Bell aria-hidden="true" className="size-5 shrink-0 text-fg-muted" />
                {ct("notif.title")}
              </DropdownMenuItem>
            </>
          ) : null}
          {items.includes("theme") ? (
            <DropdownMenuItem data-list-menu-item="theme" className="gap-3" onSelect={turnTheme}>
              {dark ? <Sun aria-hidden="true" className="size-5 shrink-0 text-fg-muted" /> : <MoonStar aria-hidden="true" className="size-5 shrink-0 text-fg-muted" />}
              {ct(dark ? "chatui.listmenu.day" : "chatui.listmenu.night")}
            </DropdownMenuItem>
          ) : null}
          {items.includes("contacts") ? (
            <DropdownMenuItem asChild data-list-menu-item="contacts" className="gap-3">
              <Link href="/contacts">
                <Users aria-hidden="true" className="size-5 shrink-0 text-fg-muted" />
                {ct("chatui.listmenu.contacts")}
              </Link>
            </DropdownMenuItem>
          ) : null}
          {items.includes("group") && onNewGroup ? (
            <DropdownMenuItem data-list-menu-item="group" className="gap-3" onSelect={onNewGroup}>
              <UsersRound aria-hidden="true" className="size-5 shrink-0 text-fg-muted" />
              {ct("chatui.listmenu.group")}
            </DropdownMenuItem>
          ) : null}
          {items.includes("saved") ? (
            <DropdownMenuItem data-list-menu-item="saved" className="gap-3" onSelect={() => void openSaved()}>
              <Bookmark aria-hidden="true" className="size-5 shrink-0 text-fg-muted" />
              {ct("chatui.listmenu.saved")}
            </DropdownMenuItem>
          ) : null}
          {main && folders ? (
            <DropdownMenuItem asChild data-list-menu-item="folders" className="gap-3">
              <Link href="/settings/me/folders">
                <Folder aria-hidden="true" className="size-5 shrink-0 text-fg-muted" />
                {ct("chatui.listmenu.folders")}
              </Link>
            </DropdownMenuItem>
          ) : null}
          {main && guide ? (
            <DropdownMenuItem data-list-menu-item="guide" className="gap-3" onSelect={() => window.setTimeout(() => guide.click(), 0)}>
              <Compass aria-hidden="true" className="size-5 shrink-0 text-fg-muted" />
              {ct("chatui.listmenu.guide")}
            </DropdownMenuItem>
          ) : null}
          {main && !guest ? (
            <DropdownMenuItem asChild data-list-menu-item="settings" className="gap-3">
              <Link href="/settings">
                <Settings aria-hidden="true" className="size-5 shrink-0 text-fg-muted" />
                {ct("chatui.listmenu.settings")}
              </Link>
            </DropdownMenuItem>
          ) : null}
        </DropdownMenuContent>
      </DropdownMenu>
      {missed ? (
        <span role="status" data-list-menu-note className="sr-only">
          {ct("chatui.listmenu.saved_failed")}
        </span>
      ) : null}
    </>
  );
}
