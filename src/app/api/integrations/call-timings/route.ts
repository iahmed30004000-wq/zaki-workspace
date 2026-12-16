import { NextResponse } from "next/server";
import { z } from "zod";
import { withApi } from "@/server/api";
import { parseJson } from "@/server/validation";
import { activeOrgCtx, assertOrgManager } from "@/server/services/integrations";
import { assertNotGuest } from "@/server/services/guest-guard";
import { callTimings, saveCallTimings } from "@/server/calls/ring-state";
import { CALL_TIMINGS_BOUNDS, CALL_TIMINGS_DEFAULT } from "@/lib/call-timings";

const b = CALL_TIMINGS_BOUNDS;
const schema = z.object({
  ringSeconds: z.number().int().min(b.ringSeconds.min).max(b.ringSeconds.max),
  reachSeconds: z.number().int().min(b.reachSeconds.min).max(b.reachSeconds.max),
});

/** GET: how long a private call rings and how long «عم يتصل…» may last (the company's own numbers), with their bounds. */
export async function GET() {
  return withApi(async () => {
    const ctx = await activeOrgCtx();
    assertNotGuest(ctx);
    await assertOrgManager(ctx.orgId);
    return NextResponse.json({ timings: await callTimings(ctx.orgId), defaults: CALL_TIMINGS_DEFAULT, bounds: b });
  });
}

/** PUT: saves them (`integrations.manage`; audited). */
export async function PUT(req: Request) {
  return withApi(async () => {
    const ctx = await activeOrgCtx();
    assertNotGuest(ctx);
    await assertOrgManager(ctx.orgId);
    const input = await parseJson(schema, req);
    return NextResponse.json({ timings: await saveCallTimings(ctx.orgId, ctx.userId, input) });
  });
}
