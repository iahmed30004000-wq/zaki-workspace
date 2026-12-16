import crypto from "node:crypto";
import { db } from "@/server/db";
import { APP_SIGN_IN_CODE_MS, VERIFIER_SHAPE, callbackUrl, type AppSignInAsk } from "@/lib/app-sign-in";

/**
 * «ادخل من المتصفح»: the site's half of the desktop program's sign-in (src/lib/app-sign-in.ts says the whole story).
 *
 *  - `approveAppSignIn` — a person who is signed in pressed «افتح البرنامج»: ONE code for the program's loopback address, stored as its hash only.
 *    A code is bound to the person's session version (`tokenVersion`): the same rule as a cookie, so «اطلع من كل الأجهزة» or a password reset kills a code too.
 *  - `exchangeAppSignIn` — the program shows the code, the same address and the verifier whose SHA-256 is the challenge: the person it was minted for, or null.
 *    The row is burned by one conditional update BEFORE anything is compared, so a code can be tried once, whatever the answer.
 *
 * A code can be burned by anybody who holds it showing a wrong verifier (a denial of service for somebody who already has a 256-bit code; the single use is worth it).
 * No session is made here: the route turns the person into a session (the same `startSession` as a password sign-in, with a new row in «الأجهزة»).
 */
const hash = (value: string) => crypto.createHash("sha256").update(value).digest("hex");
const challengeOf = (verifier: string) => crypto.createHash("sha256").update(verifier).digest("base64url");
/** The most codes a person may have waiting at once (a stuck program asking again must not pile rows up). */
const MAX_WAITING = 5;

export async function approveAppSignIn(userId: string, tokenVersion: number, ask: AppSignInAsk, now = new Date()): Promise<{ redirectTo: string }> {
  const code = crypto.randomBytes(32).toString("base64url");
  // spent and expired rows hold nothing usable: sweep them, and keep a person's waiting codes few
  await db.appSignInCode.deleteMany({ where: { OR: [{ expiresAt: { lt: new Date(now.getTime() - 3600_000) } }, { usedAt: { not: null }, createdAt: { lt: new Date(now.getTime() - 3600_000) } }] } });
  const waiting = await db.appSignInCode.findMany({ where: { userId, usedAt: null, expiresAt: { gt: now } }, orderBy: { createdAt: "desc" }, select: { id: true } });
  const surplus = waiting.slice(MAX_WAITING - 1).map((r) => r.id);
  if (surplus.length > 0) await db.appSignInCode.deleteMany({ where: { id: { in: surplus }, userId } });
  await db.appSignInCode.create({
    data: {
      codeHash: hash(code),
      userId,
      challenge: ask.challenge,
      redirectUri: ask.redirect,
      client: ask.client,
      tokenVersion,
      expiresAt: new Date(now.getTime() + APP_SIGN_IN_CODE_MS),
    },
  });
  return { redirectTo: callbackUrl(ask.redirect, code, ask.state) };
}

export async function exchangeAppSignIn(input: { code: string; verifier: string; redirect: string }, now = new Date()): Promise<{ userId: string; tokenVersion: number } | null> {
  if (!VERIFIER_SHAPE.test(input.verifier) || input.code.length < 20 || input.code.length > 100) return null;
  const row = await db.appSignInCode.findUnique({ where: { codeHash: hash(input.code) }, select: { id: true, userId: true, challenge: true, redirectUri: true, tokenVersion: true } });
  if (!row) return null;
  // burn it first: one try per code
  const burned = await db.appSignInCode.updateMany({ where: { id: row.id, usedAt: null, expiresAt: { gt: now } }, data: { usedAt: now } });
  if (burned.count !== 1) return null;
  const a = Buffer.from(challengeOf(input.verifier));
  const b = Buffer.from(row.challenge);
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) return null;
  if (row.redirectUri !== input.redirect) return null;
  return { userId: row.userId, tokenVersion: row.tokenVersion };
}
