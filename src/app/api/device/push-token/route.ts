import { NextResponse } from "next/server";
import { z } from "zod";
import { withApi } from "@/server/api";
import { parseJson } from "@/server/validation";
import { bearerOf, deviceByToken, lineAllowed } from "@/server/devices/devices";
import { setDevicePushToken } from "@/server/calls/phone-push";

export const dynamic = "force-dynamic";
export const runtime = "nodejs";

const schema = z.object({ token: z.string().min(20).max(4096) });

async function deviceOf(req: Request) {
  const key = bearerOf(req.headers.get("authorization"));
  return key ? deviceByToken(key) : null;
}

/** PUT: the app gives (or renews) its address at the push service, under its own key (never a cookie). It is never returned by any route. */
export async function PUT(req: Request) {
  return withApi(async () => {
    const device = await deviceOf(req);
    if (!device) return NextResponse.json({ error: "auth.required" }, { status: 401 });
    // the company's switch «الاتصال بتطبيق الأندرويد» governs the push as it governs the live line
    if (!(await lineAllowed(device.userId))) return NextResponse.json({ error: "not_found", message: "features.off" }, { status: 404 });
    const { token } = await parseJson(schema, req);
    await setDevicePushToken(device.id, token);
    return NextResponse.json({ ok: true });
  });
}

/** DELETE: the app signed out or was unpaired: this phone is no longer woken. */
export async function DELETE(req: Request) {
  return withApi(async () => {
    const device = await deviceOf(req);
    if (!device) return NextResponse.json({ error: "auth.required" }, { status: 401 });
    await setDevicePushToken(device.id, null);
    return NextResponse.json({ ok: true });
  });
}
