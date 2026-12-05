"use client";

import React, { useEffect, useState } from "react";
import { useQueryClient } from "@tanstack/react-query";
import { Dialog, DialogBody, DialogContent, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { apiPut } from "@/lib/api-client";
import type { ChatRowDto } from "@/lib/chat/cache/types";
import { PINS_ORDER_SCOPE } from "@/lib/chat/order";
import type { ListShape, SavedOrders } from "@/lib/chat/list-folders";
import { ct } from "@/lib/chat/text";
import { ARRANGE_PINS_EVENT, pinnedInOrder } from "@/lib/chat/v2/pins-arrange";
import { CHAT_ORDERS_KEY } from "@/lib/chat/v2/use-orders";
import { ArrangeRows } from "./group-arrange";

/**
 * «ترتيب المثبّتات» — the person's pinned chats as a sortable list (the grip, or the keyboard), saved as the `pins` order the moment a drag ends. It opens from the
 * «ترتيب المثبّتات» item of a pinned row's menu (a window event, because that menu closes before anything can open).
 */
export function PinsArrangeHost({ rows, shape, orders }: { rows: readonly ChatRowDto[]; shape: ListShape; orders: SavedOrders }) {
  const [open, setOpen] = useState(false);
  const qc = useQueryClient();
  useEffect(() => {
    const show = () => setOpen(true);
    window.addEventListener(ARRANGE_PINS_EVENT, show);
    return () => window.removeEventListener(ARRANGE_PINS_EVENT, show);
  }, []);
  if (!open) return null;
  const entries = pinnedInOrder(rows, shape, orders).map((row) => ({ id: row.id, label: row.title, emoji: null }));
  return (
    <Dialog open onOpenChange={setOpen}>
      <DialogContent size="sm" data-pins-arrange="" aria-label={ct("chatps.arrange_pins")}>
        <DialogHeader>
          <DialogTitle>{ct("chatps.arrange_pins")}</DialogTitle>
        </DialogHeader>
        <DialogBody className="px-0">
          <ArrangeRows
            listId="pins"
            entries={entries}
            fallback="📌"
            onReorder={(ids) => void apiPut("/api/chat/order", { scope: PINS_ORDER_SCOPE, order: ids }).then(() => qc.invalidateQueries({ queryKey: CHAT_ORDERS_KEY }))}
          />
        </DialogBody>
      </DialogContent>
    </Dialog>
  );
}
