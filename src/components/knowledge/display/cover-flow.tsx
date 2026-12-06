"use client";

import { useCallback, useEffect, useLayoutEffect, useRef, useState, type ReactNode } from "react";

// the server renders no effects: it runs the plain one (no warning), the browser the layout one (the size is read before the first paint)
const useIsoLayoutEffect = typeof window !== "undefined" ? useLayoutEffect : useEffect;
import { ChevronLeft, ChevronRight, Pause, Play } from "lucide-react";
import { useI18n } from "@/lib/i18n";
import { clampIndex, dragToCards, geometryFor, keyStep, poseOf, poseStyle, rubber, settled, snapTarget, springStep, type SpringState } from "@/lib/knowledge/cover-flow-math";

/** More cards than this and the dots give way to a counter (a row of thirty dots is noise). */
const MAX_DOTS = 12;
/** a pointer that moved less than this (px) is a tap, not a drag */
const TAP_SLOP = 7;

/**
 * The 3D cover-flow (Q1.4), shared by the products, the photos and the feedback. The look is Zaki Pages' (`CoverFlow`: the centre card large and outlined, the
 * side cards tilted with rotateY and pushed back with translateZ, arrows, dots, drag) and the landing page slider's (swipe, autoplay, the current dot widens).
 *
 * How it stays alive and light:
 *  - ONE number drives everything, the continuous position `pos` (cards). Depth, tilt, size, shade and shadow are functions of it (`cover-flow-math.ts`), so
 *    they change continuously with the finger.
 *  - Dragging moves `pos` directly; letting go throws it (the velocity of the last moments) and a spring settles on a whole card, with a little overshoot.
 *  - It writes `transform` and `opacity` straight to the cards from one `requestAnimationFrame` loop that runs only while something moves: React renders the
 *    cards once (and when the active one changes), never per frame, and nothing here reads layout while it animates.
 *  - A cover-flow that is not on screen does not run, and one in a hidden tab does not autoplay.
 *  - Reading direction comes from the page (`direction` of the element): in Arabic the next card is to the left, the left arrow brings it, a drag toward the
 *    right brings it; prefers-reduced-motion drops the tilt, the spring and the autoplay (a card change is then immediate).
 */
export function CoverFlow({
  count,
  label,
  renderCard,
  onOpen,
  aspect = 0.8,
  active: controlled,
  onActive,
  autoplayKey,
  autoplayMs = 3800,
}: {
  count: number;
  label: string;
  /** the content of card `i`; it fills the card, whose shape is `aspect` (width / height) */
  renderCard: (i: number, active: boolean) => ReactNode;
  /** a tap on the card that is already in the middle, or Enter on the flow */
  onOpen: (i: number) => void;
  aspect?: number;
  /** the middle card, when the parent keeps it (the flow then follows it) */
  active?: number;
  onActive?: (i: number) => void;
  /** shows the play/pause button and keeps the person's choice under this key (off by default) */
  autoplayKey?: string;
  autoplayMs?: number;
}) {
  const { t } = useI18n();
  const root = useRef<HTMLElement>(null);
  const stage = useRef<HTMLDivElement>(null);
  const cards = useRef<Array<HTMLDivElement | null>>([]);
  const shades = useRef<Array<HTMLDivElement | null>>([]);
  const [width, setWidth] = useState(0);
  const [dir, setDir] = useState<1 | -1>(-1);
  const [reduced, setReduced] = useState(false);
  const [index, setIndex] = useState(() => clampIndex(controlled ?? 0, count));
  const [playing, setPlaying] = useState(false);

  // the live state of the motion (refs: it changes sixty times a second and must not re-render anything)
  const motion = useRef({ pos: clampIndex(controlled ?? 0, count), vel: 0, target: clampIndex(controlled ?? 0, count), raf: 0, last: 0, dragging: false, lastIndex: -1 });
  const geo = useRef(geometryFor(220));
  const dirRef = useRef<1 | -1>(-1);
  const countRef = useRef(count);
  countRef.current = count;
  const onActiveRef = useRef(onActive);
  onActiveRef.current = onActive;

  const cardW = Math.round(Math.min(Math.max(width * 0.54, 148), 250));
  // room above the card for its lift and below it for its shadow
  const stageH = Math.round(cardW / aspect + 56);

  const apply = useCallback(() => {
    const m = motion.current;
    const g = geo.current;
    const d = dirRef.current;
    for (let i = 0; i < countRef.current; i += 1) {
      const el = cards.current[i];
      if (!el) continue;
      const pose = poseOf(i, m.pos, d, g);
      const hidden = pose.opacity <= 0.01;
      if (hidden) {
        if (el.style.visibility !== "hidden") el.style.visibility = "hidden";
        continue;
      }
      const s = poseStyle(pose);
      if (el.style.visibility !== "visible") el.style.visibility = "visible";
      el.style.transform = s.transform;
      el.style.opacity = s.opacity;
      el.style.zIndex = s.zIndex;
      el.dataset["active"] = pose.active ? "true" : "false";
      const shade = shades.current[i];
      if (shade) shade.style.opacity = (pose.away * 0.45).toFixed(3);
    }
    const near = clampIndex(m.pos, countRef.current);
    if (near !== m.lastIndex) {
      m.lastIndex = near;
      setIndex(near);
      onActiveRef.current?.(near);
    }
  }, []);

  const loop = useCallback(
    (now: number) => {
      const m = motion.current;
      m.raf = 0;
      if (m.dragging) return;
      const dt = m.last ? Math.min((now - m.last) / 1000, 0.05) : 1 / 60;
      m.last = now;
      const next: SpringState = springStep({ p: m.pos, v: m.vel }, m.target, dt);
      m.pos = next.p;
      m.vel = next.v;
      if (settled(next, m.target)) {
        m.pos = m.target;
        m.vel = 0;
        m.last = 0;
        apply();
        return;
      }
      apply();
      m.raf = requestAnimationFrame(loop);
    },
    [apply],
  );

  const run = useCallback(() => {
    const m = motion.current;
    if (!m.raf) {
      m.last = 0;
      m.raf = requestAnimationFrame(loop);
    }
  }, [loop]);

  const goTo = useCallback(
    (i: number, instant = false) => {
      const m = motion.current;
      m.target = clampIndex(i, countRef.current);
      if (instant) {
        m.pos = m.target;
        m.vel = 0;
        apply();
      } else run();
    },
    [apply, run],
  );

  // size, reading direction and reduced motion: read once, and again when the box or the preference changes
  useIsoLayoutEffect(() => {
    const el = root.current;
    if (!el) return;
    const read = () => {
      setWidth(el.clientWidth);
      const d = getComputedStyle(el).direction === "rtl" ? -1 : 1;
      dirRef.current = d;
      setDir(d);
    };
    read();
    const ro = new ResizeObserver(read);
    ro.observe(el);
    return () => ro.disconnect();
  }, []);
  useEffect(() => {
    const q = window.matchMedia("(prefers-reduced-motion: reduce)");
    const read = () => setReduced(q.matches);
    read();
    q.addEventListener("change", read);
    return () => q.removeEventListener("change", read);
  }, []);
  useIsoLayoutEffect(() => {
    geo.current = geometryFor(cardW, reduced);
    apply();
  }, [cardW, reduced, dir, count, apply]);

  // the parent moved the middle card (or the number of cards changed)
  useEffect(() => {
    if (controlled === undefined) return;
    if (clampIndex(controlled, count) !== motion.current.target) goTo(controlled, reduced);
  }, [controlled, count, goTo, reduced]);
  useEffect(() => {
    if (motion.current.target > count - 1) goTo(count - 1, true);
  }, [count, goTo]);
  useEffect(() => {
    const m = motion.current;
    return () => {
      if (m.raf) cancelAnimationFrame(m.raf);
    };
  }, []);

  // the play/pause choice is the person's, kept per place
  useEffect(() => {
    if (!autoplayKey) return;
    try {
      setPlaying(localStorage.getItem(autoplayKey) === "1");
    } catch {
      /* off */
    }
  }, [autoplayKey]);
  useEffect(() => {
    if (!playing || reduced || count < 2) return;
    const id = window.setInterval(() => {
      const m = motion.current;
      if (m.dragging || document.hidden || root.current?.matches(":hover, :focus-within")) return;
      goTo(m.target >= countRef.current - 1 ? 0 : m.target + 1);
    }, autoplayMs);
    return () => window.clearInterval(id);
  }, [playing, reduced, count, autoplayMs, goTo]);

  // ---- the finger ----
  const touch = useRef<{ id: number; x0: number; y0: number; p0: number; moved: boolean; samples: Array<{ t: number; x: number }> } | null>(null);
  const feel = () => Math.max(1, geo.current.step * 1.5 + geo.current.gap * 0.35);

  const onPointerDown = (e: React.PointerEvent) => {
    if (e.pointerType === "mouse" && e.button !== 0) return;
    const m = motion.current;
    touch.current = { id: e.pointerId, x0: e.clientX, y0: e.clientY, p0: m.pos, moved: false, samples: [{ t: e.timeStamp, x: e.clientX }] };
  };
  const onPointerMove = (e: React.PointerEvent) => {
    const g = touch.current;
    if (!g || g.id !== e.pointerId) return;
    const dx = e.clientX - g.x0;
    if (!g.moved) {
      if (Math.abs(dx) < TAP_SLOP) return;
      // a mostly-vertical move is the page scrolling: it is not ours
      if (Math.abs(e.clientY - g.y0) > Math.abs(dx)) {
        touch.current = null;
        return;
      }
      g.moved = true;
      motion.current.dragging = true;
      motion.current.vel = 0;
      stage.current?.setPointerCapture(e.pointerId);
    }
    g.samples.push({ t: e.timeStamp, x: e.clientX });
    if (g.samples.length > 6) g.samples.shift();
    const m = motion.current;
    m.pos = rubber(g.p0 + dragToCards(dx, dirRef.current, feel()), countRef.current);
    apply();
  };
  const finish = (e: React.PointerEvent, cancelled: boolean) => {
    const g = touch.current;
    if (!g || g.id !== e.pointerId) return;
    touch.current = null;
    const m = motion.current;
    if (!g.moved) {
      // a tap: the middle card opens, another one comes to the middle
      if (cancelled) return;
      const hit = (e.target as HTMLElement).closest<HTMLElement>("[data-cf-i]");
      if (!hit) return;
      const i = Number(hit.dataset["cfI"]);
      if (i === clampIndex(m.pos, countRef.current)) onOpen(i);
      else goTo(i, reduced);
      return;
    }
    m.dragging = false;
    stage.current?.releasePointerCapture?.(e.pointerId);
    const first = g.samples[0]!;
    const last = g.samples[g.samples.length - 1]!;
    const dtMs = Math.max(1, last.t - first.t);
    // px per ms of the last moments, as cards per ms, in the reading direction
    const v = cancelled || dtMs > 120 ? 0 : dragToCards((last.x - first.x) / dtMs, dirRef.current, feel());
    m.target = snapTarget(m.pos, v, countRef.current);
    m.vel = reduced ? 0 : v * 1000;
    if (reduced) goTo(m.target, true);
    else run();
  };

  const onKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === "Enter" || e.key === " ") {
      e.preventDefault();
      onOpen(clampIndex(motion.current.target, count));
      return;
    }
    if (e.key === "Home" || e.key === "End") {
      e.preventDefault();
      goTo(e.key === "Home" ? 0 : count - 1, reduced);
      return;
    }
    const step = keyStep(e.key, dirRef.current);
    if (!step) return;
    e.preventDefault();
    goTo(motion.current.target + step, reduced);
  };

  const wheelLock = useRef(0);
  const onWheel = (e: React.WheelEvent) => {
    // a sideways trackpad swipe or shift+wheel moves one card at a time (vertical scrolling stays the page's)
    const x = Math.abs(e.deltaX) > Math.abs(e.deltaY) ? e.deltaX : e.shiftKey ? e.deltaY : 0;
    if (Math.abs(x) < 24 || e.timeStamp - wheelLock.current < 380) return;
    wheelLock.current = e.timeStamp;
    goTo(motion.current.target + Math.sign(x) * dirRef.current, reduced);
  };

  const prevIcon = dir === 1 ? <ChevronLeft className="size-5" aria-hidden /> : <ChevronRight className="size-5" aria-hidden />;
  const nextIcon = dir === 1 ? <ChevronRight className="size-5" aria-hidden /> : <ChevronLeft className="size-5" aria-hidden />;
  const arrow = "absolute top-1/2 z-10 hidden size-10 -translate-y-1/2 items-center justify-center rounded-full bg-surface-1/90 text-fg shadow-card transition-colors hover:bg-surface-2 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent disabled:opacity-40 sm:inline-flex";

  return (
    <section ref={root} role="region" aria-roledescription="carousel" aria-label={label} tabIndex={0} onKeyDown={onKeyDown} onWheel={onWheel} className="relative select-none rounded-[14px] outline-none focus-visible:ring-2 focus-visible:ring-accent" data-cover-flow>
      <div
        ref={stage}
        className="relative mx-auto touch-pan-y overflow-hidden"
        style={{ height: stageH, perspective: `${Math.round(cardW * 4.2)}px`, perspectiveOrigin: "50% 42%", cursor: "grab" }}
        onPointerDown={onPointerDown}
        onPointerMove={onPointerMove}
        onPointerUp={(e) => finish(e, false)}
        onPointerCancel={(e) => finish(e, true)}
        data-cf-stage
      >
        {Array.from({ length: count }, (_, i) => (
          <div
            key={i}
            ref={(el) => {
              cards.current[i] = el;
            }}
            data-cf-i={i}
            data-active={i === index ? "true" : "false"}
            aria-hidden={i !== index}
            className="group absolute top-5"
            style={{ width: cardW, left: "50%", marginLeft: -cardW / 2, height: Math.round(cardW / aspect), willChange: "transform, opacity", backfaceVisibility: "hidden", visibility: "hidden" }}
          >
            <div className="relative size-full overflow-hidden rounded-[14px] bg-surface-1 ring-1 ring-border transition-shadow group-data-[active=true]:shadow-card group-data-[active=true]:ring-2 group-data-[active=true]:ring-accent">
              {renderCard(i, i === index)}
              <div ref={(el) => { shades.current[i] = el; }} className="pointer-events-none absolute inset-0 bg-surface" style={{ opacity: 0 }} aria-hidden />
            </div>
            {/* the soft shadow under the card: a blurred ellipse, no reflection of the picture itself (that would draw every picture twice) */}
            <div className="pointer-events-none absolute inset-x-[10%] -bottom-3 h-4 rounded-[50%] bg-fg/25 blur-md" aria-hidden />
          </div>
        ))}
      </div>

      <button type="button" className={`${arrow} start-1`} onClick={() => goTo(motion.current.target - 1, reduced)} disabled={index <= 0} aria-label={t("knowledge.cf.prev")}>
        {prevIcon}
      </button>
      <button type="button" className={`${arrow} end-1`} onClick={() => goTo(motion.current.target + 1, reduced)} disabled={index >= count - 1} aria-label={t("knowledge.cf.next")}>
        {nextIcon}
      </button>

      {count > 1 ? (
        <div className="mt-1 flex items-center justify-center gap-2">
          {count <= MAX_DOTS ? (
            <div className="flex items-center gap-1.5" role="tablist" aria-label={label}>
              {Array.from({ length: count }, (_, i) => (
                <button
                  key={i}
                  type="button"
                  role="tab"
                  aria-selected={i === index}
                  aria-label={t("knowledge.cf.dot", { n: String(i + 1), total: String(count) })}
                  onClick={() => goTo(i, reduced)}
                  className={`h-1.5 rounded-full transition-[width,background-color] duration-200 motion-reduce:transition-none ${i === index ? "w-5 bg-accent" : "w-1.5 bg-fg/25 hover:bg-fg/40"}`}
                />
              ))}
            </div>
          ) : (
            <span className="text-xs text-fg-muted" aria-live="polite">{t("knowledge.lb.counter", { n: String(index + 1), total: String(count) })}</span>
          )}
          {autoplayKey && !reduced ? (
            <button
              type="button"
              className="inline-flex size-7 items-center justify-center rounded-full text-fg-muted hover:bg-surface-2 hover:text-fg"
              aria-pressed={playing}
              aria-label={t(playing ? "knowledge.cf.pause" : "knowledge.cf.autoplay")}
              title={t(playing ? "knowledge.cf.pause" : "knowledge.cf.autoplay")}
              onClick={() => {
                const next = !playing;
                setPlaying(next);
                try {
                  localStorage.setItem(autoplayKey, next ? "1" : "0");
                } catch {
                  /* not remembered */
                }
              }}
            >
              {playing ? <Pause className="size-3.5" aria-hidden /> : <Play className="size-3.5" aria-hidden />}
            </button>
          ) : null}
        </div>
      ) : null}
    </section>
  );
}
