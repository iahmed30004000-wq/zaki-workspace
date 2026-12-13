import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { CHAT_REACTIONS } from "@/lib/chat-reactions";

/** The phone app's quick reactions (flutter_app/lib/src/chat/ui/message_sheet.dart) are the site's own six, in the same order. */
describe("the quick reactions of the phone app", () => {
  it("are the site's, in the same order", () => {
    const dart = readFileSync("flutter_app/lib/src/chat/ui/message_sheet.dart", "utf8");
    const block = /quickReactions = <String>\[([\s\S]*?)\];/.exec(dart)?.[1] ?? "";
    const emoji = [...block.matchAll(/'([^']+)'/g)].map((m) => m[1]);
    expect(emoji).toEqual([...CHAT_REACTIONS]);
  });
});
