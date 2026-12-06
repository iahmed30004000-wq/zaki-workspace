"use client";

import { useRef, useState } from "react";
import { ChevronLeft, ChevronRight } from "lucide-react";
import { useI18n } from "@/lib/i18n";
import type { ModeOf } from "@/lib/knowledge/display";
import { keyStep } from "@/lib/knowledge/cover-flow-math";
import type { MediaItemDTO } from "@/server/services/knowledge-media";
import { CoverFlow } from "./cover-flow";
import { Pic } from "./pic";

/**
 * The product photos inside a sheet (Q1.4): «كبيرة + شريط» (one big photo with a strip of thumbnails under it, the default), the cover-flow, or a grid. A tap on a
 * photo in any of them opens the full-screen viewer at that photo; there are no buttons under the photos.
 */
export function PhotosDisplay({ items, mode, productName, onOpen }: { items: MediaItemDTO[]; mode: ModeOf<"photos">; productName: string; onOpen: (i: number) => void }) {
  const { t } = useI18n();
  const [at, setAt] = useState(0);
  const current = Math.min(at, items.length - 1);
  const swiped = useRef(false);
  const down = useRef<{ x: number; y: number } | null>(null);
  const alt = (i: number) => items[i]?.caption || t("media.photo_of", { n: String(i + 1), name: productName });

  if (mode === "flow") {
    return (
      <div data-photos-display="flow">
        <CoverFlow count={items.length} label={t("knowledge.display.photos")} aspect={0.9} onOpen={onOpen} renderCard={(i) => <Pic fileId={items[i]!.fileId} alt={alt(i)} width={360} className="size-full" />} />
      </div>
    );
  }

  if (mode === "grid") {
    return (
      <ul className="grid grid-cols-3 gap-2 sm:grid-cols-4" data-photos-display="grid">
        {items.map((p, i) => (
          <li key={p.id}>
            <button type="button" className="block w-full overflow-hidden rounded-lg ring-1 ring-border focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent" onClick={() => onOpen(i)} aria-label={t("media.open_picture")}>
              <Pic fileId={p.fileId} alt={alt(i)} width={360} className="aspect-square w-full" />
            </button>
          </li>
        ))}
      </ul>
    );
  }

  // «كبيرة + شريط»
  const step = (by: 1 | -1) => setAt(Math.min(items.length - 1, Math.max(0, current + by)));
  const rtl = (el: HTMLElement) => getComputedStyle(el).direction === "rtl";
  return (
    <div className="mx-auto w-full max-w-md space-y-2" data-photos-display="big" onKeyDown={(e) => {
      const s = keyStep(e.key, rtl(e.currentTarget) ? -1 : 1);
      if (s) {
        e.preventDefault();
        step(s);
      }
    }}>
      <div
        className="group relative aspect-square w-full touch-pan-y overflow-hidden rounded-[14px] bg-surface-2"
        onPointerDown={(e) => {
          down.current = { x: e.clientX, y: e.clientY };
          swiped.current = false;
        }}
        onPointerUp={(e) => {
          const d = down.current;
          down.current = null;
          if (!d) return;
          const dx = e.clientX - d.x;
          if (Math.abs(dx) > 40 && Math.abs(dx) > Math.abs(e.clientY - d.y) * 1.4) {
            swiped.current = true;
            // the strip follows the finger: dragging away from the side the next photo lies on brings it
            step(dx * (rtl(e.currentTarget) ? -1 : 1) < 0 ? 1 : -1);
          }
        }}
      >
        <button
          type="button"
          className="absolute inset-0 block"
          aria-label={t("media.open_picture")}
          onClick={() => {
            if (!swiped.current) onOpen(current);
          }}
          data-photo-main
        >
          <Pic key={items[current]!.fileId} fileId={items[current]!.fileId} alt={alt(current)} width={720} fit="contain" eager className="size-full" />
        </button>
        {items.length > 1 ? (
          <>
            <button type="button" className="absolute start-2 top-1/2 inline-flex size-9 -translate-y-1/2 items-center justify-center rounded-full bg-surface-1/90 shadow-card disabled:opacity-40" onClick={() => step(-1)} disabled={current <= 0} aria-label={t("knowledge.cf.prev")}>
              <ChevronLeft className="size-5 rtl:hidden" aria-hidden />
              <ChevronRight className="size-5 ltr:hidden" aria-hidden />
            </button>
            <button type="button" className="absolute end-2 top-1/2 inline-flex size-9 -translate-y-1/2 items-center justify-center rounded-full bg-surface-1/90 shadow-card disabled:opacity-40" onClick={() => step(1)} disabled={current >= items.length - 1} aria-label={t("knowledge.cf.next")}>
              <ChevronRight className="size-5 rtl:hidden" aria-hidden />
              <ChevronLeft className="size-5 ltr:hidden" aria-hidden />
            </button>
          </>
        ) : null}
      </div>
      {items.length > 1 ? (
        <ul className="flex gap-2 overflow-x-auto pb-1" role="tablist" aria-label={t("knowledge.display.photos")}>
          {items.map((p, i) => (
            <li key={p.id} className="shrink-0">
              <button
                type="button"
                role="tab"
                aria-selected={i === current}
                onClick={() => setAt(i)}
                aria-label={t("knowledge.cf.dot", { n: String(i + 1), total: String(items.length) })}
                className={`block overflow-hidden rounded-lg transition-shadow focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent ${i === current ? "ring-2 ring-accent" : "opacity-80 ring-1 ring-border hover:opacity-100"}`}
              >
                <Pic fileId={p.fileId} alt="" width={160} className="size-14" />
              </button>
            </li>
          ))}
        </ul>
      ) : null}
    </div>
  );
}
