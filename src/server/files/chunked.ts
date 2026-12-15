import { randomBytes } from "node:crypto";
import { promises as fs } from "node:fs";
import { join } from "node:path";
import type { ReceivedUpload } from "./upload-stream";

/**
 * A file that comes in PIECES, so a lost line repeats only the piece that was on its way (the owner's order of 15/12: «الرفع اللي بيكمّل»).
 * The site's one-shot multipart (`POST /api/chat/uploads`, `POST /api/files`) is untouched; this is a second way in that ENDS in the same code:
 * `finish` hands the assembled file to the same function the one-shot door calls, so every rule of the one-shot door (sniffing, ceilings, quota,
 * rank, Drive first) holds the same.
 *
 * Open → `PUT` the pieces in order (each says where it starts; a piece the server already has is taken as done) → finish. The partial file is
 * a temp file next to the other uploads (`UPLOAD_DIR/.chunked`) with a small JSON beside it: no table, no migration. It is bound to the person who
 * opened it; nobody else can add to it, read it or finish it. An unfinished one is swept after a day, and a person holds at most `MAX_OPEN`.
 *
 * ⚠️ The pieces are not sniffed until `finish` (the bytes decide the kind there, as in the one-shot door). 🔧 The declared total is a ceiling: more
 * bytes than declared are refused, and a finish with fewer is refused.
 */
export const MAX_OPEN = 8;
export const PIECE_MAX_BYTES = 4 * 1024 * 1024;
export const CHUNKED_TTL_MS = 24 * 60 * 60 * 1000;
/** Open uploads all together on this server: a ceiling next to the per-person one, so many people cannot fill the disk by each holding eight. */
export const MAX_OPEN_ALL = 200;

/**
 * One at a time per key, in this process (the site runs as one process): two pieces of one upload, a piece and a finish, or two opens of one person
 * never interleave their read-then-write. A lock that is not held is forgotten, so the map does not grow.
 */
const tails = new Map<string, Promise<unknown>>();
export async function withChunkedLock<T>(key: string, fn: () => Promise<T>): Promise<T> {
  const before = tails.get(key) ?? Promise.resolve();
  const run = before.then(fn, fn);
  const tail = run.catch(() => undefined);
  tails.set(key, tail);
  try {
    return await run;
  } finally {
    if (tails.get(key) === tail) tails.delete(key);
  }
}

export type ChunkedTarget = "chat" | "library";

export type ChunkedFailure = "bad_id" | "not_found" | "too_many" | "too_large" | "empty" | "gap" | "over" | "incomplete" | "bad_piece";

export class ChunkedError extends Error {
  constructor(
    readonly kind: ChunkedFailure,
    /** For a gap: where the server is (the next byte it wants). */
    readonly received?: number,
  ) {
    super(kind);
  }
}

interface Meta {
  userId: string;
  orgId: string;
  target: ChunkedTarget;
  name: string;
  size: number;
  fields: Record<string, string>;
  createdAt: number;
}

export function chunkedDir(): string {
  return join(process.env.UPLOAD_DIR || join(process.cwd(), ".data", "uploads"), ".chunked");
}

const ID = /^[a-f0-9]{32}$/;
const partPath = (id: string) => join(chunkedDir(), `${id}.part`);
const metaPath = (id: string) => join(chunkedDir(), `${id}.json`);

async function readMeta(id: string, userId: string): Promise<Meta> {
  if (!ID.test(id)) throw new ChunkedError("bad_id");
  let meta: Meta;
  try {
    meta = JSON.parse(await fs.readFile(metaPath(id), "utf8")) as Meta;
  } catch {
    throw new ChunkedError("not_found");
  }
  // somebody else's upload is «not found», never «forbidden»: its existence is not told
  if (meta.userId !== userId) throw new ChunkedError("not_found");
  return meta;
}

async function sizeOf(id: string): Promise<number> {
  try {
    return (await fs.stat(partPath(id))).size;
  } catch {
    return 0;
  }
}

/** Remove what is older than a day since its last piece (and the half-made ones, with no meta or no part). Run when a new upload is opened. */
export async function sweepChunked(now = Date.now()): Promise<number> {
  let names: string[];
  try {
    names = await fs.readdir(chunkedDir());
  } catch {
    return 0;
  }
  const ids = new Set<string>();
  for (const name of names) {
    const m = /^([a-f0-9]{32})\.(json|part)$/.exec(name);
    if (m?.[1]) ids.add(m[1]);
  }
  let removed = 0;
  for (const id of ids) {
    try {
      let last: number;
      try {
        last = (await fs.stat(partPath(id))).mtimeMs;
      } catch {
        last = 0; // a meta with no part, or the other way round: half-made
      }
      let created = 0;
      try {
        created = (JSON.parse(await fs.readFile(metaPath(id), "utf8")) as Meta).createdAt;
      } catch {
        created = 0;
      }
      if (now - Math.max(last, created) > CHUNKED_TTL_MS || created === 0 || last === 0) {
        // a very new half-made pair may be an open in the middle of its two writes: leave what is under a minute old
        if (created === 0 || last === 0) {
          const young = await fs.stat(partPath(id)).catch(() => fs.stat(metaPath(id)).catch(() => null));
          if (young && now - young.mtimeMs < 60_000) continue;
        }
        await abortChunked(id, null);
        removed += 1;
      }
    } catch {
      /* one broken entry never stops the others */
    }
  }
  return removed;
}

/** How many uploads are open: this person's and all together (one listing, one small read each of the files that are not this person's is not needed: the owner is in the meta). */
async function openCounts(userId: string): Promise<{ mine: number; all: number }> {
  let names: string[];
  try {
    names = await fs.readdir(chunkedDir());
  } catch {
    return { mine: 0, all: 0 };
  }
  let mine = 0;
  let all = 0;
  for (const name of names) {
    if (!/^[a-f0-9]{32}\.json$/.test(name)) continue;
    all += 1;
    try {
      if ((JSON.parse(await fs.readFile(join(chunkedDir(), name), "utf8")) as Meta).userId === userId) mine += 1;
    } catch {
      /* a half-made one is the sweep's */
    }
  }
  return { mine, all };
}

export async function openChunked(input: { userId: string; orgId: string; target: ChunkedTarget; name: string; size: number; fields?: Record<string, string>; maxBytes: number; now?: number }): Promise<{ id: string; pieceBytes: number }> {
  if (!Number.isInteger(input.size) || input.size <= 0) throw new ChunkedError("empty");
  if (input.size > input.maxBytes) throw new ChunkedError("too_large");
  await fs.mkdir(chunkedDir(), { recursive: true });
  // the count and the creation are one step per person: parallel opens cannot all pass the ceiling
  return withChunkedLock(`open:${input.userId}`, async () => {
    await sweepChunked(input.now);
    const { mine, all } = await openCounts(input.userId);
    if (mine >= MAX_OPEN || all >= MAX_OPEN_ALL) throw new ChunkedError("too_many");
    const id = randomBytes(16).toString("hex");
    const meta: Meta = { userId: input.userId, orgId: input.orgId, target: input.target, name: input.name, size: input.size, fields: input.fields ?? {}, createdAt: input.now ?? Date.now() };
    try {
      await fs.writeFile(partPath(id), new Uint8Array(0), { flag: "wx" });
      await fs.writeFile(metaPath(id), JSON.stringify(meta), { flag: "wx" });
    } catch (err) {
      await abortChunked(id, null);
      throw err;
    }
    return { id, pieceBytes: PIECE_MAX_BYTES };
  });
}

/** Where the upload stands — the phone asks it after a break and goes on from `received`. */
export async function statusChunked(id: string, userId: string): Promise<{ received: number; size: number; target: ChunkedTarget }> {
  const meta = await readMeta(id, userId);
  return { received: await sizeOf(id), size: meta.size, target: meta.target };
}

/**
 * Add one piece that starts at `offset`. Exactly the next bytes are appended; a piece that lies wholly inside what the server has is taken as
 * done (a retry after a lost answer); a piece that starts after what the server has is a gap (the answer says where to go back to); a piece that
 * would pass the declared size is refused.
 */
export async function appendChunked(id: string, userId: string, offset: number, bytes: Uint8Array): Promise<{ received: number }> {
  if (!ID.test(id)) throw new ChunkedError("bad_id");
  return withChunkedLock(id, async () => {
    const meta = await readMeta(id, userId);
    if (!Number.isInteger(offset) || offset < 0 || bytes.length === 0 || bytes.length > PIECE_MAX_BYTES) throw new ChunkedError("bad_piece");
    // opened for writing WITHOUT creating: an upload thrown away a moment ago is not brought back as a part with no meta
    let handle;
    try {
      handle = await fs.open(partPath(id), "r+");
    } catch {
      throw new ChunkedError("not_found");
    }
    try {
      const have = (await handle.stat()).size;
      if (offset > have) throw new ChunkedError("gap", have);
      if (offset + bytes.length <= have) return { received: have };
      let piece = bytes;
      if (offset < have) {
        // a piece that overlaps what is there: only its new tail is added (the same bytes the client sent before)
        piece = bytes.subarray(have - offset);
      }
      if (have + piece.length > meta.size) throw new ChunkedError("over", have);
      await handle.write(piece, 0, piece.length, have);
      return { received: have + piece.length };
    } finally {
      await handle.close();
    }
  });
}

/** The assembled file as the one-shot door's `ReceivedUpload` (its `cleanup` removes the partial and its meta), after the size is checked. */
export async function finishChunked(id: string, userId: string): Promise<{ received: ReceivedUpload; meta: { target: ChunkedTarget; orgId: string; fields: Record<string, string> } }> {
  const meta = await readMeta(id, userId);
  const have = await sizeOf(id);
  if (have !== meta.size) throw new ChunkedError("incomplete", have);
  const handle = await fs.open(partPath(id), "r");
  let prefix: Uint8Array;
  try {
    const buf = new Uint8Array(Math.min(64 * 1024, have));
    const { bytesRead } = await handle.read(buf, 0, buf.length, 0);
    prefix = buf.subarray(0, bytesRead);
  } finally {
    await handle.close();
  }
  return {
    received: { path: partPath(id), name: meta.name, size: have, prefix, cleanup: () => abortChunked(id, null) },
    meta: { target: meta.target, orgId: meta.orgId, fields: meta.fields },
  };
}

/** Throw the partial away. `userId` null is the system's own (the sweep, a finished upload's cleanup); a person can only abort their own. */
export async function abortChunked(id: string, userId: string | null): Promise<void> {
  if (!ID.test(id)) throw new ChunkedError("bad_id");
  if (userId !== null) await readMeta(id, userId);
  await fs.rm(partPath(id), { force: true }).catch(() => undefined);
  await fs.rm(metaPath(id), { force: true }).catch(() => undefined);
}
