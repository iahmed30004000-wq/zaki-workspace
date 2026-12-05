"use client";

import React from "react";
import { initials } from "@/lib/format";
import { avatarGradient } from "@/lib/themes/avatar-slots";
import { cn } from "@/lib/utils";

/**
 * The person's circle: their picture when they uploaded one, their initials otherwise on one of seven fixed
 * gradients (`lib/themes/avatar-slots.ts`, chosen from `colorKey` — the id — so a rename keeps the colour; the name when no id is given). Only our own address is ever drawn (`/api/avatars/…`), never a
 * remote URL: a face that a colleague sees is a face this server holds.
 *
 * D1: when the picture FAILS (a 404, a broken file) the initials are drawn at once, and that address is not asked for again
 * for the rest of the page's life (one failed address is remembered, not retried by every row that shows the person).
 */
const failed = new Set<string>();

export function Avatar({
  name,
  src,
  className,
  colorKey,
}: {
  name: string;
  /** a stable key (the person's or the chat's id) that picks the gradient; the name when absent */
  colorKey?: string;
  /** `/api/avatars/<id>?v=<file>` — null (or absent) draws the initials */
  src?: string | null;
  className?: string;
}) {
  const [, rerender] = React.useState(0);
  const safe = src && src.startsWith("/api/avatars/") && !failed.has(src) ? src : null;
  if (safe) {
    return (
      <span
        aria-hidden="true"
        className={cn("relative flex h-9 w-9 shrink-0 items-center justify-center overflow-hidden rounded-full bg-surface-2", className)}
      >
        {/* eslint-disable-next-line @next/next/no-img-element -- our own small circle, already sized by CSS; next/image would need a fixed loader for a private route */}
        <img
          src={safe}
          alt=""
          loading="lazy"
          decoding="async"
          className="h-full w-full object-cover"
          onError={() => {
            failed.add(safe);
            rerender((n) => n + 1);
          }}
        />
      </span>
    );
  }
  return (
    <span
      aria-hidden="true"
      className={cn("flex h-9 w-9 shrink-0 items-center justify-center rounded-full font-medium uppercase text-on-photo", className)}
      // the letters are 37 % of the circle (Telegram: 19.4 at 54, 14.8 at 40): the disc is a size container and the letters read its smaller side
      style={{ backgroundImage: avatarGradient(colorKey || name), containerType: "size" }}
    >
      <span style={{ fontSize: "37cqmin", lineHeight: 1 }}>{initials(name)}</span>
    </span>
  );
}

/** The address is remembered as failed (the tests, and the `onError` above). */
export function markAvatarFailed(src: string): void {
  failed.add(src);
}

/** For the tests: forget the failed addresses. */
export function resetFailedAvatars(): void {
  failed.clear();
}
