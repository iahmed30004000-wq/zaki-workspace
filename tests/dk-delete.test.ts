import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { shrinkFrames } from "@/lib/chat/v2/desktop/use-delete-motion";

const read = (file: string) => readFileSync(path.resolve(__dirname, "..", file), "utf8").replace(/\r\n/g, "\n");

/** A message goes, on a computer (movement 24 of the reference). */
describe("the computer's delete", () => {
  it("draws the bubble in to 30 %, half its width toward its own side, and fades it", () => {
    expect(shrinkFrames(1)).toEqual([
      { transform: "translateX(0%) scale(1)", opacity: 1 },
      { transform: "translateX(50%) scale(0.3)", opacity: 0 },
    ]);
    expect(shrinkFrames(-1)[1]).toEqual({ transform: "translateX(-50%) scale(0.3)", opacity: 0 });
  });

  it("runs only where the phone's dust does not, and only where the computer may move", () => {
    expect(read("src/components/chat/v2/pane/message-viewport.tsx")).toContain("useDkDeleteMotion({ enabled: !tg, rootRef: logRef");
    expect(read("src/lib/chat/v2/desktop/use-delete-motion.ts")).toContain("dkMoves()");
  });
});
