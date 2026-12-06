"use client";

import { useCallback, useEffect, useRef, useState, type ReactNode } from "react";
import { createPortal } from "react-dom";
import { X } from "lucide-react";
import { useI18n } from "@/lib/i18n";
import { keyStep } from "@/lib/knowledge/cover-flow-math";
import { backdropOpacity, clampScale, clampView, DOUBLE_TAP_SCALE, isDoubleTap, judgeGesture, pinchScale, wrapIndex, zoomAround, type Box, type View } from "@/lib/knowledge/lightbox-math";

export interface LightboxItem {
  id: string;
  url: string;
  alt: string;
}

const EASE = "transform 240ms cubic-bezier(0.2, 0.8, 0.2, 1)";
/** a pointer that moved less than this (px) has not started a gesture */
const SLOP = 8;

/**
 * The full-screen viewer (Q1.4), the same for every picture in every mode. Swipe sideways to the neighbour, pinch or double-tap to zoom (and drag a zoomed
 * picture around), pull down to close; Esc closes, the arrows move, the wheel zooms. ONE row of buttons for the CURRENT picture (`actions`) sits under it —
 * there is never a row of buttons under every picture.
 *
 * Gestures write `transform` straight to the elements (no React render per move), so a phone keeps its frame rate; only the index lives in React. The
 * page behind stops scrolling while it is open and keeps its place when it closes. In Arabic the strip lies the other way round (the next picture is on the
 * left), which is read from the page, not assumed.
 */
export function Lightbox({ items, index, onIndex, onClose, actions, label }: { items: LightboxItem[]; index: number; onIndex: (i: number) => void; onClose: () => void; actions?: (index: number) => ReactNode; label: string }) {
  const { t } = useI18n();
  const dialog = useRef<HTMLDivElement>(null);
  const viewport = useRef<HTMLDivElement>(null);
  const backdrop = useRef<HTMLDivElement>(null);
  const strip = useRef<HTMLDivElement>(null);
  const slides = useRef<Record<number, HTMLDivElement | null>>({});
  const [mounted, setMounted] = useState(false);
  const dirRef = useRef<1 | -1>(-1);
  const indexRef = useRef(index);
  indexRef.current = index;
  const countRef = useRef(items.length);
  countRef.current = items.length;
  const reducedRef = useRef(false);

  // the live view of the CURRENT picture and the live gesture
  const view = useRef<View>({ scale: 1, x: 0, y: 0 });
  const pointers = useRef(new Map<number, { x: number; y: number }>());
  const g = useRef({
    mode: "idle" as "idle" | "pan" | "pinch" | "swipe" | "pull",
    x0: 0,
    y0: 0,
    t0: 0,
    view0: { scale: 1, x: 0, y: 0 } as View,
    dist0: 0,
    mid0: { x: 0, y: 0 },
    last: { x: 0, y: 0, t: 0 },
    v: { x: 0, y: 0 },
    moved: false,
  });
  const lastTap = useRef<{ t: number; x: number; y: number } | null>(null);

  useEffect(() => setMounted(true), []);

  const frame = (): Box => ({ w: viewport.current?.clientWidth ?? 1, h: viewport.current?.clientHeight ?? 1 });
  const contentBox = (): Box => {
    const img = slides.current[indexRef.current]?.querySelector("img");
    return { w: img?.offsetWidth ?? 1, h: img?.offsetHeight ?? 1 };
  };

  const writeSlide = (v: View, ease: boolean, extraY = 0) => {
    const el = slides.current[indexRef.current]?.firstElementChild as HTMLElement | null;
    if (!el) return;
    el.style.transition = ease && !reducedRef.current ? EASE : "none";
    el.style.transform = `translate3d(${v.x}px,${v.y + extraY}px,0) scale(${v.scale})`;
  };
  const writeStrip = (x: number, ease: boolean) => {
    if (!strip.current) return;
    strip.current.style.transition = ease && !reducedRef.current ? EASE : "none";
    strip.current.style.transform = `translate3d(${x}px,0,0)`;
  };
  const writeBackdrop = (o: number) => {
    if (backdrop.current) backdrop.current.style.opacity = String(o);
  };

  const resetView = useCallback((ease: boolean) => {
    view.current = { scale: 1, x: 0, y: 0 };
    writeSlide(view.current, ease);
    writeStrip(0, ease);
    writeBackdrop(1);
  }, []);

  // moving to another picture: the new one starts unzoomed, the strip is back at rest
  useEffect(() => {
    view.current = { scale: 1, x: 0, y: 0 };
    for (const el of Object.values(slides.current)) {
      const inner = el?.firstElementChild as HTMLElement | null;
      if (inner) {
        inner.style.transition = "none";
        inner.style.transform = "none";
      }
    }
    writeStrip(0, false);
    writeBackdrop(1);
  }, [index]);

  const go = useCallback(
    (to: number, animate: boolean) => {
      const next = wrapIndex(to, countRef.current);
      if (next === indexRef.current) {
        resetView(true);
        return;
      }
      if (animate && !reducedRef.current && strip.current && viewport.current) {
        const w = viewport.current.clientWidth;
        const toward = (next > indexRef.current ? -1 : 1) * dirRef.current;
        writeStrip(toward * w, true);
        window.setTimeout(() => onIndex(next), 200);
      } else onIndex(next);
    },
    [onIndex, resetView],
  );

  const close = useCallback(() => onClose(), [onClose]);

  // direction, reduced motion, page scroll lock, focus
  useEffect(() => {
    const el = dialog.current;
    if (!mounted || !el) return;
    dirRef.current = getComputedStyle(el).direction === "rtl" ? -1 : 1;
    reducedRef.current = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    const before = document.activeElement as HTMLElement | null;
    const overflow = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    // the floating chat button steps aside while the viewer owns the screen (globals.css)
    document.body.setAttribute("data-zk-viewer", "");
    el.focus();
    return () => {
      document.body.style.overflow = overflow;
      document.body.removeAttribute("data-zk-viewer");
      before?.focus?.();
    };
  }, [mounted]);

  // the wheel zooms around the cursor (a native listener: React's is passive and could not stop the page)
  useEffect(() => {
    const el = viewport.current;
    if (!mounted || !el) return;
    const onWheel = (e: WheelEvent) => {
      e.preventDefault();
      const r = el.getBoundingClientRect();
      const origin = { x: e.clientX - (r.left + r.width / 2), y: e.clientY - (r.top + r.height / 2) };
      const next = clampScale(view.current.scale * Math.exp(-e.deltaY * (e.ctrlKey ? 0.01 : 0.0018)));
      view.current = clampView(zoomAround(view.current, next, origin), frame(), contentBox());
      writeSlide(view.current, false);
    };
    el.addEventListener("wheel", onWheel, { passive: false });
    return () => el.removeEventListener("wheel", onWheel);
  }, [mounted]);

  const onKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === "Escape") {
      e.preventDefault();
      close();
      return;
    }
    if (e.key === "Tab") {
      // the focus stays inside the viewer
      const nodes = Array.from(dialog.current?.querySelectorAll<HTMLElement>("button, [href], input, [tabindex]:not([tabindex='-1'])") ?? []).filter((n) => !n.hasAttribute("disabled"));
      if (nodes.length === 0) return;
      const first = nodes[0]!;
      const last = nodes[nodes.length - 1]!;
      if (e.shiftKey && document.activeElement === first) {
        e.preventDefault();
        last.focus();
      } else if (!e.shiftKey && document.activeElement === last) {
        e.preventDefault();
        first.focus();
      }
      return;
    }
    const step = keyStep(e.key, dirRef.current);
    if (step) {
      e.preventDefault();
      go(indexRef.current + step, true);
    }
  };

  // ---- the fingers ----
  const rel = (p: { x: number; y: number }) => {
    const r = viewport.current!.getBoundingClientRect();
    return { x: p.x - (r.left + r.width / 2), y: p.y - (r.top + r.height / 2) };
  };
  const two = () => {
    const [a, b] = Array.from(pointers.current.values());
    return { dist: Math.hypot(a!.x - b!.x, a!.y - b!.y), mid: { x: (a!.x + b!.x) / 2, y: (a!.y + b!.y) / 2 } };
  };

  const onPointerDown = (e: React.PointerEvent) => {
    if ((e.target as HTMLElement).closest("button, a, input")) return;
    pointers.current.set(e.pointerId, { x: e.clientX, y: e.clientY });
    viewport.current?.setPointerCapture(e.pointerId);
    const s = g.current;
    if (pointers.current.size === 2) {
      const { dist, mid } = two();
      s.mode = "pinch";
      s.dist0 = dist;
      s.mid0 = rel(mid);
      s.view0 = { ...view.current };
      s.moved = true;
    } else {
      s.mode = "idle";
      s.x0 = e.clientX;
      s.y0 = e.clientY;
      s.t0 = e.timeStamp;
      s.view0 = { ...view.current };
      s.last = { x: e.clientX, y: e.clientY, t: e.timeStamp };
      s.v = { x: 0, y: 0 };
      s.moved = false;
    }
  };

  const onPointerMove = (e: React.PointerEvent) => {
    if (!pointers.current.has(e.pointerId)) return;
    pointers.current.set(e.pointerId, { x: e.clientX, y: e.clientY });
    const s = g.current;
    if (s.mode === "pinch" && pointers.current.size >= 2) {
      const { dist, mid } = two();
      const scale = pinchScale(s.view0.scale, s.dist0, dist);
      const m = rel(mid);
      const zoomed = zoomAround(s.view0, scale, s.mid0);
      view.current = { scale: zoomed.scale, x: zoomed.x + (m.x - s.mid0.x), y: zoomed.y + (m.y - s.mid0.y) };
      writeSlide(view.current, false);
      return;
    }
    if (pointers.current.size !== 1) return;
    const dx = e.clientX - s.x0;
    const dy = e.clientY - s.y0;
    const dt = Math.max(1, e.timeStamp - s.last.t);
    s.v = { x: (e.clientX - s.last.x) / dt, y: (e.clientY - s.last.y) / dt };
    s.last = { x: e.clientX, y: e.clientY, t: e.timeStamp };
    if (s.mode === "idle") {
      if (Math.hypot(dx, dy) < SLOP) return;
      s.moved = true;
      s.mode = view.current.scale > 1.02 ? "pan" : Math.abs(dx) > Math.abs(dy) ? "swipe" : "pull";
    }
    if (s.mode === "pan") {
      view.current = { scale: view.current.scale, x: s.view0.x + dx, y: s.view0.y + dy };
      writeSlide(view.current, false);
    } else if (s.mode === "swipe") {
      // no neighbour on that side: the strip resists instead of moving freely
      const forward = dx * dirRef.current < 0;
      const blocked = forward ? indexRef.current >= countRef.current - 1 : indexRef.current <= 0;
      writeStrip(blocked ? dx * 0.28 : dx, false);
    } else if (s.mode === "pull") {
      const down = Math.max(0, dy);
      writeSlide(view.current, false, down);
      writeBackdrop(backdropOpacity(down, frame().h));
    }
  };

  const endGesture = (e: React.PointerEvent, cancelled: boolean) => {
    if (!pointers.current.has(e.pointerId)) return;
    pointers.current.delete(e.pointerId);
    viewport.current?.releasePointerCapture?.(e.pointerId);
    const s = g.current;
    if (s.mode === "pinch") {
      if (pointers.current.size >= 1) {
        // one finger stays down: it carries on as a pan from where the pinch ended
        const [p] = Array.from(pointers.current.values());
        s.mode = "pan";
        s.x0 = p!.x;
        s.y0 = p!.y;
        s.view0 = { ...view.current };
        return;
      }
      view.current = view.current.scale < 1.04 ? { scale: 1, x: 0, y: 0 } : clampView(view.current, frame(), contentBox());
      writeSlide(view.current, true);
      s.mode = "idle";
      return;
    }
    if (pointers.current.size > 0) return;
    const dx = e.clientX - s.x0;
    const dy = e.clientY - s.y0;
    const mode = s.mode;
    s.mode = "idle";
    if (cancelled) {
      resetView(true);
      return;
    }
    if (mode === "pan") {
      view.current = clampView(view.current, frame(), contentBox());
      writeSlide(view.current, true);
      return;
    }
    if (mode === "swipe" || mode === "pull") {
      const verdict = judgeGesture({ dx, dy, vx: s.v.x, vy: s.v.y }, frame().w, dirRef.current);
      if (verdict === "close") {
        writeSlide(view.current, true, frame().h);
        writeBackdrop(0);
        window.setTimeout(close, reducedRef.current ? 0 : 200);
      } else if (verdict === "next" || verdict === "previous") {
        const forward = verdict === "next";
        const blocked = forward ? indexRef.current >= countRef.current - 1 : indexRef.current <= 0;
        if (blocked) resetView(true);
        else go(indexRef.current + (forward ? 1 : -1), true);
      } else resetView(true);
      return;
    }
    // a tap that did not move: two of them in a row zoom in or out around the tapped spot
    const now = { t: e.timeStamp, x: e.clientX, y: e.clientY };
    if (isDoubleTap(lastTap.current, now)) {
      lastTap.current = null;
      if (view.current.scale > 1.02) view.current = { scale: 1, x: 0, y: 0 };
      else view.current = clampView(zoomAround(view.current, DOUBLE_TAP_SCALE, rel({ x: e.clientX, y: e.clientY })), frame(), contentBox());
      writeSlide(view.current, true);
    } else lastTap.current = now;
  };

  if (!mounted) return null;
  const at = wrapIndex(index, items.length);
  const near = [at - 1, at, at + 1].filter((i) => i >= 0 && i < items.length);
  const item = items[at];
  if (!item) return null;

  return createPortal(
    <div ref={dialog} role="dialog" aria-modal="true" aria-label={label} tabIndex={-1} onKeyDown={onKeyDown} className="fixed inset-0 z-[45] flex flex-col outline-none" data-lightbox>
      <div ref={backdrop} className="absolute inset-0 bg-scrim" aria-hidden />
      <header className="relative z-10 flex items-center justify-between gap-2 p-3 text-on-photo">
        <span className="text-sm tabular-nums" aria-live="polite">{t("knowledge.lb.counter", { n: String(at + 1), total: String(items.length) })}</span>
        <button type="button" onClick={close} className="inline-flex size-11 items-center justify-center rounded-full bg-scrim/60 text-on-photo hover:bg-scrim/80 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent" aria-label={t("knowledge.lb.close")} data-lightbox-close>
          <X className="size-5" aria-hidden />
        </button>
      </header>
      <div
        ref={viewport}
        className="relative z-0 min-h-0 flex-1 touch-none select-none overflow-hidden"
        onPointerDown={onPointerDown}
        onPointerMove={onPointerMove}
        onPointerUp={(e) => endGesture(e, false)}
        onPointerCancel={(e) => endGesture(e, true)}
        data-lightbox-viewport
      >
        <div ref={strip} className="absolute inset-0" style={{ willChange: "transform" }}>
          {near.map((i) => (
            <div
              key={items[i]!.id}
              ref={(el) => {
                slides.current[i] = el;
              }}
              className="absolute inset-0 flex items-center justify-center"
              style={{ transform: `translate3d(${(i - at) * 100 * dirRef.current}%,0,0)` }}
              data-slide={i}
            >
              <div className="flex size-full items-center justify-center" style={{ willChange: i === at ? "transform" : undefined, transformOrigin: "50% 50%" }}>
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src={items[i]!.url} alt={items[i]!.alt} draggable={false} decoding="async" className="max-h-full max-w-full object-contain" />
              </div>
            </div>
          ))}
        </div>
      </div>
      <footer className="relative z-10 flex flex-wrap items-center justify-center gap-2 p-3 text-on-photo" data-lightbox-actions>
        {actions ? actions(at) : null}
      </footer>
    </div>,
    document.body,
  );
}
