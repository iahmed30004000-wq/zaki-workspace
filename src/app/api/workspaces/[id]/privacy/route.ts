import { NextResponse } from "next/server";
import { z } from "zod";
import { requireWorkspace } from "@/server/auth";
import { withApi } from "@/server/api";
import { parseJson } from "@/server/validation";
import { setSpacePrivacy } from "@/server/services/space-privacy";

/**
 * PUT `{ private }`: the switch «مساحة خاصة» of one space. The company's PRIMARY owner only: anybody else who may open the
 * space is refused (403 `spaces.private_owner_only`), and somebody who may not open it gets the space's own refusal.
 */
const schema = z.object({ private: z.boolean() });

export async function PUT(req: Request, { params }: { params: { id: string } }) {
  return withApi(async () => {
    const ctx = await requireWorkspace(params.id);
    const input = await parseJson(schema, req);
    const done = await setSpacePrivacy(ctx, params.id, input.private);
    return NextResponse.json({ workspace: { id: done.id, private: done.isPrivate } });
  });
}
