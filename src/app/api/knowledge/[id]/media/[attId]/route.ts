import { NextResponse } from "next/server";
import { z } from "zod";
import { withApi } from "@/server/api";
import { parseJson } from "@/server/validation";
import { requireActor } from "@/server/policy/actor";
import { removeMedia, setSheetCover } from "@/server/services/knowledge-media";

/**
 * One picture of a sheet (Q1.2). PATCH `{ cover: true }` («خليها غلاف»): this GALLERY photo stands for the sheet; DELETE removes it (the cover moves to the next
 * photo). The sheet's editors only. There is no consent or approval step for a feedback picture any more: it is visible to the readers once uploaded.
 */
export const dynamic = "force-dynamic";
const patchSchema = z.object({ cover: z.literal(true).optional() }).refine((v) => v.cover === true, { message: "knowledge.media.e.nothing" });

export async function PATCH(req: Request, { params }: { params: { id: string; attId: string } }) {
  return withApi(async () => {
    const actor = await requireActor();
    const input = await parseJson(patchSchema, req);
    return NextResponse.json(await setSheetCover(actor, params.id, params.attId));
  });
}

export async function DELETE(_req: Request, { params }: { params: { id: string; attId: string } }) {
  return withApi(async () => {
    await removeMedia(await requireActor(), params.id, params.attId);
    return NextResponse.json({ ok: true });
  });
}
