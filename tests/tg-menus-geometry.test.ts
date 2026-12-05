import { describe, expect, it } from "vitest";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { placeOverlay } from "@/lib/chat/v2/menu/phone-menu";

/** Phone sizes of the message menu, the delete dialog and the toast, from the owner's Telegram spec (G3 M-08/09/12/28, S-26/30/35). */
const SRC = (p: string) => readFileSync(join(__dirname, "..", "src", ...p.split("/")), "utf8").replace(/\r\n/g, "\n");

describe("the message menu", () => {
  const overlay = SRC("components/chat/v2/menu/message-overlay.tsx");
  it("rows are 48 high and the box has 8 of padding and a 12 corner on a phone, and the desktop keeps its own", () => {
    expect(overlay).toContain("min-h-11 max-md:min-h-12");
    expect(overlay).toContain("max-md:rounded-xl max-md:py-2");
    expect(overlay).toContain("rounded-2xl bg-surface-1 py-1");
  });
  it("keeps 6 from the screen's edge", () => {
    const placed = placeOverlay({ anchor: { top: 300, left: 0, width: 100, height: 40 }, viewport: { width: 400, height: 800 }, bar: { width: 282, height: 48 }, menu: { width: 224, height: 200 }, align: "left", tap: null });
    expect(placed.menu.left).toBe(6);
  });
});

describe("the delete dialog", () => {
  const confirm = SRC("components/chat/v2/menu/tg-confirm.tsx");
  it("is 356 wide on a phone and 360 on a desktop, the title is 20 and the buttons 40 high", () => {
    expect(confirm).toContain("max-w-[356px]");
    expect(confirm).toContain("md:max-w-[360px]");
    expect(confirm).toContain('className="text-xl font-bold"');
    expect(confirm).toMatch(/TEXT_BUTTON = "[^"]*min-h-10/);
  });
});

describe("the toast", () => {
  const toast = SRC("components/ui/toast.tsx");
  it("is at least 48 high with a 16 corner, and only the newest one shows on a phone", () => {
    expect(toast).toContain("min-h-12 items-center gap-2 rounded-2xl");
    expect(toast).toContain("superseded={i < items.length - 1}");
    expect(toast).toContain('superseded && "max-md:hidden"');
  });
});
