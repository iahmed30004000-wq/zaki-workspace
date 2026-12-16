import { NextResponse } from "next/server";
import { z } from "zod";
import { withApi } from "@/server/api";
import { parseJson } from "@/server/validation";
import { bearerOf, deviceByToken, lineAllowed, touchDevice } from "@/server/devices/devices";
import { markRinging } from "@/server/calls/ring-state";

export const dynamic = "force-dynamic";
export const runtime = "nodejs";

const schema = z.object({ callId: z.string().min(1).max(60) });

/** POST: the paired phone, with its own key (never a cookie), says it is RINGING for this call — also when the app is closed and only the service rings. */
export async function POST(req: Request) {
  return withApi(async () => {
    const key = bearerOf(req.headers.get("authorization"));
    const device = key ? await deviceByToken(key) : null;
    if (!device) return NextResponse.json({ error: "auth.required" }, { status: 401 });
    if (!(await lineAllowed(device.userId))) return NextResponse.json({ error: "not_found", message: "features.off" }, { status: 404 });
    const { callId } = await parseJson(schema, req);
    await markRinging(device.userId, callId, { viaDevice: true });
    void touchDevice(device.id).catch(() => undefined);
    return NextResponse.json({ ok: true });
  });
}
