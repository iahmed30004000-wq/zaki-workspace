import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { ZAKI_EMOJIS } from "@/lib/chat/zaki-emoji";

/** The phone app lists Zaki's stickers by id (flutter_app/lib/src/chat/emoji_data.dart): the list must be the site's own, in the same order. */
describe("the Zaki stickers of the phone app", () => {
  it("are the site's, in the same order", () => {
    const dart = readFileSync("flutter_app/lib/src/chat/emoji_data.dart", "utf8");
    const block = /zakiMoodIds = <String>\[([\s\S]*?)\];/.exec(dart)?.[1] ?? "";
    const ids = [...block.matchAll(/'([a-z_]+)'/g)].map((m) => m[1]);
    expect(ids).toEqual(ZAKI_EMOJIS.map((e) => e.id));
  });
});
