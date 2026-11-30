/**
 * «الباب»: two small in-process gates for the writes that go through an app route (a move, a comment: `replayable` in
 * src/server/services/api-door.ts). Neither holds a database connection, which is the point: a first version took a Postgres advisory lock inside
 * an interactive transaction for the length of the call, and the app's route then needed ANOTHER connection from the same pool; nine concurrent
 * writes were enough to hold every connection while waiting for a second one (the whole app froze for 10 s and comments were written with a 500
 * and no record). So:
 *
 *   KeyedSerializer  the calls with the SAME `Idempotency-Key` run one after the other in this process: the second finds the first one's record.
 *   Gate             at most `limit` of these writes run at a time; the rest wait (at most `maxWaitMs`, then `GateBusyError`: nothing was started).
 *
 * State is in this process only, like the door's limiters (src/server/door/limits.ts): the app is one container. Pure (no database): tests/door-write-gate.test.ts.
 */

export class KeyedSerializer {
  private readonly tails = new Map<string, Promise<void>>();

  /** Runs `fn` after every earlier call with the same key has finished (whether it succeeded or threw). */
  async run<T>(key: string, fn: () => Promise<T>): Promise<T> {
    const before = this.tails.get(key) ?? Promise.resolve();
    let release!: () => void;
    const mine = new Promise<void>((resolve) => {
      release = resolve;
    });
    // `mine` only ever resolves, so a chain never rejects and never skips a link
    const tail = before.then(() => mine);
    this.tails.set(key, tail);
    await before;
    try {
      return await fn();
    } finally {
      release();
      if (this.tails.get(key) === tail) this.tails.delete(key);
    }
  }

  /** Keys with a call running or waiting (tests: it must be empty when everything is done). */
  get size(): number {
    return this.tails.size;
  }
}

export class GateBusyError extends Error {
  constructor() {
    super("door.busy");
    this.name = "GateBusyError";
  }
}

export class Gate {
  private active = 0;
  private readonly waiting: { grant: () => void; timer: ReturnType<typeof setTimeout> }[] = [];

  constructor(
    private readonly limit: number,
    private readonly maxWaitMs: number,
  ) {}

  /** Runs `fn` once a place is free; `GateBusyError` (and `fn` never started) when none was free within `maxWaitMs`. */
  async run<T>(fn: () => Promise<T>): Promise<T> {
    await this.enter();
    try {
      return await fn();
    } finally {
      this.leave();
    }
  }

  private enter(): Promise<void> {
    if (this.active < this.limit) {
      this.active++;
      return Promise.resolve();
    }
    return new Promise<void>((resolve, reject) => {
      const entry = {
        grant: () => resolve(),
        timer: setTimeout(() => {
          const at = this.waiting.indexOf(entry);
          if (at >= 0) this.waiting.splice(at, 1);
          reject(new GateBusyError());
        }, this.maxWaitMs),
      };
      this.waiting.push(entry);
    });
  }

  private leave(): void {
    const next = this.waiting.shift();
    if (next) {
      // the place passes straight to the next one in line: `active` does not change
      clearTimeout(next.timer);
      next.grant();
      return;
    }
    this.active--;
  }

  get running(): number {
    return this.active;
  }
  get queued(): number {
    return this.waiting.length;
  }
}

/**
 * The door's writes through an app route. 3 at a time: the app's own route takes up to two connections of the pool (a transaction, and a read on the
 * shared client inside it) and the pool is about 9 to 10, so three writes can never starve it, nor the people using the app meanwhile.
 * A write that waits longer than 15 s is answered 503 and was never started, so the sender may retry it freely.
 */
export const DOOR_WRITE_LIMITS = { concurrent: 3, maxWaitMs: 15_000 } as const;
export const appRouteWrites = new Gate(DOOR_WRITE_LIMITS.concurrent, DOOR_WRITE_LIMITS.maxWaitMs);
export const sameKeyWrites = new KeyedSerializer();
