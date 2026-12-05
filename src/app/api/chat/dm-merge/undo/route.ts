import { NextResponse } from "next/server";
import { z } from "zod";
import { withApi } from "@/server/api";
import { activeOrgCtx } from "@/server/services/integrations";
import { undoOneDm } from "@/server/chat/dm-merge-admin";

const body = z.object({ auditId: z.string().min(1).max(64) });

/** POST «رجّع»: puts one merge back from the record it wrote (once). The OWNER rank's alone (403 for anybody else). */
export async function POST(req: Request) {
  return withApi(async () => {
    const ctx = await activeOrgCtx();
    const input = body.parse(await req.json().catch(() => ({})));
    return NextResponse.json(await undoOneDm(ctx, input.auditId));
  });
}
