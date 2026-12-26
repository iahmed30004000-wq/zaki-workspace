import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { PHONE_MAIN_IDS } from "@/lib/chat/v2/menu/phone-menu";
import { QUICK_PALETTE } from "@/lib/chat/v2/menu/quick-reactions";
import { SPOT_PAD_PX, SPOT_RADIUS_PX } from "@/lib/chat/v2/menu/spotlight";
import { TG_MOTION } from "@/lib/chat/v2/phone/motion";

/**
 * The phone app's message menu (flutter_app/lib/src/chat/ui/message_overlay.dart) is the site's phone overlay: the same numbers, the same seventh reaction, the same
 * six rows on top. A number or a list that drifts on one side fails here, so the two cannot quietly differ.
 */
const dart = readFileSync("flutter_app/lib/src/chat/ui/message_overlay.dart", "utf8");
const num = (name: string) => Number(new RegExp(`const (?:int|double) ${name} = ([0-9.]+);`).exec(dart)?.[1]);

describe("the phone app's message menu is the site's", () => {
  it("fades the dim in and grows the panels in the site's milliseconds", () => {
    expect(num("overlayDimMs")).toBe(TG_MOTION.messageDimMs);
    expect(num("overlayMenuMs")).toBe(TG_MOTION.messageMenuMs);
  });

  it("lights the pressed message with the site's padding and corner", () => {
    expect(num("spotPad")).toBe(SPOT_PAD_PX);
    expect(num("spotRadius")).toBe(SPOT_RADIUS_PX);
  });

  it("keeps the site's edges: 8 above and below, 6 from the side, 8 between the bar and the menu", () => {
    const site = readFileSync("src/lib/chat/v2/menu/phone-menu.ts", "utf8");
    for (const [name, value] of [["EDGE", num("_edge")], ["EDGE_X", num("_edgeX")], ["GAP", num("_gap")]] as const) {
      expect(Number(new RegExp(`const ${name} = ([0-9]+);`).exec(site)?.[1]), name).toBe(value);
    }
  });

  it("draws the site's sizes: the panel 224 (w-56), the rows 48 (min-h-12), the bar's buttons 38", () => {
    const overlay = readFileSync("src/components/chat/v2/menu/message-overlay.tsx", "utf8");
    expect(overlay).toContain("w-56");
    expect(overlay).toContain("max-md:min-h-12");
    expect(num("menuWidth")).toBe(224);
    expect(num("menuRowHeight")).toBe(48);
    expect(readFileSync("src/components/chat/v2/menu/reaction-bar.tsx", "utf8")).toContain("size-[38px]");
    expect(num("_barButton")).toBe(38);
  });

  it("finds the seventh reaction in the site's order: its own list first, then the palette", () => {
    const site = readFileSync("src/lib/chat/v2/menu/phone-menu.ts", "utf8");
    const seventh = [...(/const SEVENTH = \[([^\]]*)\]/.exec(site)?.[1] ?? "").matchAll(/"([^"]+)"/g)].map((m) => m[1]);
    expect(seventh.length).toBeGreaterThan(0);
    const expected = [...new Set([...seventh, ...QUICK_PALETTE])];
    const block = /overlaySeventhPool = <String>\[([\s\S]*?)\];/.exec(dart)?.[1] ?? "";
    const pool = [...block.matchAll(/'([^']+)'/g)].map((m) => m[1]);
    expect(pool).toEqual(expected);
  });

  it("opens with the site's six on top: رد · نسخ · تحويل · تثبيت · تعديل · حذف", () => {
    const order = ["reply", "copy", "forward", "pin", "edit", "delete"];
    expect([...PHONE_MAIN_IDS]).toEqual(order);
    // in the phone's code the six are built in that order (the words are the site's `tgmsg.menu.*`)
    const at = order.map((id) => dart.indexOf(`action: MessageAction.${id === "pin" ? "unpin" : id}`));
    expect(at.every((i) => i > 0)).toBe(true);
    const mainBlock = dart.slice(dart.indexOf("final main = <MenuEntry>["), dart.indexOf("final more = <MenuEntry>["));
    expect([...mainBlock.matchAll(/action: MessageAction\.(\w+)/g)].map((m) => m[1]).filter((id) => id !== "unpin")).toEqual(order);
  });
});
