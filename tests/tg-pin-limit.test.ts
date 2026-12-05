import { describe, expect, it } from "vitest";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { PINS_MAX } from "@/server/chat/read-state";

/** Telegram's ordinary account pins 5 chats (the owner, 2026-12-05; G1 P-01). */
describe("the pin limit", () => {
  it("is 5, and the message that refuses the sixth says 5", () => {
    expect(PINS_MAX).toBe(5);
    const ar = JSON.parse(readFileSync(join(__dirname, "..", "src", "lib", "i18n", "ar.chat-features.json"), "utf8")) as Record<string, string>;
    expect(ar["chatps.pins_full"]).toContain(`${PINS_MAX} محادثات`);
    expect(ar["chatps.pins_full"]).not.toContain("10");
    const features = JSON.parse(readFileSync(join(__dirname, "..", "src", "lib", "i18n", "ar.features.json"), "utf8")) as Record<string, string>;
    expect(features["features.chatPersonalState.hint"]).toContain("لحد 5 محادثات");
  });
});
