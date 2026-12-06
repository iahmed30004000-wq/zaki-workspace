"use client";

import { useEffect, useState } from "react";
import { Check } from "lucide-react";
import { useI18n } from "@/lib/i18n";
import { cn } from "@/lib/utils";
import { WALLPAPER_OPTIONS, DEFAULT_WALLPAPER, type Look } from "@/lib/chat/wallpaper-config";
import { chooseWallpaper, currentWallpaper, wallpaperVars } from "@/lib/chat/wallpaper";
import { Group, Scope } from "@/components/settings-me/parts";

/** The width of one repeat inside a swatch (the chat itself draws a tile `WALLPAPER_TILE_PX` wide; a swatch is a small window onto the same rules). */
const SWATCH_TILE = "96px";

/**
 * «خلفية الدردشة»: the library of `src/lib/chat/wallpaper-config.ts`, one swatch per option, drawn by the very rules the chat uses (`wallpaperVars`). The choice is
 * THIS browser's (a cookie and the device storage, `chooseWallpaper`): no account field, so another device keeps its own. A browser that never chose shows the
 * look's default as selected.
 */
export function WallpaperBlock() {
  const { t } = useI18n();
  const [chosen, setChosen] = useState<string | undefined>(undefined);
  const [look, setLook] = useState<Look>("light");

  useEffect(() => {
    const html = document.documentElement;
    const read = () => {
      setLook(html.classList.contains("dark") ? "dark" : "light");
      setChosen(currentWallpaper(html, window.localStorage));
    };
    read();
    // the theme can change while this screen is open (the look decides the default and the telegram style's colours)
    const watch = new MutationObserver(read);
    watch.observe(html, { attributes: true, attributeFilter: ["class"] });
    return () => watch.disconnect();
  }, []);

  const selected = chosen ?? DEFAULT_WALLPAPER[look];

  function pick(key: string) {
    if (chooseWallpaper(key, { html: document.documentElement, doc: document, store: window.localStorage })) setChosen(key);
  }

  return (
    <Group title={t("settingsMe.c.wallpaper")} hint={t("settingsMe.c.wallpaper.hint")} id="c-wallpaper">
      <div role="radiogroup" aria-label={t("settingsMe.c.wallpaper")} className="grid grid-cols-2 gap-2 sm:grid-cols-4">
        {WALLPAPER_OPTIONS.map((option) => (
          <button
            key={option.key}
            type="button"
            role="radio"
            aria-checked={option.key === selected}
            data-wallpaper={option.key}
            data-wallpaper-kind={option.kind}
            onClick={() => pick(option.key)}
            className={cn(
              "zk-wp-paint relative flex min-h-24 flex-col items-center justify-end overflow-hidden rounded-xl border-2 p-1.5 text-xs transition-colors",
              option.key === selected ? "border-accent text-fg" : "border-transparent text-fg-muted hover:border-accent/50",
            )}
            style={{ ...wallpaperVars(option, look), "--wp-size": SWATCH_TILE } as React.CSSProperties}
          >
            <span className="relative rounded-full bg-surface-1/90 px-2 py-0.5 text-fg">{option.name}</span>
            {option.key === selected ? <Check aria-hidden="true" className="absolute end-1 top-1 size-4 text-accent" /> : null}
          </button>
        ))}
      </div>
      <Scope device />
    </Group>
  );
}
