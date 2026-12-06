"use client";

import { cn } from "@/lib/utils";
import { AR } from "@/lib/i18n/dict";

/** The logo of «Zaki Team»: the owner's picture (a dolphin and a paper plane on blue), a full square. The icons of the app are cut from the same file (scripts/make-icons.mjs). */
export const LOGO_SRC = "/brand/logo/zaki-team-512.webp";

/**
 * The mark of the app: the logo picture, shown with the rounded corners an app icon has. It is a 512-pixel picture
 * (sharp up to the largest place it is drawn) and carries the name of the app as its label. The name is `app.name` of
 * the dictionary, the one place that holds it.
 */
export function ZakiMark({ className }: { className?: string }) {
  // eslint-disable-next-line @next/next/no-img-element -- a fixed, committed picture of public/: nothing for the image optimiser to do
  return <img src={LOGO_SRC} alt={AR["app.name"]} width={512} height={512} decoding="async" draggable={false} className={cn("shrink-0 rounded-[22%] object-cover", className)} />;
}

/**
 * Sidebar/login logo: the «Z» mark + the product name. The name on screen is «Zaki Team»
 * (the owner's decision, 2026-12-06: `app.name`); the old «Zakai.io / Intelligent Systems» lock-up, with its English tagline,
 * is gone.
 */
export function Logo({ className }: { className?: string }) {
  return (
    <span className={cn("inline-flex items-center gap-2", className)}>
      <ZakiMark className="size-8 shrink-0" />
      <span className="flex min-w-0 flex-col leading-none">
        <span className="text-sm font-bold tracking-tight text-fg">{AR["app.name"]}</span>
      </span>
    </span>
  );
}
