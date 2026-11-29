import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { DK_STRIP_PX, lastTopicKey, readLastTopic, topicToReopen, writeLastTopic } from "@/lib/chat/v2/desktop/topics-panel";
import { DK_MOTION } from "@/lib/chat/v2/desktop/motion.desktop";

const css = readFileSync(path.resolve(__dirname, "..", "src/app/desktop.css"), "utf8").replace(/\r\n/g, "\n");

/** A space's topics on a computer (the reference «تفكيك تيليجرام ويب», 5.5 and movement 6). */
describe("the computer's topics panel", () => {
  const box = () => {
    const held = new Map<string, string>();
    return { getItem: (key: string) => held.get(key) ?? null, setItem: (key: string, value: string) => void held.set(key, value) };
  };

  it("remembers the last topic of each space for each person, on this device", () => {
    const mine = box();
    expect(readLastTopic("u1", "s1", mine)).toBeNull();
    writeLastTopic("u1", "s1", "t9", mine);
    expect(readLastTopic("u1", "s1", mine)).toBe("t9");
    expect(readLastTopic("u2", "s1", mine)).toBeNull();
    expect(lastTopicKey("u1", "s1")).toBe("zk-dk-last-topic:u1:s1");
  });

  it("opens it only while it is still a topic the person reads and did not put away", () => {
    const rows = [{ id: "a" }, { id: "b", archived: true }, { id: "c", archivedByMe: true }];
    expect(topicToReopen("a", rows)).toBe("a");
    expect(["b", "c", "gone", null].map((id) => topicToReopen(id, rows))).toEqual([null, null, null, null]);
  });

  it("leaves a strip of pictures beside it and moves as the reference says", () => {
    expect(css).toContain(`inset-inline-start: ${DK_STRIP_PX}px;`);
    expect(css).toContain(`animation: dk-topics-in ${DK_MOTION.topicsPanel.ms}ms`);
    expect(css).toContain(`transform: translateX(4px) scale(${DK_MOTION.topicsPanel.stripAvatarScale});`);
    expect(css).toContain(`transform: translateX(-${DK_MOTION.topicsPanel.textShiftPct}%);`);
  });
});
