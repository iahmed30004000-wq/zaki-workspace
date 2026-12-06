"use client";

import { useRef, useState } from "react";
import { Check, Maximize2 } from "lucide-react";
import { useI18n } from "@/lib/i18n";
import { keyStep } from "@/lib/knowledge/cover-flow-math";
import type { ModeOf } from "@/lib/knowledge/display";
import type { MediaItemDTO } from "@/server/services/knowledge-media";
import { CoverFlow } from "./cover-flow";
import { Pic } from "./pic";

/** The tick of the select mode: a circle that fills when the picture is chosen. */
function Tick({ on }: { on: boolean }) {
  const { t } = useI18n();
  return (
    <span className={`pointer-events-none absolute start-2 top-2 inline-flex size-6 items-center justify-center rounded-full ring-2 ${on ? "bg-accent text-accent-fg ring-accent" : "bg-surface-1/80 text-transparent ring-border"}`} aria-label={t("knowledge.select.tick")} data-tick={on ? "on" : "off"}>
      <Check className="size-3.5" aria-hidden />
    </span>
  );
}

/**
 * «آراء الزباين» inside a sheet (Q1.4), in the look the person (or the owner) chose: «ستوري» (one full-height item with progress bars, tap the start or end side to
 * go back or forward — the default), the cover-flow, «شلال» (a masonry that never crops a screenshot), or a list. A tap anywhere else opens the picture full
 * screen; in the select mode («نقّي») a tap ticks it instead. No buttons live under any picture.
 */
export function FeedbackDisplay({ items, mode, selecting, selected, onToggle, onOpen }: { items: MediaItemDTO[]; mode: ModeOf<"feedback">; selecting: boolean; selected: string[]; onToggle: (id: string) => void; onOpen: (i: number) => void }) {
  const { t } = useI18n();
  const [at, setAt] = useState(0);
  const current = Math.min(at, Math.max(0, items.length - 1));
  const down = useRef<{ x: number; y: number } | null>(null);
  const swiped = useRef(false);
  const label = (i: number) => items[i]?.caption || t("media.feedback_n", { n: String(i + 1) });
  const activate = (i: number) => (selecting ? onToggle(items[i]!.id) : onOpen(i));
  const isOn = (i: number) => selected.includes(items[i]!.id);
  const rtl = (el: HTMLElement) => getComputedStyle(el).direction === "rtl";

  if (mode === "flow") {
    return (
      <div data-feedback-display="flow">
        <CoverFlow
          count={items.length}
          label={t("knowledge.display.feedback")}
          aspect={0.62}
          onOpen={activate}
          renderCard={(i) => (
            <>
              <Pic fileId={items[i]!.fileId} alt={label(i)} width={360} fit="contain" className="size-full" />
              {selecting ? <Tick on={isOn(i)} /> : null}
            </>
          )}
        />
      </div>
    );
  }

  if (mode === "masonry") {
    return (
      <ul className="columns-2 gap-2 sm:columns-3" data-feedback-display="masonry">
        {items.map((f, i) => (
          <li key={f.id} className="mb-2 break-inside-avoid">
            <button type="button" aria-pressed={selecting ? isOn(i) : undefined} aria-label={label(i)} onClick={() => activate(i)} className={`relative block w-full overflow-hidden rounded-lg ring-1 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent ${selecting && isOn(i) ? "ring-2 ring-accent" : "ring-border"}`}>
              <Pic fileId={f.fileId} alt={label(i)} width={360} fit="contain" natural className="w-full" />
              {selecting ? <Tick on={isOn(i)} /> : null}
            </button>
          </li>
        ))}
      </ul>
    );
  }

  if (mode === "list") {
    return (
      <ul className="divide-y divide-border rounded-[14px] bg-surface-1" data-feedback-display="list">
        {items.map((f, i) => (
          <li key={f.id}>
            <button type="button" aria-pressed={selecting ? isOn(i) : undefined} onClick={() => activate(i)} className="flex w-full items-center gap-3 p-2.5 text-start transition-colors hover:bg-surface-2">
              <span className="relative shrink-0">
                <Pic fileId={f.fileId} alt="" width={160} fit="contain" className="h-16 w-12 rounded-md" />
                {selecting ? <Tick on={isOn(i)} /> : null}
              </span>
              <span className="min-w-0 flex-1 truncate text-sm font-medium">{label(i)}</span>
            </button>
          </li>
        ))}
      </ul>
    );
  }

  // «ستوري»: start side = back, end side = forward (the same as the arrows and the dots, in either reading direction), the middle opens (or ticks) the picture
  const go = (to: number) => setAt(Math.min(items.length - 1, Math.max(0, to)));
  const zone = "absolute inset-y-0 block focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent";
  return (
    <div
      className="mx-auto w-full max-w-sm select-none space-y-2"
      data-feedback-display="story"
      tabIndex={0}
      aria-roledescription="carousel"
      aria-label={t("knowledge.display.feedback")}
      onKeyDown={(e) => {
        const s = keyStep(e.key, rtl(e.currentTarget) ? -1 : 1);
        if (s) {
          e.preventDefault();
          go(current + s);
        } else if (e.key === "Enter" || e.key === " ") {
          e.preventDefault();
          activate(current);
        }
      }}
    >
      <div className="flex gap-1" aria-hidden data-story-bars>
        {items.map((f, i) => (
          <span key={f.id} className="h-1 flex-1 overflow-hidden rounded-full bg-fg/20">
            <span className={`block h-full rounded-full bg-accent transition-[width] duration-200 motion-reduce:transition-none ${i <= current ? "w-full" : "w-0"}`} />
          </span>
        ))}
      </div>
      <div
        className="relative h-[68vh] max-h-[640px] min-h-[320px] touch-pan-y overflow-hidden rounded-[14px] bg-surface-2"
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
            go(current + (dx * (rtl(e.currentTarget) ? -1 : 1) < 0 ? 1 : -1));
          }
        }}
      >
        <Pic key={items[current]!.fileId} fileId={items[current]!.fileId} alt={label(current)} width={720} fit="contain" eager className="size-full" />
        {selecting ? <Tick on={isOn(current)} /> : null}
        <button type="button" className={`${zone} start-0 w-[34%]`} aria-label={t("knowledge.story.prev")} data-story-prev onClick={() => { if (!swiped.current) go(current - 1); }} />
        <button type="button" className={`${zone} end-0 w-[34%]`} aria-label={t("knowledge.story.next")} data-story-next onClick={() => { if (!swiped.current) go(current + 1); }} />
        <button type="button" className={`${zone} start-[34%] w-[32%]`} aria-label={t(selecting ? "knowledge.select.tick" : "media.open_picture")} data-story-open onClick={() => { if (!swiped.current) activate(current); }} />
        {selecting ? null : (
          <button type="button" className="absolute end-2 top-2 z-10 inline-flex size-9 items-center justify-center rounded-full bg-scrim/60 text-on-photo hover:bg-scrim/80 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent" aria-label={t("knowledge.story.open")} title={t("knowledge.story.open")} data-story-expand onClick={() => onOpen(current)}>
            <Maximize2 className="size-4" aria-hidden />
          </button>
        )}
      </div>
    </div>
  );
}
