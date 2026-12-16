import { NextResponse } from "next/server";
import { z } from "zod";
import { db } from "@/server/db";
import { apiError, withApi } from "@/server/api";
import { audit, startSession } from "@/server/auth";
import { parseJson } from "@/server/validation";
import { FixedWindowLimiter, RateLimitedError, clientIp } from "@/server/rate-limit";
import { isLoopbackRedirect } from "@/lib/app-sign-in";
import { exchangeAppSignIn } from "@/server/services/app-sign-in";

/** A stranger guessing codes is stopped by the address; a real program asks once per sign-in. */
const limiter = new FixedWindowLimiter({ limit: 20, windowMs: 10 * 60_000 });
const schema = z.object({ code: z.string().max(100), verifier: z.string().max(200), redirect: z.string().max(100) });

/**
 * POST: the desktop program shows the one-time code, its verifier and the address it listened on, and gets its session cookie (the same cookie a password
 * sign-in gives, but a long-lived `app` one) — a new line in «الأجهزة» that the person can end. Every refusal is the same 401: nothing says which part was wrong.
 */
export async function POST(req: Request) {
  return withApi(async () => {
    const ip = clientIp(req);
    const state = limiter.check(ip);
    if (!state.ok) throw new RateLimitedError(state.retryAfterSec);
    limiter.hit(ip);
    const body = await parseJson(schema, req);
    if (!isLoopbackRedirect(body.redirect)) return apiError("auth.required", "invalid_credentials");
    const got = await exchangeAppSignIn({ code: body.code, verifier: body.verifier, redirect: body.redirect });
    if (!got) return apiError("auth.required", "invalid_credentials");
    const user = await db.user.findUnique({
      where: { id: got.userId },
      select: { id: true, tokenVersion: true, memberships: { where: { status: "ACTIVE" }, orderBy: { createdAt: "asc" }, take: 1, select: { organizationId: true } } },
    });
    const active = user?.memberships[0];
    // the same rules as a cookie: the person's session version must still be the one the code was approved under, and the membership must be active
    if (user && user.tokenVersion !== got.tokenVersion) return apiError("auth.required", "invalid_credentials");
    if (!user || !active) return apiError("forbidden", "auth.account_suspended");
    await db.user.update({ where: { id: user.id }, data: { lastLoginAt: new Date() } });
    await startSession(user.id, { tv: user.tokenVersion, fresh: true, app: true, userAgent: req.headers.get("user-agent") });
    await audit("auth.login", { actorId: user.id, orgId: active.organizationId, meta: { via: "app_sign_in" } });
    return NextResponse.json({ ok: true }, { headers: { "cache-control": "no-store" } });
  });
}
