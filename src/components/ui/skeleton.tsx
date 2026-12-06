import * as React from "react";
import { cn } from "@/lib/utils";

/**
 * A4 — the SPACE a placeholder used to fill, drawn as nothing. It used to be a grey block that pulsed while content loaded; the owner asked for no
 * moving grey rectangles anywhere: a screen with something to show shows it (the device's cache), and one with nothing shows a small fixed spinner
 * (`LoadingSpot`). The block stays only so the loading frame keeps the page's measures (nothing jumps when the page arrives): it takes its size and
 * paints nothing (`invisible`), and it never moves. Hidden from screen readers; the caller sets the size, e.g. `h-24 w-full rounded-xl`.
 * No hooks and no provider, so server components can use it too.
 */
export function Skeleton({ className, ...props }: React.HTMLAttributes<HTMLDivElement>): React.JSX.Element {
  return <div aria-hidden="true" data-skeleton="" className={cn("invisible rounded-lg", className)} {...props} />;
}
