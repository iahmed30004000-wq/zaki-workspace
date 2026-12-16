import { describe, expect, it } from "vitest";
import { callbackUrl, deniedUrl, isLoopbackRedirect, readAppSignInAsk, APP_SIGN_IN_CLIENTS } from "@/lib/app-sign-in";
import { signSessionToken, verifySessionTokenWith } from "@/lib/session-token";
import { sessionLabelOf } from "@/components/settings-me/devices-section";

const OK = { challenge: "a".repeat(43), redirect: "http://127.0.0.1:45123/callback", state: "s".repeat(24), client: "windows" };

describe("«ادخل من المتصفح» — the shapes", () => {
  it("only the program's own loopback address is a place a code may be sent", () => {
    expect(isLoopbackRedirect("http://127.0.0.1:45123/callback")).toBe(true);
    for (const bad of [
      "https://127.0.0.1:45123/callback",
      "http://localhost:45123/callback",
      "http://127.0.0.1:80/callback",
      "http://127.0.0.1:99999/callback",
      "http://127.0.0.1:45123/other",
      "http://127.0.0.1:45123/callback?x=1",
      "http://127.0.0.1@evil.example:45123/callback",
      "http://evil.example/callback",
      "zaki://signin",
      "",
      null,
      42,
    ]) {
      expect(isLoopbackRedirect(bad)).toBe(false);
    }
  });

  it("an ask is read whole or not at all", () => {
    expect(readAppSignInAsk(OK)).toEqual(OK);
    expect(readAppSignInAsk({ ...OK, challenge: "short" })).toBeNull();
    expect(readAppSignInAsk({ ...OK, state: "tiny" })).toBeNull();
    expect(readAppSignInAsk({ ...OK, client: "somebody" })).toBeNull();
    expect(readAppSignInAsk({ ...OK, redirect: "https://evil.example/callback" })).toBeNull();
    expect(readAppSignInAsk({})).toBeNull();
    expect(APP_SIGN_IN_CLIENTS).toContain("windows");
  });

  it("the code and the program's state travel back unchanged; a refusal says so", () => {
    expect(callbackUrl(OK.redirect, "c0de-_x", OK.state)).toBe(`${OK.redirect}?code=c0de-_x&state=${OK.state}`);
    expect(deniedUrl(OK.redirect, OK.state)).toBe(`${OK.redirect}?error=access_denied&state=${OK.state}`);
  });

  it("the program's session is a claim of the signed cookie: it survives a round trip and a browser's has none", async () => {
    const secret = "unit-test-secret-0123456789abcdef0123456789";
    const app = await verifySessionTokenWith(await signSessionToken({ userId: "u1", tv: 0, sid: "session-0001", app: true }, secret, 60), secret);
    expect(app?.app).toBe(true);
    const browser = await verifySessionTokenWith(await signSessionToken({ userId: "u1", tv: 0, sid: "session-0001" }, secret, 60), secret);
    expect(browser?.app).toBeUndefined();
  });

  it("«الأجهزة» names the desktop program by what its HTTP client says", () => {
    const words = { app: "تطبيق ذكي على أندرويد", windows: "برنامج زاكي على ويندوز", unknown: "؟", on: "على" };
    expect(sessionLabelOf("ZakiApp/1.4.0 (Flutter; windows)", words)).toBe(words.windows);
    expect(sessionLabelOf("ZakiApp/1.4.0 (Flutter; android)", words)).toBe(words.app);
    expect(sessionLabelOf("ZakiApp/5.2.0 (Android 15; Pixel 8)", words)).toBe(words.app);
  });
});
