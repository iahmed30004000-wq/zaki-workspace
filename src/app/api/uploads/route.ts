import { NextResponse } from "next/server";
import { z } from "zod";
import { withApi } from "@/server/api";
import { ValidationError } from "@/server/auth";
import { requireActor } from "@/server/policy/actor";
import { assertNotGuest } from "@/server/services/guest-guard";
import { openChunked } from "@/server/files/chunked";
import { chunkedRefusal } from "@/server/files/chunked-door";
import { CHAT_LIMITS, MAX_FILE_BYTES } from "@/server/files/sniff";

/**
 * POST — open a file that comes in pieces (the owner's order of 15/12: a lost line repeats only the piece on its way). `{ target: "chat" | "library",
 * name, size, fields? }` → `{ id, pieceBytes }`. Then `PUT /api/uploads/{id}` with the pieces, then `POST /api/uploads/{id}/finish`, which ends in the SAME
 * function as the one-shot door (`POST /api/chat/uploads`, `POST /api/files`) — every rule of that door holds. The one-shot door stays.
 */
const openSchema = z.object({
  target: z.enum(["chat", "library"]),
  name: z.string().trim().min(1).max(255),
  size: z.number().int().positive(),
  // only what the chat door reads (the library takes none): an unknown key is refused, so the meta stays small
  fields: z.object({ kind: z.string().max(20), durationMs: z.string().max(20), peaks: z.string().max(20000) }).partial().strict().optional(),
});

export async function POST(req: Request) {
  return withApi(async () => {
    const actor = await requireActor();
    const parsed = openSchema.safeParse(await req.json().catch(() => null));
    if (!parsed.success) throw new ValidationError([{ path: "body", message: "upload.bad_target" }]);
    const { target, name, size, fields } = parsed.data;
    // the library is closed to a guest on every route; a guest may attach to the chat of their spaces
    if (target === "library") assertNotGuest({ orgRole: actor.role });
    try {
      const made = await openChunked({ userId: actor.userId, orgId: actor.orgId, target, name, size, fields: fields as Record<string, string> | undefined, maxBytes: target === "library" ? MAX_FILE_BYTES : CHAT_LIMITS.VIDEO });
      return NextResponse.json(made, { status: 201 });
    } catch (err) {
      return chunkedRefusal(err, target);
    }
  });
}
