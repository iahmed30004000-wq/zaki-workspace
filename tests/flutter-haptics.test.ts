import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { REPLY_COMMIT_PX, REPLY_MAX_PX, replyPullOf } from "@/lib/chat/v2/phone/swipe-reply";
import { TG_MOTION } from "@/lib/chat/v2/phone/motion";

/** The phone app's swipe to reply (flutter_app/lib/src/chat/ui/swipe_reply.dart) is the site's: the same trigger, the same furthest pull, the same resistance, the same settle. */
const dart = readFileSync("flutter_app/lib/src/chat/ui/swipe_reply.dart", "utf8");
const num = (name: string) => Number(new RegExp(`const double ${name} = ([0-9.]+);`).exec(dart)?.[1]);

describe("the phone app's swipe to reply is the site's", () => {
  it("arms at the site's trigger and never follows the finger further than the site's maximum", () => {
    expect(num("replyCommitPx")).toBe(REPLY_COMMIT_PX);
    expect(num("replyMaxPx")).toBe(REPLY_MAX_PX);
  });

  it("follows with the site's resistance past the trigger", () => {
    const site = readFileSync("src/lib/chat/v2/phone/swipe-reply.ts", "utf8");
    expect(Number(/const RESISTANCE = ([0-9.]+);/.exec(site)?.[1])).toBe(num("replyResistance"));
    // the same curve at a few points
    for (const inward of [10, 64, 100, 400]) expect(replyPullOf(inward)).toBeCloseTo(Math.min(inward <= 64 ? inward : 64 + (inward - 64) * num("replyResistance"), 96), 9);
  });

  it("settles back in the site's bar-slide time", () => {
    expect(dart).toContain(`Duration(milliseconds: ${TG_MOTION.barSlideMs})`);
  });

  it("buzzes at the trigger, on a long press and on a reaction, through the one helper", () => {
    expect(dart).toContain("Haptics.tick()");
    const screen = readFileSync("flutter_app/lib/src/chat/ui/conversation_screen.dart", "utf8");
    expect((screen.match(/Haptics\.tick\(\)/g) ?? []).length).toBeGreaterThanOrEqual(2);
    expect(readFileSync("src/components/chat/v2/message-bubble.tsx", "utf8")).toContain("hapticTick()");
  });
});
