import { describe, expect, it, vi } from "vitest";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { attachRowSwipe, commitsAction, FULL_SWIPE_SHARE, ROW_ACTION_PX, type RowSwipeBox, type RowSwipeEnv } from "@/lib/chat/v2/phone/row-swipe";

/** Android: a row swiped past 0.45 of its width runs the main action (archive); a short swipe still opens the three buttons (G1 L-33, G4 GE-22/23). */
class FakeBox extends EventTarget {
  setPointerCapture() {}
  releasePointerCapture() {}
  fire(type: string, fields: Partial<{ clientX: number; clientY: number; timeStamp: number }> = {}) {
    const event = new Event(type);
    for (const [key, value] of Object.entries({ pointerId: 1, pointerType: "touch", isPrimary: true, clientX: 300, clientY: 300, timeStamp: 0, ...fields })) Object.defineProperty(event, key, { value });
    this.dispatchEvent(event);
  }
}
const WIDTH = 400;

function rig(withCommit: boolean) {
  const box = new FakeBox();
  const offsets: number[] = [];
  const onCommit = vi.fn();
  const env: RowSwipeEnv = {
    rtl: () => true,
    width: () => WIDTH,
    reveal: () => ROW_ACTION_PX * 3,
    enabled: () => true,
    onOffset: (px) => void offsets.push(px),
    onOpenChange: () => {},
    ...(withCommit ? { onCommit } : {}),
  };
  attachRowSwipe(box as unknown as RowSwipeBox, env);
  return { box, offsets, onCommit };
}
const pull = (r: ReturnType<typeof rig>, dx: number) => {
  r.box.fire("pointerdown", { clientX: 100 });
  r.box.fire("pointermove", { clientX: 100 + dx / 2, timeStamp: 100 });
  r.box.fire("pointermove", { clientX: 100 + dx, timeStamp: 2000 });
  r.box.fire("pointerup", { clientX: 100 + dx, timeStamp: 2000 });
};

describe("a swipe that goes all the way", () => {
  it("the share is 0.45 of the row", () => {
    expect(FULL_SWIPE_SHARE).toBe(0.45);
    expect(commitsAction(0.45 * WIDTH - 1, WIDTH)).toBe(false);
    expect(commitsAction(0.45 * WIDTH, WIDTH)).toBe(true);
  });
  it("follows the finger past the buttons and runs the main action on release", () => {
    const r = rig(true);
    pull(r, 250);
    expect(Math.max(...r.offsets)).toBeGreaterThan(ROW_ACTION_PX * 3);
    expect(r.onCommit).toHaveBeenCalledTimes(1);
    expect(r.offsets.at(-1)).toBe(0);
  });
  it("a shorter pull still opens the buttons and runs nothing", () => {
    const r = rig(true);
    pull(r, 150);
    expect(r.onCommit).not.toHaveBeenCalled();
    expect(r.offsets.at(-1)).toBe(ROW_ACTION_PX * 3);
  });
  it("without a commit the row never goes further than its buttons (the old behaviour)", () => {
    const r = rig(false);
    pull(r, 300);
    expect(Math.max(...r.offsets)).toBe(ROW_ACTION_PX * 3);
  });
  it("the row hands the last button, archive, to the swipe, and the strip grows with the finger", () => {
    const src = readFileSync(join(__dirname, "..", "src", "components/chat/v2/list/chat-row.tsx"), "utf8");
    expect(src).toContain("const main = actions[actions.length - 1]");
    expect(src).toContain("onCommit: () => live.current.run()");
    expect(src).toContain("Math.max(live.current.reveal, px)");
    expect(src).toContain('at === actions.length - 1 && "grow"');
  });
});
