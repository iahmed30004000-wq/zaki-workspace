import crypto from "node:crypto";

/**
 * THE PHONES' PUSH SERVICE (Firebase Cloud Messaging, HTTP v1) — how a closed app is woken for a call. The company's service-account key is entered on the site
 * (settings → «تنبيهات الجوال»), kept encrypted and write-only (`phone-push.ts`); this file only signs with it and sends. No library: an RS256 token from the key
 * (Node's own crypto) is exchanged for an access token, which is kept until a minute before it ends, and one JSON message goes out per phone.
 *
 * What a phone is sent is DATA only (a ring's title, body, page and tag): the app's own service builds the full-screen call from it, so the screen looks the same
 * whether the live line or the push brought it. Nothing about a customer or an order is in it. A ring is worth nothing a minute later, so it lives 45 seconds.
 */
export interface ServiceAccount {
  projectId: string;
  clientEmail: string;
  privateKey: string;
}

const TOKEN_URL = "https://oauth2.googleapis.com/token";
const SCOPE = "https://www.googleapis.com/auth/firebase.messaging";

/** The three fields a service-account file must carry; null for anything else (not JSON, another kind of key, a half-pasted file). */
export function parseServiceAccount(text: string): ServiceAccount | null {
  if (text.length > 20_000) return null;
  let raw: unknown;
  try {
    raw = JSON.parse(text);
  } catch {
    return null;
  }
  if (!raw || typeof raw !== "object") return null;
  const o = raw as Record<string, unknown>;
  const projectId = typeof o["project_id"] === "string" ? o["project_id"].trim() : "";
  const clientEmail = typeof o["client_email"] === "string" ? o["client_email"].trim() : "";
  const privateKey = typeof o["private_key"] === "string" ? o["private_key"] : "";
  if (o["type"] !== "service_account") return null;
  if (!/^[a-z][a-z0-9-]{3,60}$/.test(projectId)) return null;
  if (!/^[A-Za-z0-9._-]+@[A-Za-z0-9.-]+\.gserviceaccount\.com$/.test(clientEmail)) return null;
  if (!privateKey.includes("BEGIN PRIVATE KEY")) return null;
  try {
    crypto.createPrivateKey(privateKey); // a key Node cannot read is no key
  } catch {
    return null;
  }
  return { projectId, clientEmail, privateKey };
}

export type FcmFetch = (url: string, init: { method: string; headers: Record<string, string>; body: string }) => Promise<{ status: number; text(): Promise<string> }>;

let fetcher: FcmFetch | null = null;

/** Test hook: talk to this instead of Google (never call from server code). */
export function setFcmFetchForTests(next: FcmFetch | null): void {
  fetcher = next;
  cache.clear();
}

const realFetch: FcmFetch = async (url, init) => {
  const res = await fetch(url, { ...init, signal: AbortSignal.timeout(8000) });
  return { status: res.status, text: () => res.text() };
};

const b64 = (v: unknown) => Buffer.from(JSON.stringify(v)).toString("base64url");

/** The signed request for an access token (exported for the test: its shape is what Google reads). */
export function signedJwt(sa: ServiceAccount, nowMs: number): string {
  const iat = Math.floor(nowMs / 1000);
  const head = b64({ alg: "RS256", typ: "JWT" });
  const body = b64({ iss: sa.clientEmail, scope: SCOPE, aud: TOKEN_URL, iat, exp: iat + 3600 });
  const sig = crypto.createSign("RSA-SHA256").update(`${head}.${body}`).sign(sa.privateKey).toString("base64url");
  return `${head}.${body}.${sig}`;
}

const cache = new Map<string, { token: string; until: number }>();
const inFlight = new Map<string, Promise<string | null>>();

/** Keyed by the whole key, never by the account's address alone (an address is not secret: another company could name it). */
const cacheKey = (sa: ServiceAccount) => crypto.createHash("sha256").update(`${sa.projectId}\n${sa.clientEmail}\n${sa.privateKey}`).digest("hex");

function accessToken(sa: ServiceAccount, nowMs: number): Promise<string | null> {
  const key = cacheKey(sa);
  const hit = cache.get(key);
  if (hit && hit.until > nowMs) return Promise.resolve(hit.token);
  // a group of phones asks once, not once each
  let pending = inFlight.get(key);
  if (!pending) {
    pending = fetchAccessToken(sa, key, nowMs).finally(() => inFlight.delete(key));
    inFlight.set(key, pending);
  }
  return pending;
}

async function fetchAccessToken(sa: ServiceAccount, key: string, nowMs: number): Promise<string | null> {
  const send = fetcher ?? realFetch;
  const body = new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: signedJwt(sa, nowMs) }).toString();
  const res = await send(TOKEN_URL, { method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" }, body });
  if (res.status !== 200) return null;
  try {
    const json = JSON.parse(await res.text()) as { access_token?: unknown; expires_in?: unknown };
    if (typeof json.access_token !== "string") return null;
    const life = typeof json.expires_in === "number" ? json.expires_in : 3600;
    cache.set(key, { token: json.access_token, until: nowMs + Math.max(60, life - 60) * 1000 });
    return json.access_token;
  } catch {
    return null;
  }
}

export interface PhoneMessage {
  /** «ring» · «missed» · «note» as the live line says them, and «cancel»: the ring is over (the caller hung up or somebody answered) */
  kind: "ring" | "missed" | "note" | "cancel";
  title: string;
  body: string;
  url: string;
  tag: string;
}

/** `sent`; `gone`: the push service no longer knows this phone (the app was removed): forget its address; `failed`: try again with the next message. */
export type FcmResult = "sent" | "gone" | "failed";

/** `owner` is the person the message is for: the app drops a message that is not for the person paired on the phone now (an address the site still holds for the one who left). */
export async function sendToPhone(sa: ServiceAccount, phoneToken: string, message: PhoneMessage, owner: string, nowMs: number = Date.now()): Promise<FcmResult> {
  const send = fetcher ?? realFetch;
  try {
    const access = await accessToken(sa, nowMs);
    if (!access) return "failed";
    const ttl = message.kind === "ring" || message.kind === "cancel" ? "45s" : message.kind === "note" ? "86400s" : "3600s";
    const res = await send(`https://fcm.googleapis.com/v1/projects/${encodeURIComponent(sa.projectId)}/messages:send`, {
      method: "POST",
      headers: { "content-type": "application/json", authorization: `Bearer ${access}` },
      body: JSON.stringify({
        message: {
          token: phoneToken,
          // data only: the app builds what the person sees; a «notification» block would be shown by the system without our call screen
          data: { kind: message.kind, title: message.title.slice(0, 200), body: message.body.slice(0, 400), url: message.url.slice(0, 300), tag: message.tag.slice(0, 120), owner: owner.slice(0, 80), at: String(nowMs) },
          android: { priority: "HIGH", ttl },
        },
      }),
    });
    if (res.status === 200) return "sent";
    if (res.status === 401) cache.delete(cacheKey(sa)); // an access token Google no longer accepts: the next message asks for a new one
    if (res.status === 404) return "gone";
    if (res.status === 400) {
      // only the push service's own «UNREGISTERED» forgets a phone: any other 400 (a wrong key, a malformed message) must not clear a valid address
      const text = await res.text().catch(() => "");
      if (/UNREGISTERED/.test(text)) return "gone";
    }
    return "failed";
  } catch {
    return "failed";
  }
}
