import { mkdtempSync, rmSync, existsSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterAll, beforeEach, describe, expect, it } from "vitest";
import { abortChunked, appendChunked, CHUNKED_TTL_MS, ChunkedError, chunkedDir, finishChunked, MAX_OPEN, openChunked, PIECE_MAX_BYTES, statusChunked, sweepChunked } from "@/server/files/chunked";

/**
 * A file that comes in pieces (src/server/files/chunked.ts): what the server keeps, what it refuses and where it says to go back to. Real temp
 * files in a throw-away UPLOAD_DIR, no database.
 */
const dir = mkdtempSync(join(tmpdir(), "zk-chunked-"));
process.env.UPLOAD_DIR = dir;
afterAll(() => rmSync(dir, { recursive: true, force: true }));

const open = (over: Partial<Parameters<typeof openChunked>[0]> = {}) => openChunked({ userId: "u1", orgId: "o1", target: "library", name: "a.bin", size: 10, maxBytes: 100, ...over });
const bytes = (...n: number[]) => Uint8Array.from(n);
const fails = async (p: Promise<unknown>, kind: string) => {
  await expect(p).rejects.toBeInstanceOf(ChunkedError);
  await p.catch((e: ChunkedError) => expect(e.kind).toBe(kind));
};

beforeEach(async () => {
  rmSync(chunkedDir(), { recursive: true, force: true });
});

describe("opening", () => {
  it("gives an id nobody can guess and an empty partial", async () => {
    const { id, pieceBytes } = await open();
    expect(id).toMatch(/^[a-f0-9]{32}$/);
    expect(pieceBytes).toBe(PIECE_MAX_BYTES);
    expect(await statusChunked(id, "u1")).toEqual({ received: 0, size: 10, target: "library" });
  });

  it("refuses a nothing, a file over the ceiling and a ninth open one", async () => {
    await fails(open({ size: 0 }), "empty");
    await fails(open({ size: 101 }), "too_large");
    for (let i = 0; i < MAX_OPEN; i++) await open();
    await fails(open(), "too_many");
    await open({ userId: "u2" });
  });

  it("sweeps what is older than a day when a new one is opened", async () => {
    const old = await open({ now: 1000 });
    const fresh = await open({ now: 1000 + CHUNKED_TTL_MS + 5 });
    await fails(statusChunked(old.id, "u1"), "not_found");
    expect((await statusChunked(fresh.id, "u1")).received).toBe(0);
    expect(existsSync(join(chunkedDir(), `${old.id}.part`))).toBe(false);
    expect(await sweepChunked(1000 + CHUNKED_TTL_MS + 10)).toBe(0);
  });
});

describe("pieces", () => {
  it("are appended in order and finish into the file", async () => {
    const { id } = await open();
    expect(await appendChunked(id, "u1", 0, bytes(1, 2, 3, 4))).toEqual({ received: 4 });
    expect(await appendChunked(id, "u1", 4, bytes(5, 6, 7, 8, 9, 10))).toEqual({ received: 10 });
    const { received, meta } = await finishChunked(id, "u1");
    expect(received.size).toBe(10);
    expect(Array.from(received.prefix)).toEqual([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    expect(Array.from(readFileSync(received.path))).toEqual([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    expect(meta).toEqual({ target: "library", orgId: "o1", fields: {} });
    await received.cleanup();
    expect(existsSync(received.path)).toBe(false);
    await fails(statusChunked(id, "u1"), "not_found");
  });

  it("take a retry of a piece the server already has as done (a lost answer), and only the new tail of an overlap", async () => {
    const { id } = await open();
    await appendChunked(id, "u1", 0, bytes(1, 2, 3, 4));
    expect(await appendChunked(id, "u1", 0, bytes(1, 2, 3, 4))).toEqual({ received: 4 });
    expect(await appendChunked(id, "u1", 2, bytes(3, 4, 5, 6))).toEqual({ received: 6 });
    expect((await statusChunked(id, "u1")).received).toBe(6);
  });

  it("say where to go back to when one starts after what the server has", async () => {
    const { id } = await open();
    await appendChunked(id, "u1", 0, bytes(1, 2, 3));
    await expect(appendChunked(id, "u1", 5, bytes(9))).rejects.toMatchObject({ kind: "gap", received: 3 });
  });

  it("never pass the declared size, never come empty or over a piece's size", async () => {
    const { id } = await open({ size: 4 });
    await fails(appendChunked(id, "u1", 0, bytes(1, 2, 3, 4, 5)), "over");
    await fails(appendChunked(id, "u1", 0, new Uint8Array(0)), "bad_piece");
    await fails(appendChunked(id, "u1", -1, bytes(1)), "bad_piece");
    await fails(appendChunked(id, "u1", 0, new Uint8Array(PIECE_MAX_BYTES + 1)), "bad_piece");
    expect((await statusChunked(id, "u1")).received).toBe(0);
  });

  it("cannot be finished short", async () => {
    const { id } = await open();
    await appendChunked(id, "u1", 0, bytes(1, 2, 3));
    await expect(finishChunked(id, "u1")).rejects.toMatchObject({ kind: "incomplete", received: 3 });
  });
});

describe("whose it is", () => {
  it("is nobody else's to read, add to, finish or abort — and its existence is not told", async () => {
    const { id } = await open();
    await fails(statusChunked(id, "u2"), "not_found");
    await fails(appendChunked(id, "u2", 0, bytes(1)), "not_found");
    await fails(finishChunked(id, "u2"), "not_found");
    await fails(abortChunked(id, "u2"), "not_found");
    await abortChunked(id, "u1");
    await fails(statusChunked(id, "u1"), "not_found");
  });

  it("refuses an id that is not one of ours (no path walks)", async () => {
    await fails(statusChunked("../../etc/passwd", "u1"), "bad_id");
    await fails(abortChunked("..%2f..", "u1"), "bad_id");
  });
});
