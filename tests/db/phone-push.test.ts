import crypto from "node:crypto";
import { afterAll, beforeEach, describe, expect, it } from "vitest";
import * as keyRoute from "@/app/api/integrations/mobile-push/route";
import * as tokenRoute from "@/app/api/device/push-token/route";
import * as devicesRoute from "@/app/api/me/app-devices/route";
import { setFcmFetchForTests, type FcmFetch } from "@/server/calls/fcm";
import { cancelRingOnPhones } from "@/server/calls/phone-push";
import { pushTo, setPushSenderForTests } from "@/server/calls/push";
import * as featuresRoute from "@/app/api/settings/features/route";
import { openLine, resetLinesForTests, type DeviceEvent } from "@/server/devices/hub";
import { call, db, loginAs, makeTeam, makeUser } from "./helpers";

/**
 * «المكالمة بتطلع حتى لو التطبيق مسكّر»: the company's Firebase key is kept encrypted and write-only; a paired phone gives its address under its own key;
 * a ring, a missed call or a note is pushed to it at high priority, a ring that is over is cancelled, and a phone the push service forgot is forgotten.
 */
const { privateKey } = crypto.generateKeyPairSync("rsa", { modulusLength: 2048, publicKeyEncoding: { type: "spki", format: "pem" }, privateKeyEncoding: { type: "pkcs8", format: "pem" } });
const keyFile = JSON.stringify({ type: "service_account", project_id: "zaki-test-1", client_email: "push@zaki-test-1.iam.gserviceaccount.com", private_key: privateKey });
const TOKEN = "fcm-token-0123456789abcdefghij";

const sentToGoogle: { phone: string; data: Record<string, string>; android: Record<string, string> }[] = [];
let sendStatus = 200;
const google: FcmFetch = async (url, init) => {
  if (url.includes("oauth2")) return { status: 200, text: async () => JSON.stringify({ access_token: "ya29.t", expires_in: 3600 }) };
  const m = (JSON.parse(init.body) as { message: { token: string; data: Record<string, string>; android: Record<string, string> } }).message;
  sentToGoogle.push({ phone: m.token, data: m.data, android: m.android });
  return { status: sendStatus, text: async () => "{}" };
};

const webPushed: string[] = [];
beforeEach(() => {
  sentToGoogle.length = 0;
  webPushed.length = 0;
  sendStatus = 200;
  setFcmFetchForTests(google);
  setPushSenderForTests(async (sub) => {
    webPushed.push(sub.endpoint);
    return { statusCode: 201 };
  });
});
afterAll(() => {
  setFcmFetchForTests(null);
  setPushSenderForTests(null);
});

const bearer = (token: string) => ({ authorization: `Bearer ${token}` });

async function pairedPhone(userId: string) {
  await loginAs(userId);
  return (await call(devicesRoute.POST, { method: "POST", body: { name: "Pixel" } })).json as { id: string; token: string };
}

describe("the company's key", () => {
  it("is kept encrypted, answered only as the project's name, and never returned", async () => {
    const t = await makeTeam();
    await loginAs(t.owner.id);
    const saved = await call(keyRoute.PUT, { method: "PUT", body: { serviceAccount: keyFile } });
    expect(saved.status).toBe(200);
    expect(saved.text).not.toContain("PRIVATE KEY");
    expect(saved.json).toMatchObject({ status: { connected: true, projectId: "zaki-test-1", clientEmail: "push@zaki-test-1.iam.gserviceaccount.com" } });
    const row = await db.integration.findUniqueOrThrow({ where: { orgId_type: { orgId: t.org.id, type: "MOBILE_PUSH" } } });
    expect(row.secretEnc).toBeTruthy();
    expect(row.secretEnc).not.toContain("PRIVATE KEY");
    expect(JSON.stringify(row.config)).not.toContain("PRIVATE KEY");
    const read = await call(keyRoute.GET);
    expect(read.text).not.toContain("PRIVATE KEY");
    expect(read.json).toMatchObject({ status: { connected: true } });
    expect((await call(keyRoute.DELETE, { method: "DELETE" })).status).toBe(200);
    expect((await call(keyRoute.GET)).json).toMatchObject({ status: { connected: false, projectId: null } });
  });

  it("refuses a file that is not a service-account key, and stores nothing", async () => {
    const t = await makeTeam();
    await loginAs(t.owner.id);
    const res = await call(keyRoute.PUT, { method: "PUT", body: { serviceAccount: JSON.stringify({ type: "service_account", project_id: "x" }).padEnd(80, " ") } });
    expect(res.status).toBe(422);
    expect(await db.integration.count({ where: { orgId: t.org.id, type: "MOBILE_PUSH" } })).toBe(0);
  });

  it("belongs to whoever holds «integrations.manage»: a member and a guest are refused", async () => {
    const t = await makeTeam();
    for (const who of [t.member.id, t.guest.id]) {
      await loginAs(who);
      expect((await call(keyRoute.PUT, { method: "PUT", body: { serviceAccount: keyFile } })).status).toBeGreaterThanOrEqual(403);
      expect((await call(keyRoute.GET)).status).toBeGreaterThanOrEqual(403);
    }
  });
});

describe("the phone's address", () => {
  it("is given under the phone's own key, kept, and never shown by any route; an unpaired phone loses it", async () => {
    const t = await makeTeam();
    const { id, token } = await pairedPhone(t.member.id);
    expect((await call(tokenRoute.PUT, { method: "PUT", body: { token: TOKEN } })).status).toBe(401); // no key
    expect((await call(tokenRoute.PUT, { method: "PUT", headers: bearer("zk_nonsense"), body: { token: TOKEN } })).status).toBe(401);
    expect((await call(tokenRoute.PUT, { method: "PUT", headers: bearer(token), body: { token: "short" } })).status).toBeGreaterThanOrEqual(400);
    expect((await call(tokenRoute.PUT, { method: "PUT", headers: bearer(token), body: { token: "has spaces and ' quotes ................" } })).status).toBe(422);
    expect((await call(tokenRoute.PUT, { method: "PUT", headers: bearer(token), body: { token: TOKEN } })).status).toBe(200);
    expect((await db.appDevice.findUniqueOrThrow({ where: { id } })).pushToken).toBe(TOKEN);
    expect((await call(devicesRoute.GET)).text).not.toContain(TOKEN);
    expect((await call(tokenRoute.DELETE, { method: "DELETE", headers: bearer(token) })).status).toBe(200);
    expect((await db.appDevice.findUniqueOrThrow({ where: { id } })).pushToken).toBeNull();
  });
});

describe("waking the phone", () => {
  async function setUp() {
    const t = await makeTeam();
    await loginAs(t.owner.id);
    await call(keyRoute.PUT, { method: "PUT", body: { serviceAccount: keyFile } });
    const phone = await pairedPhone(t.member.id);
    await call(tokenRoute.PUT, { method: "PUT", headers: bearer(phone.token), body: { token: TOKEN } });
    return { t, phone };
  }
  const ringFor = (orgId: string | null) => ({ kind: "ring" as const, title: "فلان عم يرنّ عليك", body: "مكالمة صوتية", url: "/calls/c1", tag: "call-c1", orgId });

  it("a ring reaches the closed app at high priority with its tag; the Android browser of the same person stays quiet, the laptop does not", async () => {
    const { t } = await setUp();
    await db.pushSubscription.create({ data: { userId: t.member.id, endpoint: `https://push.test.local/android-${t.member.id}`, p256dh: "k", auth: "a", userAgent: "Mozilla/5.0 (Linux; Android 14) Chrome/130" } });
    await db.pushSubscription.create({ data: { userId: t.member.id, endpoint: `https://push.test.local/laptop-${t.member.id}`, p256dh: "k", auth: "a", userAgent: "Mozilla/5.0 (Windows NT 10.0) Chrome/130" } });
    await pushTo([t.member.id], ringFor(t.org.id));
    expect(sentToGoogle).toEqual([{ phone: TOKEN, data: { kind: "ring", title: ringFor(null).title, body: ringFor(null).body, url: ringFor(null).url, tag: ringFor(null).tag, owner: t.member.id, at: expect.any(String) }, android: { priority: "HIGH", ttl: "45s" } }]);
    expect(webPushed).toEqual([`https://push.test.local/laptop-${t.member.id}`]);
  });

  it("a person who switched calls off is not woken; a company with no key wakes nobody and nothing breaks", async () => {
    const { t } = await setUp();
    await db.user.update({ where: { id: t.member.id }, data: { chatPrefs: { notifications: { calls: { on: false } } } } });
    await pushTo([t.member.id], ringFor(t.org.id));
    expect(sentToGoogle).toHaveLength(0);
    await db.user.update({ where: { id: t.member.id }, data: { chatPrefs: {} } });
    await db.integration.updateMany({ where: { orgId: t.org.id, type: "MOBILE_PUSH" }, data: { connected: false } });
    await expect(pushTo([t.member.id], ringFor(t.org.id))).resolves.toBeUndefined();
    expect(sentToGoogle).toHaveLength(0);
  });

  it("a ring that is over is cancelled on the person's phones, by the same tag", async () => {
    const { t } = await setUp();
    await cancelRingOnPhones([t.member.id], "c1", t.org.id);
    expect(sentToGoogle).toHaveLength(1);
    expect(sentToGoogle[0]!.data).toMatchObject({ kind: "cancel", tag: "call-c1", url: "/calls/c1" });
  });

  it("a phone the push service forgot is forgotten here too, so nothing is sent to it again", async () => {
    const { t, phone } = await setUp();
    sendStatus = 404;
    await pushTo([t.member.id], ringFor(t.org.id));
    expect((await db.appDevice.findUniqueOrThrow({ where: { id: phone.id } })).pushToken).toBeNull();
    sentToGoogle.length = 0;
    await pushTo([t.member.id], ringFor(t.org.id));
    expect(sentToGoogle).toHaveLength(0);
  });

  it("a push service that is down never stops the rest: the web push still goes", async () => {
    const { t } = await setUp();
    await db.pushSubscription.create({ data: { userId: t.member.id, endpoint: `https://push.test.local/android-${t.member.id}`, p256dh: "k", auth: "a", userAgent: "Mozilla/5.0 (Linux; Android 14) Chrome/130" } });
    sendStatus = 500;
    await pushTo([t.member.id], ringFor(t.org.id));
    expect(webPushed).toEqual([`https://push.test.local/android-${t.member.id}`]); // not reached by the phone push, so the browser is not silenced
  });
});

describe("who may be woken, and with whose key", () => {
  const ringFor = (orgId: string | null) => ({ kind: "ring" as const, title: "رنّة", body: "", url: "/calls/c9", tag: "call-c9", orgId });
  async function setUp() {
    const t = await makeTeam();
    await loginAs(t.owner.id);
    await call(keyRoute.PUT, { method: "PUT", body: { serviceAccount: keyFile } });
    const phone = await pairedPhone(t.member.id);
    await call(tokenRoute.PUT, { method: "PUT", headers: bearer(phone.token), body: { token: TOKEN + t.member.id } });
    return { t, phone };
  }

  it("a message with no company, or from a company that is not the person's, wakes nobody (another company's key is never used)", async () => {
    const { t } = await setUp();
    await pushTo([t.member.id], ringFor(null));
    expect(sentToGoogle).toHaveLength(0);
    const other = await makeTeam(); // another company with its own key, whose message is about somebody who is not its member
    await loginAs(other.owner.id);
    await call(keyRoute.PUT, { method: "PUT", body: { serviceAccount: keyFile } });
    await pushTo([t.member.id], ringFor(other.org.id));
    expect(sentToGoogle).toHaveLength(0);
  });

  it("two accounts on one phone: the address belongs to the newest pairing only, so the old person's calls do not ring there", async () => {
    const t = await makeTeam();
    const second = await makeUser({ orgId: t.org.id, role: "MEMBER", name: "Second" });
    const a = await pairedPhone(t.member.id);
    const b = await pairedPhone(second.id);
    await call(tokenRoute.PUT, { method: "PUT", headers: bearer(a.token), body: { token: TOKEN } });
    await call(tokenRoute.PUT, { method: "PUT", headers: bearer(b.token), body: { token: TOKEN } });
    expect((await db.appDevice.findUniqueOrThrow({ where: { id: a.id } })).pushToken).toBeNull();
    expect((await db.appDevice.findUniqueOrThrow({ where: { id: b.id } })).pushToken).toBe(TOKEN);
  });

  it("the company's switch «اتصال تطبيق الأندرويد» governs the push: off, the phone is not woken and cannot give its address", async () => {
    const { t, phone } = await setUp();
    await loginAs(t.owner.id);
    await call(featuresRoute.PATCH, { method: "PATCH", body: { key: "appConnection", on: false } });
    await pushTo([t.member.id], ringFor(t.org.id));
    expect(sentToGoogle).toHaveLength(0);
    expect((await call(tokenRoute.PUT, { method: "PUT", headers: bearer(phone.token), body: { token: TOKEN + "x" } })).status).toBe(404);
  });

  it("a 400 that is not «UNREGISTERED» never clears a valid address", async () => {
    const { t, phone } = await setUp();
    sendStatus = 400;
    await pushTo([t.member.id], ringFor(t.org.id));
    expect((await db.appDevice.findUniqueOrThrow({ where: { id: phone.id } })).pushToken).not.toBeNull();
  });

  it("«cancel» reaches a phone on the live line too, so a ring that is over stops there at once", async () => {
    const { t } = await setUp();
    resetLinesForTests();
    const got: DeviceEvent[] = [];
    openLine(t.member.id, "d1", (e) => got.push(e));
    await cancelRingOnPhones([t.member.id], "c9", t.org.id);
    expect(got.map((e) => e.kind)).toEqual(["cancel"]);
    expect(got[0]!.tag).toBe("call-c9");
    resetLinesForTests();
  });
});
