import { NextResponse } from "next/server";
import { z } from "zod";
import { withApi } from "@/server/api";
import { parseJson } from "@/server/validation";
import { activeOrgCtx, assertOrgManager } from "@/server/services/integrations";
import { assertNotGuest } from "@/server/services/guest-guard";
import { mobilePushStatus, removeMobilePushKey, saveMobilePushKey } from "@/server/calls/phone-push";

const schema = z.object({ serviceAccount: z.string().min(50).max(20_000) });

/** GET: whether the phones' push key is in (the project's name and the service account's address only: the key itself is never returned). */
export async function GET() {
  return withApi(async () => {
    const ctx = await activeOrgCtx();
    assertNotGuest(ctx);
    await assertOrgManager(ctx.orgId);
    return NextResponse.json({ status: await mobilePushStatus(ctx.orgId) });
  });
}

/** PUT: keeps the Firebase service-account key, encrypted and write-only (`integrations.manage`). */
export async function PUT(req: Request) {
  return withApi(async () => {
    const input = await parseJson(schema, req);
    const ctx = await activeOrgCtx();
    assertNotGuest(ctx);
    await assertOrgManager(ctx.orgId);
    return NextResponse.json({ status: await saveMobilePushKey(ctx.orgId, input.serviceAccount) });
  });
}

/** DELETE: drops the key; the phones are not woken any more (the live line and the browsers go on). */
export async function DELETE() {
  return withApi(async () => {
    const ctx = await activeOrgCtx();
    assertNotGuest(ctx);
    await assertOrgManager(ctx.orgId);
    await removeMobilePushKey(ctx.orgId);
    return NextResponse.json({ ok: true });
  });
}
