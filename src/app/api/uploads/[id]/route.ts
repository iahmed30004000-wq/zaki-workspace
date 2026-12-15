import { NextResponse } from "next/server";
import { withApi } from "@/server/api";
import { ValidationError } from "@/server/auth";
import { requireActor } from "@/server/policy/actor";
import { abortChunked, appendChunked, PIECE_MAX_BYTES, statusChunked } from "@/server/files/chunked";
import { chunkedRefusal } from "@/server/files/chunked-door";

type Ctx = { params: { id: string } };

/** GET — where the upload stands: `{ received, size, target }`. The phone asks it after a break and goes on from `received`. */
export async function GET(_req: Request, { params }: Ctx) {
  return withApi(async () => {
    const actor = await requireActor();
    try {
      return NextResponse.json(await statusChunked(params.id, actor.userId));
    } catch (err) {
      return chunkedRefusal(err);
    }
  });
}

/**
 * PUT — one piece: the raw bytes of the body, `X-Upload-Offset` says where it starts. `{ received }` back; a piece the server already has is
 * taken as done, one that starts too far on is 409 with where to go back to.
 */
export async function PUT(req: Request, { params }: Ctx) {
  return withApi(async () => {
    const actor = await requireActor();
    const offsetRaw = req.headers.get("x-upload-offset") ?? "";
    const offset = /^\d{1,15}$/.test(offsetRaw) ? Number(offsetRaw) : -1;
    // a body over the piece's size is refused before its bytes are read; a body with no stated length (chunked transfer) is refused, it could not be bounded
    const lengthRaw = req.headers.get("content-length") ?? "";
    const declared = /^\d{1,15}$/.test(lengthRaw) ? Number(lengthRaw) : -1;
    if (offset < 0 || declared < 1 || declared > PIECE_MAX_BYTES) throw new ValidationError([{ path: "piece", message: "upload.bad_piece" }]);
    try {
      const bytes = new Uint8Array(await req.arrayBuffer());
      return NextResponse.json(await appendChunked(params.id, actor.userId, offset, bytes));
    } catch (err) {
      return chunkedRefusal(err);
    }
  });
}

/** DELETE — throw the partial away (the person's own only). */
export async function DELETE(_req: Request, { params }: Ctx) {
  return withApi(async () => {
    const actor = await requireActor();
    try {
      await abortChunked(params.id, actor.userId);
      return NextResponse.json({ ok: true });
    } catch (err) {
      return chunkedRefusal(err);
    }
  });
}
