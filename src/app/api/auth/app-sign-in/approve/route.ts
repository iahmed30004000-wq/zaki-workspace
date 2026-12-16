import { NextResponse } from "next/server";
import { z } from "zod";
import { withApi, apiError } from "@/server/api";
import { audit, requireUser } from "@/server/auth";
import { parseJson } from "@/server/validation";
import { FixedWindowLimiter, RateLimitedError } from "@/server/rate-limit";
import { deniedUrl, readAppSignInAsk } from "@/lib/app-sign-in";
import { approveAppSignIn } from "@/server/services/app-sign-in";

const limiter = new FixedWindowLimiter({ limit: 10, windowMs: 60_000 });
const schema = z.object({
  challenge: z.string().max(100),
  redirect: z.string().max(100),
  state: z.string().max(200),
  client: z.string().max(30),
  /** false: the person said no — the browser is sent back to the program with `access_denied`, nothing is minted */
  allow: z.boolean().default(true),
});

/** POST: the signed-in person pressed «افتح البرنامج» (or «لا»). Answers where the browser goes next: the program's own loopback address. */
export async function POST(req: Request) {
  return withApi(async () => {
    const user = await requireUser();
    const state = limiter.check(user.id);
    if (!state.ok) throw new RateLimitedError(state.retryAfterSec);
    limiter.hit(user.id);
    const body = await parseJson(schema, req);
    const ask = readAppSignInAsk(body);
    if (!ask) return apiError("validation.failed", "appsignin.bad_ask");
    if (!body.allow) return NextResponse.json({ redirectTo: deniedUrl(ask.redirect, ask.state) }, { headers: { "cache-control": "no-store" } });
    const { redirectTo } = await approveAppSignIn(user.id, user.tv, ask);
    await audit("auth.app_sign_in_approved", { actorId: user.id, target: user.id, meta: { client: ask.client } });
    return NextResponse.json({ redirectTo }, { headers: { "cache-control": "no-store" } });
  });
}
