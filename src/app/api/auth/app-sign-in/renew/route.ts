import { NextResponse } from "next/server";
import { withApi } from "@/server/api";
import { requireUser, startSession } from "@/server/auth";
import { getSessionUser } from "@/server/session";

/**
 * POST: the desktop program is in use — its long session is pushed forward and its cookie re-issued (the same `startSession` every re-issue uses, so a
 * session ended from «الأجهزة» is NOT revived: it is already refused before this line). A browser's cookie is renewed too but stays a browser's.
 */
export async function POST() {
  return withApi(async () => {
    const user = await requireUser({ allowPending: true });
    const held = await getSessionUser();
    await startSession(user.id, { tv: user.tv, ...(held?.app ? { app: true } : {}) });
    return NextResponse.json({ ok: true }, { headers: { "cache-control": "no-store" } });
  });
}
