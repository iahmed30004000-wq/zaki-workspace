import { NextResponse } from "next/server";
import { z } from "zod";
import { withApi } from "@/server/api";
import { activeOrgCtx } from "@/server/services/integrations";
import { mergeOneDm } from "@/server/chat/dm-merge-admin";

const body = z.object({ keeperId: z.string().min(1).max(64), twinId: z.string().min(1).max(64) });

/** POST «ادمج»: merges ONE twin into the oldest chat of its pair, in one transaction (422 with the reasons when it is blocked). The OWNER rank's alone (403 for anybody else). */
export async function POST(req: Request) {
  return withApi(async () => {
    const ctx = await activeOrgCtx();
    const input = body.parse(await req.json().catch(() => ({})));
    return NextResponse.json(await mergeOneDm(ctx, input.keeperId, input.twinId));
  });
}
