import * as React from "react";
import { Spinner } from "@/components/ui/spinner";
import { cn } from "@/lib/utils";

/**
 * A4 — what a screen shows while it has nothing of its own to show yet: ONE small spinner, in the same place every time (the middle of the
 * space it will fill), never grey rectangles that pulse in the shape of the page. A screen that HAS something (the device's cache, the last
 * answer) shows that instead and never reaches this.
 *
 * It is a polite status that says «جارٍ التحميل…» to a screen reader; the ring itself is decoration. No hooks, no provider: server components
 * (the `loading.tsx` files) draw it too. The caller passes the words (`t("common.loading")` / `ct(...)`), so no sentence is written here.
 */
export function LoadingSpot({ label, className, ...rest }: { label: string; className?: string } & Omit<React.HTMLAttributes<HTMLDivElement>, "children" | "role">): React.JSX.Element {
  return (
    <div data-loading-spot="" role="status" aria-label={label} aria-live="polite" aria-busy="true" className={cn("flex min-h-32 w-full flex-1 items-center justify-center py-8", className)} {...rest}>
      <Spinner size="md" />
      <span className="sr-only">{label}</span>
    </div>
  );
}
