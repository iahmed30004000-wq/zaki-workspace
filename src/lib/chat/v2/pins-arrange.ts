import { orderedRows, type ListShape, type SavedOrders } from "@/lib/chat/list-folders";
import type { ChatRowDto } from "@/lib/chat/cache/types";

/**
 * «ترتيب المثبّتات»: the person's own pins in the order the list shows them (the `pins` list of `UserChatOrder`, the newest pin on top), so a drag can change it.
 * The server already keeps and applies that order (`PUT /api/chat/order` with the scope `pins`); this is the screen's part. Pure.
 */
export const ARRANGE_PINS_EVENT = "zk:arrange-pins";

/** Asks the list to open the arrangement (the menu that is closing cannot host a dialog of its own). */
export function askArrangePins(): void {
  if (typeof window !== "undefined") window.dispatchEvent(new CustomEvent(ARRANGE_PINS_EVENT));
}

export function pinnedInOrder(rows: readonly ChatRowDto[], shape: ListShape, orders: SavedOrders): ChatRowDto[] {
  return orderedRows(rows, shape, orders).filter((row) => row.pinnedByMe && row.kind !== "SPACE");
}
