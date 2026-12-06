"use client";

import { useEffect, useRef, useState } from "react";

/** The two doors of a stored picture: its original bytes, and a copy sized for a small slot (`/api/files/<id>/thumb`, 160 · 360 · 720 wide). */
export const rawUrl = (fileId: string): string => `/api/files/${fileId}/raw`;
export const thumbUrl = (fileId: string, width: 160 | 360 | 720): string => `/api/files/${fileId}/thumb?w=${width}`;

const RATIO_KEY = "knowledge.ratio.";
const FALLBACK_RATIO = 0.75;

/** The shape of a picture seen before in this tab (width / height), so the second sight of it takes its place before it has loaded. */
function knownRatio(fileId: string): number | null {
  try {
    const v = Number(sessionStorage.getItem(RATIO_KEY + fileId));
    return Number.isFinite(v) && v > 0.1 && v < 10 ? v : null;
  } catch {
    return null;
  }
}

/**
 * A picture in a slot of a fixed shape (Q1.4): the slot keeps its size while the picture loads, so nothing jumps; it is lazy, decoded off the main thread,
 * fades in, and asks for the size the slot needs. If the resized copy cannot be made the original is shown instead.
 *
 * `fit="cover"` fills the slot (a photo of the product in a tile); `fit="contain"` shows all of it. With `natural` the slot takes the picture's OWN shape
 * (a masonry never crops a screenshot): the shape of a picture not seen yet is a phone screen's until it loads, and is remembered for the next time.
 */
export function Pic({ fileId, alt, width = 360, fit = "cover", natural = false, className = "", eager = false }: { fileId: string; alt: string; width?: 160 | 360 | 720; fit?: "cover" | "contain"; natural?: boolean; className?: string; eager?: boolean }) {
  const [loaded, setLoaded] = useState(false);
  const [raw, setRaw] = useState(false);
  const [ratio, setRatio] = useState<number>(FALLBACK_RATIO);
  const img = useRef<HTMLImageElement>(null);

  useEffect(() => {
    if (natural) setRatio(knownRatio(fileId) ?? FALLBACK_RATIO);
  }, [fileId, natural]);

  // a picture already in the browser's cache is complete before React hands it the load handler
  useEffect(() => {
    const el = img.current;
    if (el?.complete && el.naturalWidth > 0) done(el);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [fileId, raw]);

  function done(el: HTMLImageElement) {
    setLoaded(true);
    if (natural && el.naturalWidth > 0) {
      const r = el.naturalWidth / el.naturalHeight;
      setRatio(r);
      try {
        sessionStorage.setItem(RATIO_KEY + fileId, String(r));
      } catch {
        /* not remembered */
      }
    }
  }

  return (
    <span className={`relative block overflow-hidden bg-surface-2 ${className}`} style={natural ? { aspectRatio: String(ratio) } : undefined}>
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img
        ref={img}
        src={raw ? rawUrl(fileId) : thumbUrl(fileId, width)}
        alt={alt}
        loading={eager ? "eager" : "lazy"}
        decoding="async"
        draggable={false}
        onLoad={(e) => done(e.currentTarget)}
        onError={() => {
          if (!raw) setRaw(true);
        }}
        className={`absolute inset-0 size-full transition-opacity duration-200 motion-reduce:transition-none ${fit === "cover" ? "object-cover" : "object-contain"} ${loaded ? "opacity-100" : "opacity-0"}`}
      />
    </span>
  );
}
