import { NextResponse } from "next/server";
import { z } from "zod";
import { withApi } from "@/server/api";
import { parseJson } from "@/server/validation";
import { requireActor } from "@/server/policy/actor";
import { reorderGallery } from "@/server/services/knowledge-media";

/** PUT `{ ids }`: the new order of the sheet's GALLERY photos (exactly its photos, each once). The sheet's editors only. */
export const dynamic = "force-dynamic";
const orderSchema = z.object({ ids: z.array(z.string().min(1).max(64)).max(60) });

export async function PUT(req: Request, { params }: { params: { id: string } }) {
  return withApi(async () => {
    const actor = await requireActor();
    const input = await parseJson(orderSchema, req);
    await reorderGallery(actor, params.id, input.ids);
    return NextResponse.json({ ok: true });
  });
}
