import crypto from "node:crypto";
import { describe, expect, it } from "vitest";
import * as approveRoute from "@/app/api/auth/app-sign-in/approve/route";
import * as exchangeRoute from "@/app/api/auth/app-sign-in/exchange/route";
import * as renewRoute from "@/app/api/auth/app-sign-in/renew/route";
import * as sessionsRoute from "@/app/api/me/sessions/route";
import * as sessionRoute from "@/app/api/me/sessions/[id]/route";
import * as meRoute from "@/app/api/me/route";
import { call, db, loginAs, logout, makeTeam } from "./helpers";
import { sessionClaims, sessionCookie, setSessionCookie } from "./login-helpers";

/** «ادخل من المتصفح»: the desktop program's sign-in through the browser, proved against the real routes and a real database. */
let n = 0;
function pkce() {
  n += 1;
  const verifier = crypto.randomBytes(48).toString("base64url");
  return {
    verifier,
    challenge: crypto.createHash("sha256").update(verifier).digest("base64url"),
    state: `state-${n}-${crypto.randomBytes(12).toString("base64url")}`,
    redirect: `http://127.0.0.1:${40000 + n}/callback`,
  };
}
const ip = () => ({ "x-forwarded-for": `203.0.113.${(n % 200) + 1}`, "user-agent": "ZakiApp/1.0.0 (Flutter; windows)" });

async function approve(userId: string, p = pkce(), extra: Record<string, unknown> = {}) {
  await loginAs(userId);
  const res = await call(approveRoute.POST, { body: { challenge: p.challenge, redirect: p.redirect, state: p.state, client: "windows", ...extra } });
  return { p, res };
}
const codeOf = (redirectTo: string) => new URL(redirectTo).searchParams.get("code") ?? "";

describe("«ادخل من المتصفح» — the site's half", () => {
  it("a signed-in person approves: the browser is sent to the program's own address with a code and the program's state; only a hash is stored", async () => {
    const { member } = await makeTeam();
    const { p, res } = await approve(member.id);
    expect(res.status).toBe(200);
    const to = new URL(String(res.json?.["redirectTo"]));
    expect(`${to.origin}${to.pathname}`).toBe(p.redirect);
    expect(to.searchParams.get("state")).toBe(p.state);
    const code = codeOf(String(res.json?.["redirectTo"]));
    expect(code.length).toBeGreaterThan(30);
    const rows = await db.appSignInCode.findMany({ where: { userId: member.id } });
    expect(rows).toHaveLength(1);
    expect(rows[0]!.codeHash).not.toBe(code);
    expect(JSON.stringify(rows[0])).not.toContain(code);
  });

  it("nobody signed in cannot approve; an address that is not the program's own is refused; «لا» mints nothing", async () => {
    const { member } = await makeTeam();
    const p = pkce();
    logout();
    expect((await call(approveRoute.POST, { body: { challenge: p.challenge, redirect: p.redirect, state: p.state, client: "windows" } })).status).toBe(401);
    for (const redirect of ["https://evil.example/callback", "http://127.0.0.1:80/callback", "http://localhost:45000/callback", "http://127.0.0.1:45000/other", "http://127.0.0.1:45000/callback?x=1"]) {
      expect((await approve(member.id, p, { redirect })).res.status).toBe(422);
    }
    expect((await approve(member.id, p, { client: "somebody" })).res.status).toBe(422);
    const no = await approve(member.id, pkce(), { allow: false });
    expect(String(no.res.json?.["redirectTo"])).toContain("error=access_denied");
    expect(await db.appSignInCode.count({ where: { userId: member.id } })).toBe(0);
  });

  it("the program exchanges the code once: a long-lived session cookie, a new line in «الأجهزة»; the same code again is refused", async () => {
    const { member } = await makeTeam();
    const { p, res } = await approve(member.id);
    const code = codeOf(String(res.json?.["redirectTo"]));
    logout();
    const got = await call(exchangeRoute.POST, { headers: ip(), body: { code, verifier: p.verifier, redirect: p.redirect } });
    expect(got.status).toBe(200);
    const claims = await sessionClaims();
    expect(claims?.userId).toBe(member.id);
    expect(claims?.app).toBe(true);
    expect(claims?.sid).toBeTruthy();
    const row = await db.userSession.findUniqueOrThrow({ where: { id: claims!.sid! } });
    expect(row.userAgent).toContain("ZakiApp/1.0.0 (Flutter; windows)");
    // longer than a browser's week
    expect(row.expiresAt.getTime() - Date.now()).toBeGreaterThan(30 * 24 * 3600_000);
    // it works: the session reads its person
    expect((await call(meRoute.GET)).status).toBe(200);
    // and the code is spent
    logout();
    const again = await call(exchangeRoute.POST, { headers: ip(), body: { code, verifier: p.verifier, redirect: p.redirect } });
    expect(again.status).toBe(401);
    expect(sessionCookie()).toBeUndefined();
  });

  it("a wrong verifier, a different address, an expired code and a made-up code are all the same 401, and a wrong try burns the code", async () => {
    const { member } = await makeTeam();
    const a = await approve(member.id);
    const codeA = codeOf(String(a.res.json?.["redirectTo"]));
    logout();
    const other = pkce();
    expect((await call(exchangeRoute.POST, { headers: ip(), body: { code: codeA, verifier: other.verifier, redirect: a.p.redirect } })).status).toBe(401);
    // burned: even the right verifier no longer works
    expect((await call(exchangeRoute.POST, { headers: ip(), body: { code: codeA, verifier: a.p.verifier, redirect: a.p.redirect } })).status).toBe(401);

    const b = await approve(member.id);
    const codeB = codeOf(String(b.res.json?.["redirectTo"]));
    logout();
    expect((await call(exchangeRoute.POST, { headers: ip(), body: { code: codeB, verifier: b.p.verifier, redirect: "http://127.0.0.1:59999/callback" } })).status).toBe(401);

    const c = await approve(member.id);
    const codeC = codeOf(String(c.res.json?.["redirectTo"]));
    await db.appSignInCode.updateMany({ where: { userId: member.id, usedAt: null }, data: { expiresAt: new Date(Date.now() - 1000) } });
    logout();
    expect((await call(exchangeRoute.POST, { headers: ip(), body: { code: codeC, verifier: c.p.verifier, redirect: c.p.redirect } })).status).toBe(401);
    expect((await call(exchangeRoute.POST, { headers: ip(), body: { code: "x".repeat(43), verifier: c.p.verifier, redirect: c.p.redirect } })).status).toBe(401);
    expect(sessionCookie()).toBeUndefined();
  });

  it("a code approved before «اطلع من كل الأجهزة» or a password reset gives no session (the same session-version rule as a cookie)", async () => {
    const { member } = await makeTeam();
    const { p, res } = await approve(member.id);
    const code = codeOf(String(res.json?.["redirectTo"]));
    await db.user.update({ where: { id: member.id }, data: { tokenVersion: { increment: 1 } } });
    logout();
    expect((await call(exchangeRoute.POST, { headers: ip(), body: { code, verifier: p.verifier, redirect: p.redirect } })).status).toBe(401);
    expect(sessionCookie()).toBeUndefined();
  });

  it("a suspended person gets no session from a valid code", async () => {
    const { member } = await makeTeam();
    const { p, res } = await approve(member.id);
    const code = codeOf(String(res.json?.["redirectTo"]));
    await db.organizationMember.updateMany({ where: { userId: member.id }, data: { status: "SUSPENDED" } });
    logout();
    const got = await call(exchangeRoute.POST, { headers: ip(), body: { code, verifier: p.verifier, redirect: p.redirect } });
    expect(got.status).toBe(403);
    expect(sessionCookie()).toBeUndefined();
  });

  it("the program's session renews itself and stays the program's; ending it from «الأجهزة» ends it for good (a renewal does not revive it)", async () => {
    const { member } = await makeTeam();
    const { p, res } = await approve(member.id);
    const code = codeOf(String(res.json?.["redirectTo"]));
    logout();
    await call(exchangeRoute.POST, { headers: ip(), body: { code, verifier: p.verifier, redirect: p.redirect } });
    const sid = (await sessionClaims())!.sid!;
    // push the row's expiry back, then renew
    await db.userSession.update({ where: { id: sid }, data: { expiresAt: new Date(Date.now() + 3600_000) } });
    expect((await call(renewRoute.POST)).status).toBe(200);
    expect((await sessionClaims())?.app).toBe(true);
    const renewed = await db.userSession.findUniqueOrThrow({ where: { id: sid } });
    expect(renewed.expiresAt.getTime() - Date.now()).toBeGreaterThan(30 * 24 * 3600_000);

    // the person's browser (another cookie) lists it and ends it
    const program = sessionCookie()!;
    await loginAs(member.id);
    const list = await call(sessionsRoute.GET);
    expect((list.json?.["sessions"] as { id: string; userAgent: string | null }[]).some((s) => s.id === sid && (s.userAgent ?? "").includes("windows"))).toBe(true);
    expect((await call(sessionRoute.DELETE, { params: { id: sid } })).status).toBe(200);
    // the program's cookie is dead now, and a renewal does not bring it back
    setSessionCookie(program);
    expect((await call(meRoute.GET)).status).toBe(401);
    expect((await call(renewRoute.POST)).status).toBe(401);
    expect((await db.userSession.findUniqueOrThrow({ where: { id: sid } })).revokedAt).not.toBeNull();
  });
});
