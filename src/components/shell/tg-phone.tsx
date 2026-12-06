"use client";

import { createContext, useContext, useEffect } from "react";
import { useIsDesktop } from "@/lib/chat/v2/use-media";
import { effectOn } from "@/lib/motion/effects";
import { SPOT_TARGETS, SPOT_VAR, spotlightMaskImage } from "@/lib/chat/v2/menu/spotlight";
import { TG_MOTION } from "@/lib/chat/v2/phone/motion";

/**
 * The company's switch `tgPhone` (Telegram's look and motion on a phone), handed down from the app's layout. Without a provider it is OFF, so a screen
 * drawn on its own is the previous one.
 */
const TgPhoneContext = createContext(false);

/** What answers a finger with Telegram's grey ripple: a chat row, a row of the settings, a card of an info page. */
export const TG_RIPPLE_TARGETS = "[data-chat-row], [data-archived-entry], [data-saved-entry], a[data-section], [data-tg-ripple]";

function ripple(event: PointerEvent): void {
  const from = event.target instanceof Element ? event.target.closest<HTMLElement>(TG_RIPPLE_TARGETS) : null;
  if (!from || !from.closest("[data-tg-phone]") || !effectOn("transitions") || window.innerWidth >= 768) return;
  const box = from.getBoundingClientRect();
  const dot = document.createElement("span");
  dot.className = "zk-tg-ripple";
  dot.setAttribute("aria-hidden", "true");
  dot.style.left = `${event.clientX - box.left}px`;
  dot.style.top = `${event.clientY - box.top}px`;
  if (getComputedStyle(from).position === "static") from.style.position = "relative";
  from.style.overflow = "hidden";
  from.appendChild(dot);
  window.setTimeout(() => dot.remove(), TG_MOTION.rippleMs + 50);
}

/**
 * A2 — a menu of the page (the long press on a chat row, a «⋮») dims the page; the row whose trigger opened it is cut out of the dim so it stays lit. The
 * menu is drawn in a portal, so this looks for it on the document: when one is open it measures the row of its trigger and writes the mask the stylesheet's
 * dim reads; when it closes the mask is removed.
 */
function watchMenuSpotlight(): () => void {
  const root = document.documentElement;
  let last = "";
  const update = () => {
    const open = document.querySelector('[data-radix-popper-content-wrapper] > [role="menu"]');
    let value = "none";
    if (open) {
      const trigger = document.querySelector<HTMLElement>('[aria-haspopup="menu"][data-state="open"]');
      const row = trigger?.closest<HTMLElement>(SPOT_TARGETS) ?? null;
      if (row) {
        const box = row.getBoundingClientRect();
        value = spotlightMaskImage({ width: window.innerWidth, height: window.visualViewport?.height ?? window.innerHeight }, { top: box.top, left: box.left, width: box.width, height: box.height });
      }
    }
    if (value === last) return;
    last = value;
    if (value === "none") root.style.removeProperty(SPOT_VAR);
    else root.style.setProperty(SPOT_VAR, value);
  };
  const observer = new MutationObserver(update);
  // a menu is drawn in a portal directly under <body>: only its coming and going matters (watching the whole tree would run on every row a scroll draws)
  observer.observe(document.body, { childList: true });
  update();
  return () => {
    observer.disconnect();
    root.style.removeProperty(SPOT_VAR);
  };
}

export function TgPhoneProvider({ on, children }: { on: boolean; children: React.ReactNode }) {
  useEffect(() => {
    if (!on) return;
    // menus and toasts are drawn outside the frame: the page itself says the switch is on for them
    document.documentElement.setAttribute("data-tg-doc", "");
    document.addEventListener("pointerdown", ripple, { passive: true });
    const unwatch = watchMenuSpotlight();
    return () => {
      unwatch();
      document.documentElement.removeAttribute("data-tg-doc");
      document.removeEventListener("pointerdown", ripple);
    };
  }, [on]);
  return <TgPhoneContext.Provider value={on}>{children}</TgPhoneContext.Provider>;
}

/**
 * The mark the stylesheet looks for (`[data-tg-phone]`), with `data-tg-bar` while the floating bar is drawn. A box that takes no room (`contents`), and none
 * at all while the switch is off, so the previous screen's markup is exactly what it was.
 */
export function TgPhoneScope({ on, bar, children }: { on: boolean; bar: boolean; children: React.ReactNode }) {
  if (!on) return <>{children}</>;
  return (
    <div className="contents" data-tg-phone="" {...(bar ? { "data-tg-bar": "" } : {})}>
      {children}
    </div>
  );
}

/** The switch alone: for markup the server draws too (pair it with `max-md:` classes or the CSS scope `[data-tg-phone]`). */
export const useTgPhoneOn = (): boolean => useContext(TgPhoneContext);

/** The switch AND a phone-wide screen: for behaviour that only a browser runs (gestures, overlays in portals). False while the server draws. */
export function useTgPhone(): boolean {
  const on = useContext(TgPhoneContext);
  const desktop = useIsDesktop();
  return on && desktop === false;
}

/** For code outside React's tree (a toast's clock): is Telegram's phone look in force on this page right now? */
export function tgPhoneNow(): boolean {
  return typeof document !== "undefined" && document.documentElement?.hasAttribute("data-tg-doc") === true && typeof window.matchMedia === "function" && !window.matchMedia("(min-width: 768px)").matches;
}
