import { mkdtempSync, rmSync, existsSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterAll, beforeEach, describe, expect, it, vi } from "vitest";

/**
 * The piece-by-piece door (/api/uploads): open → pieces → finish ends in the SAME function as the one-shot door of its target, with the file as the
 * one-shot door would have received it. The person is faked; the files are real temp files.
 */
const dir = mkdtempSync(join(tmpdir(), "zk-uploads-routes-"));
process.env.UPLOAD_DIR = dir;
afterAll(() => rmSync(dir, { recursive: true, force: true }));

const who = vi.hoisted(() => ({ userId: "u1", role: "MEMBER" as string }));
vi.mock("@/server/policy/actor", () => ({ requireActor: async () => ({ userId: who.userId, orgId: "o1", role: who.role, isExternal: who.role === "GUEST" }) }));
const accepted = vi.hoisted(() => ({ chat: vi.fn(), library: vi.fn() }));
vi.mock("@/server/chat/upload-door", () => ({ acceptChatUpload: accepted.chat }));
vi.mock("@/server/files/library-door", () => ({ acceptLibraryUpload: accepted.library }));

import { POST as open } from "@/app/api/uploads/route";
import { DELETE, GET, PUT } from "@/app/api/uploads/[id]/route";
import { POST as finish } from "@/app/api/uploads/[id]/finish/route";
import { ValidationError } from "@/server/auth";

const json = (body: unknown) => new Request("http://x/api/uploads", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(body) });
const piece = (offset: number, ...b: number[]) => new Request("http://x/api/uploads/id", { method: "PUT", headers: { "x-upload-offset": String(offset), "content-length": String(b.length) }, body: Uint8Array.from(b) });
const ctx = (id: string) => ({ params: { id } });

beforeEach(() => {
  who.userId = "u1";
  who.role = "MEMBER";
  accepted.chat.mockReset().mockResolvedValue({ id: "att1" });
  accepted.library.mockReset().mockResolvedValue({ id: "file1" });
  rmSync(join(dir, ".chunked"), { recursive: true, force: true });
});

async function opened(body: Record<string, unknown> = { target: "chat", name: "v.mp4", size: 5, fields: { kind: "VIDEO" } }) {
  const res = await open(json(body));
  return { res, body: (await res.json()) as { id: string; pieceBytes: number } };
}

describe("a chat file in pieces", () => {
  it("opens, takes the pieces, and finishes through the one-shot door's own function with its fields", async () => {
    const { res, body } = await opened();
    expect(res.status).toBe(201);
    expect((await (await PUT(piece(0, 1, 2, 3), ctx(body.id))).json())).toEqual({ received: 3 });
    expect((await (await GET(new Request("http://x"), ctx(body.id))).json())).toEqual({ received: 3, size: 5, target: "chat" });
    expect((await (await PUT(piece(3, 4, 5), ctx(body.id))).json())).toEqual({ received: 5 });
    const done = await finish(new Request("http://x", { method: "POST" }), ctx(body.id));
    expect(done.status).toBe(201);
    expect(await done.json()).toEqual({ id: "att1" });
    const [, received, fields] = accepted.chat.mock.calls[0] as [unknown, { name: string; size: number; prefix: Uint8Array }, Record<string, string>];
    expect(received.name).toBe("v.mp4");
    expect(received.size).toBe(5);
    expect(Array.from(received.prefix)).toEqual([1, 2, 3, 4, 5]);
    expect(fields).toEqual({ kind: "VIDEO" });
    expect((await GET(new Request("http://x"), ctx(body.id))).status).toBe(404);
  });

  it("answers a piece that starts too far on with 409 and where to go back to; a finish too soon the same", async () => {
    const { body } = await opened();
    await PUT(piece(0, 1, 2), ctx(body.id));
    const gap = await PUT(piece(4, 9), ctx(body.id));
    expect(gap.status).toBe(409);
    expect(await gap.json()).toMatchObject({ error: "conflict", received: 2 });
    const early = await finish(new Request("http://x", { method: "POST" }), ctx(body.id));
    expect(early.status).toBe(409);
    expect(await early.json()).toMatchObject({ received: 2 });
    expect(accepted.chat).not.toHaveBeenCalled();
  });

  it("throws the partial away when the one-shot function refuses the file, and keeps it when the failure is not the file's", async () => {
    const a = await opened();
    await PUT(piece(0, 1, 2, 3, 4, 5), ctx(a.body.id));
    accepted.chat.mockRejectedValueOnce(new ValidationError([{ path: "kind", message: "chat.f.kind_required" }]));
    expect((await finish(new Request("http://x", { method: "POST" }), ctx(a.body.id))).status).toBe(422);
    expect((await GET(new Request("http://x"), ctx(a.body.id))).status).toBe(404);

    const b = await opened();
    await PUT(piece(0, 1, 2, 3, 4, 5), ctx(b.body.id));
    accepted.chat.mockRejectedValueOnce(new Error("database down"));
    expect((await finish(new Request("http://x", { method: "POST" }), ctx(b.body.id))).status).toBe(500);
    expect((await (await GET(new Request("http://x"), ctx(b.body.id))).json()).received).toBe(5);
    expect((await finish(new Request("http://x", { method: "POST" }), ctx(b.body.id))).status).toBe(201);
  });

  it("is the person's own: another person sees nothing, and cannot add, finish or abort", async () => {
    const { body } = await opened();
    who.userId = "u2";
    expect((await GET(new Request("http://x"), ctx(body.id))).status).toBe(404);
    expect((await PUT(piece(0, 1), ctx(body.id))).status).toBe(404);
    expect((await finish(new Request("http://x", { method: "POST" }), ctx(body.id))).status).toBe(404);
    expect((await DELETE(new Request("http://x", { method: "DELETE" }), ctx(body.id))).status).toBe(404);
    who.userId = "u1";
    expect((await DELETE(new Request("http://x", { method: "DELETE" }), ctx(body.id))).status).toBe(200);
    expect(existsSync(join(dir, ".chunked", `${body.id}.part`))).toBe(false);
  });
});

describe("the limits of the door", () => {
  it("refuses a file over its target's ceiling, a bad body and a piece that is not a number's offset", async () => {
    expect((await open(json({ target: "chat", name: "v.mp4", size: 101 * 1024 * 1024 }))).status).toBe(403);
    expect((await open(json({ target: "library", name: "a.pdf", size: 26 * 1024 * 1024 }))).status).toBe(403);
    expect((await open(json({ target: "nowhere", name: "a", size: 1 }))).status).toBe(422);
    const { body } = await opened();
    const bad = new Request("http://x", { method: "PUT", headers: { "x-upload-offset": "abc" }, body: Uint8Array.from([1]) });
    expect((await PUT(bad, ctx(body.id))).status).toBe(422);
  });

  it("is closed to a guest for the library, as the one-shot door is, and open to a guest for the chat", async () => {
    who.role = "GUEST";
    expect((await open(json({ target: "library", name: "a.pdf", size: 3 }))).status).toBe(403);
    expect((await open(json({ target: "chat", name: "a.png", size: 3, fields: { kind: "IMAGE" } }))).status).toBe(201);
  });

  it("sends a library file to the library function with the person and the file", async () => {
    const { body } = await opened({ target: "library", name: "r.pdf", size: 2 });
    await PUT(piece(0, 7, 8), ctx(body.id));
    expect((await finish(new Request("http://x", { method: "POST" }), ctx(body.id))).status).toBe(201);
    const [c, received] = accepted.library.mock.calls[0] as [{ orgId: string; userId: string }, { name: string; size: number }];
    expect(c).toMatchObject({ orgId: "o1", userId: "u1" });
    expect(received).toMatchObject({ name: "r.pdf", size: 2 });
  });
});

describe("what the routes refuse", () => {
  const raw = (headers: Record<string, string>, body: Uint8Array | null) => new Request("http://x/api/uploads/id", { method: "PUT", headers, body: body as unknown as BodyInit });

  it("a piece with no offset, a bad offset or no stated length is a bad piece", async () => {
    const { body } = await opened();
    expect((await PUT(raw({ "content-length": "1" }, Uint8Array.from([1])), ctx(body.id))).status).toBe(422);
    expect((await PUT(raw({ "x-upload-offset": "-1", "content-length": "1" }, Uint8Array.from([1])), ctx(body.id))).status).toBe(422);
    expect((await PUT(raw({ "x-upload-offset": "0" }, Uint8Array.from([1])), ctx(body.id))).status).toBe(422);
  });

  it("a field the door does not read is refused at the opening", async () => {
    expect((await open(json({ target: "chat", name: "v.mp4", size: 5, fields: { kind: "VIDEO", other: "1" } }))).status).toBe(422);
  });

  it("an upload opened in another company is not found at finish, and its partial is gone", async () => {
    const { body } = await opened();
    await PUT(piece(0, 1, 2, 3, 4, 5), ctx(body.id));
    const meta = join(dir, ".chunked", `${body.id}.json`);
    const { readFileSync, writeFileSync } = await import("node:fs");
    writeFileSync(meta, JSON.stringify({ ...JSON.parse(readFileSync(meta, "utf8")), orgId: "other" }));
    expect((await finish(new Request("http://x", { method: "POST" }), ctx(body.id))).status).toBe(404);
    expect(accepted.chat).not.toHaveBeenCalled();
    expect(existsSync(join(dir, ".chunked", `${body.id}.part`))).toBe(false);
  });

  it("two finishes at once make one file", async () => {
    const { body } = await opened();
    await PUT(piece(0, 1, 2, 3, 4, 5), ctx(body.id));
    const both = await Promise.all([finish(new Request("http://x", { method: "POST" }), ctx(body.id)), finish(new Request("http://x", { method: "POST" }), ctx(body.id))]);
    expect(both.map((r) => r.status).sort()).toEqual([201, 404]);
    expect(accepted.chat).toHaveBeenCalledTimes(1);
  });
});
