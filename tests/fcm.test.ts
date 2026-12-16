import crypto from "node:crypto";
import { afterEach, describe, expect, it } from "vitest";
import { parseServiceAccount, sendToPhone, setFcmFetchForTests, signedJwt, type FcmFetch, type ServiceAccount } from "@/server/calls/fcm";

/** The push to a closed phone: only the shape of what is signed and sent, with Google's side replaced by a stand-in. */
const { publicKey, privateKey } = crypto.generateKeyPairSync("rsa", { modulusLength: 2048, publicKeyEncoding: { type: "spki", format: "pem" }, privateKeyEncoding: { type: "pkcs8", format: "pem" } });
const file = (over: Record<string, unknown> = {}) =>
  JSON.stringify({ type: "service_account", project_id: "zaki-test-1", client_email: "push@zaki-test-1.iam.gserviceaccount.com", private_key: privateKey, ...over });
const sa: ServiceAccount = { projectId: "zaki-test-1", clientEmail: "push@zaki-test-1.iam.gserviceaccount.com", privateKey };

afterEach(() => setFcmFetchForTests(null));

function fake(answer: { token?: number; send?: number; sendBody?: string } = {}) {
  const calls: { url: string; headers: Record<string, string>; body: string }[] = [];
  const f: FcmFetch = async (url, init) => {
    calls.push({ url, headers: init.headers, body: init.body });
    if (url.startsWith("https://oauth2.googleapis.com/")) {
      const status = answer.token ?? 200;
      return { status, text: async () => JSON.stringify({ access_token: "ya29.test", expires_in: 3600 }) };
    }
    return { status: answer.send ?? 200, text: async () => answer.sendBody ?? "{}" };
  };
  setFcmFetchForTests(f);
  return calls;
}

describe("the service-account key", () => {
  it("is accepted only when it is a real service-account file with a readable private key", () => {
    expect(parseServiceAccount(file())).toEqual(sa);
    for (const bad of ["not json", "[]", file({ type: "authorized_user" }), file({ project_id: "" }), file({ client_email: "a@example.com" }), file({ private_key: "nope" }), file({ private_key: `-----BEGIN PRIVATE ${"KEY"}-----\nAAAA\n-----END PRIVATE ${"KEY"}-----` }), "x".repeat(30_000)]) {
      expect(parseServiceAccount(bad), bad.slice(0, 40)).toBeNull();
    }
  });

  it("signs a token Google can verify: RS256, the account as issuer, the messaging scope, one hour", () => {
    const jwt = signedJwt(sa, 1_800_000_000_000);
    const [h, b, s] = jwt.split(".") as [string, string, string];
    expect(JSON.parse(Buffer.from(h, "base64url").toString())).toEqual({ alg: "RS256", typ: "JWT" });
    const claims = JSON.parse(Buffer.from(b, "base64url").toString()) as Record<string, unknown>;
    expect(claims).toMatchObject({ iss: sa.clientEmail, scope: "https://www.googleapis.com/auth/firebase.messaging", aud: "https://oauth2.googleapis.com/token", iat: 1_800_000_000, exp: 1_800_003_600 });
    expect(crypto.createVerify("RSA-SHA256").update(`${h}.${b}`).verify(publicKey, Buffer.from(s, "base64url"))).toBe(true);
  });
});

describe("sending to a phone", () => {
  const ring = { kind: "ring" as const, title: "فلان عم يرنّ عليك", body: "مكالمة صوتية", url: "/calls/abc", tag: "call-abc" };

  it("sends DATA only, at high priority, living 45 seconds for a ring; and asks for the access token once", async () => {
    const calls = fake();
    expect(await sendToPhone(sa, "phone-token-aaaaaaaaaaaa", ring, "user-1", 1000)).toBe("sent");
    expect(await sendToPhone(sa, "phone-token-bbbbbbbbbbbb", ring, "user-1", 2000)).toBe("sent");
    expect(calls.filter((c) => c.url.includes("oauth2"))).toHaveLength(1);
    const sent = calls.filter((c) => c.url.includes("fcm.googleapis.com"));
    expect(sent).toHaveLength(2);
    expect(sent[0]!.url).toBe("https://fcm.googleapis.com/v1/projects/zaki-test-1/messages:send");
    expect(sent[0]!.headers["authorization"]).toBe("Bearer ya29.test");
    const message = (JSON.parse(sent[0]!.body) as { message: Record<string, unknown> }).message;
    expect(message["token"]).toBe("phone-token-aaaaaaaaaaaa");
    expect(message["data"]).toEqual({ kind: "ring", title: ring.title, body: ring.body, url: ring.url, tag: ring.tag, owner: "user-1", at: "1000" });
    expect(message["android"]).toEqual({ priority: "HIGH", ttl: "45s" });
    expect(message).not.toHaveProperty("notification"); // the app builds its own call screen; a «notification» block would be shown by the system instead
  });

  it("asks for a new access token when the old one is about to end", async () => {
    const calls = fake();
    await sendToPhone(sa, "phone-token-aaaaaaaaaaaa", ring, "user-1", 0);
    await sendToPhone(sa, "phone-token-aaaaaaaaaaaa", ring, "user-1", 3_600_000);
    expect(calls.filter((c) => c.url.includes("oauth2"))).toHaveLength(2);
  });

  it("a phone the push service no longer knows is `gone`; any other trouble is only `failed`", async () => {
    fake({ send: 404 });
    expect(await sendToPhone(sa, "phone-token-aaaaaaaaaaaa", ring, "user-1")).toBe("gone");
    fake({ send: 400, sendBody: '{"error":{"status":"INVALID_ARGUMENT","details":[{"errorCode":"UNREGISTERED"}]}}' });
    expect(await sendToPhone(sa, "phone-token-aaaaaaaaaaaa", ring, "user-1")).toBe("gone");
    fake({ send: 500 });
    expect(await sendToPhone(sa, "phone-token-aaaaaaaaaaaa", ring, "user-1")).toBe("failed");
    fake({ token: 401 });
    expect(await sendToPhone(sa, "phone-token-aaaaaaaaaaaa", ring, "user-1")).toBe("failed");
    setFcmFetchForTests(async () => {
      throw new Error("network down");
    });
    expect(await sendToPhone(sa, "phone-token-aaaaaaaaaaaa", ring, "user-1")).toBe("failed");
  });

  it("a missed call lives an hour and a note a day; the «cancel» that stops a ring lives as short as the ring", async () => {
    const calls = fake();
    await sendToPhone(sa, "phone-token-aaaaaaaaaaaa", { ...ring, kind: "missed" }, "user-1");
    await sendToPhone(sa, "phone-token-aaaaaaaaaaaa", { ...ring, kind: "note" }, "user-1");
    await sendToPhone(sa, "phone-token-aaaaaaaaaaaa", { ...ring, kind: "cancel" }, "user-1");
    const ttls = calls.filter((c) => c.url.includes("fcm.")).map((c) => ((JSON.parse(c.body) as { message: { android: { ttl: string } } }).message.android.ttl));
    expect(ttls).toEqual(["3600s", "86400s", "45s"]);
  });
});
