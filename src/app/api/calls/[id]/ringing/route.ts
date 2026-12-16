import { NextResponse } from "next/server";
import { withApi } from "@/server/api";
import { activeOrgCtx } from "@/server/services/integrations";
import { markRinging } from "@/server/calls/ring-state";

/** POST: a device of the person rung (a browser, the app on screen) says it is RINGING for this call — the caller's «عم يتصل…» becomes «عم يرن…». Whoever may join the call. */
export async function POST(_req: Request, { params }: { params: { id: string } }) {
  return withApi(async () => {
    const ctx = await activeOrgCtx();
    await markRinging(ctx.userId, params.id, { orgId: ctx.orgId });
    return NextResponse.json({ ok: true });
  });
}
