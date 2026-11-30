import { describe, expect, it } from "vitest";
import { DOOR_WRITE_LIMITS, Gate, GateBusyError, KeyedSerializer } from "../src/server/door/write-gate";

/**
 * The two in-process gates of the door's writes through an app route (src/server/door/write-gate.ts). No database here: what they promise is
 * about ORDER and COUNT, and the failure they replaced (a lock transaction holding a pooled connection, nine concurrent writes freezing the whole
 * app) is pinned against a real PostgreSQL in tests/db/api-door-work.test.ts.
 */
const tick = (ms = 5) => new Promise<void>((resolve) => setTimeout(resolve, ms));

describe("KeyedSerializer: the same key runs one after the other", () => {
  it("never overlaps two calls of one key, and keeps their order", async () => {
    const gate = new KeyedSerializer();
    const seen: string[] = [];
    let inside = 0;
    let overlapped = false;
    const call = (name: string, ms: number) =>
      gate.run("k", async () => {
        inside++;
        if (inside > 1) overlapped = true;
        seen.push(`start ${name}`);
        await tick(ms);
        seen.push(`end ${name}`);
        inside--;
        return name;
      });
    const out = await Promise.all([call("a", 20), call("b", 1), call("c", 1)]);
    expect(out).toEqual(["a", "b", "c"]);
    expect(overlapped).toBe(false);
    expect(seen).toEqual(["start a", "end a", "start b", "end b", "start c", "end c"]);
    expect(gate.size).toBe(0);
  });

  it("lets different keys run at the same time", async () => {
    const gate = new KeyedSerializer();
    let inside = 0;
    let most = 0;
    const call = (key: string) =>
      gate.run(key, async () => {
        inside++;
        most = Math.max(most, inside);
        await tick(15);
        inside--;
      });
    await Promise.all(["a", "b", "c", "d"].map(call));
    expect(most).toBe(4);
    expect(gate.size).toBe(0);
  });

  it("a call that throws does not stop the ones behind it, and gives its error to its own caller only", async () => {
    const gate = new KeyedSerializer();
    const first = gate.run("k", async () => {
      await tick(5);
      throw new Error("boom");
    });
    const second = gate.run("k", async () => "ok");
    await expect(first).rejects.toThrow("boom");
    await expect(second).resolves.toBe("ok");
    expect(gate.size).toBe(0);
  });
});

describe("Gate: at most `limit` run at a time, the rest wait their turn", () => {
  it("never runs more than the limit, and runs every call", async () => {
    const gate = new Gate(3, 1_000);
    let inside = 0;
    let most = 0;
    const done: number[] = [];
    await Promise.all(
      Array.from({ length: 20 }, (_, i) =>
        gate.run(async () => {
          inside++;
          most = Math.max(most, inside);
          await tick(3);
          inside--;
          done.push(i);
        }),
      ),
    );
    expect(most).toBe(3);
    expect(done).toHaveLength(20);
    expect(gate.running).toBe(0);
    expect(gate.queued).toBe(0);
  });

  it("hands a place to the next in line in the order they came", async () => {
    const gate = new Gate(1, 1_000);
    const order: number[] = [];
    await Promise.all([0, 1, 2, 3].map((i) => gate.run(async () => { await tick(2); order.push(i); })));
    expect(order).toEqual([0, 1, 2, 3]);
  });

  it("gives a place back when a call throws", async () => {
    const gate = new Gate(1, 1_000);
    await expect(gate.run(async () => { throw new Error("boom"); })).rejects.toThrow("boom");
    await expect(gate.run(async () => "after")).resolves.toBe("after");
    expect(gate.running).toBe(0);
  });

  it("a call that waits longer than the limit is refused with GateBusyError and its function never starts", async () => {
    const gate = new Gate(1, 30);
    let started = 0;
    const holder = gate.run(async () => { started++; await tick(120); });
    await tick(2);
    await expect(gate.run(async () => { started++; })).rejects.toBeInstanceOf(GateBusyError);
    expect(gate.queued).toBe(0);
    await holder;
    expect(started).toBe(1);
    // the place is free again afterwards
    await expect(gate.run(async () => "free")).resolves.toBe("free");
    expect(gate.running).toBe(0);
  });
});

describe("the door's limits", () => {
  it("three writes at a time, well under the pool of about nine to ten connections, and a wait of at most 15 s", () => {
    expect(DOOR_WRITE_LIMITS).toEqual({ concurrent: 3, maxWaitMs: 15_000 });
  });
});
