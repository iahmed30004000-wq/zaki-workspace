"use client";

import React from "react";
import { Button } from "@/components/ui/button";
import { ct } from "@/lib/chat/text";
import { LoadingSpot } from "@/components/ui/loading-spot";
import type { ListFolderKey } from "@/lib/chat/list-folders";

/** C2.2 — what the list says when it has no rows to draw: loading, a failed load, or an empty folder (never an empty list for one that has not arrived). */

export function ListSkeleton({ tall }: { tall: boolean }) {
  // A4: no grey rows that pulse: one small spinner in the middle of the column (a list with the device's cache never gets here)
  return <LoadingSpot label={ct("chath.loading")} data-chat-loading="" data-tall={tall ? "" : undefined} className="overflow-hidden" />;
}

export function ListError({ onRetry }: { onRetry: () => void }) {
  return (
    <div role="alert" className="m-3 rounded-xl border border-warn/40 bg-warn/10 p-3 text-sm">
      {ct("chath.load_failed")}{" "}
      <button type="button" onClick={onRetry} className="min-h-11 underline">
        {ct("chath.retry")}
      </button>
    </div>
  );
}

export function ListEmpty({
  folder,
  query,
  onCreateSpace,
}: {
  /** a built-in folder, or `custom` for one of the person's own (C3a.2) */
  folder: ListFolderKey | "custom";
  /** the words typed in the search field (empty: none) */
  query: string;
  /** shown only where the person may open a space and has none at all */
  onCreateSpace?: () => void;
}) {
  if (query) {
    return (
      <p role="status" className="px-4 py-6 text-center text-sm text-fg-muted">
        {ct("chatui.empty.search", { query })}
      </p>
    );
  }
  if (folder === "all") {
    return (
      <div className="px-4 py-6 text-center text-sm text-fg-muted">
        <p role="status">{ct("chath.no_spaces")}</p>
        {onCreateSpace ? (
          <Button type="button" onClick={onCreateSpace} className="mt-3">
            {ct("chath.new_space")}
          </Button>
        ) : null}
      </div>
    );
  }
  return (
    <p role="status" className="px-4 py-6 text-center text-sm text-fg-muted">
      {ct(`chatui.empty.${folder}`)}
    </p>
  );
}
