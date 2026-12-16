import crypto from "node:crypto";
import webpush from "web-push";
import { db } from "@/server/db";
import { appUrl } from "@/server/env";
import { log } from "@/server/log";
import { deliverToDevices } from "@/server/devices/hub";
import { pushToPhones } from "./phone-push";
import { notifyOn, readChatPrefs } from "@/lib/chat/prefs";

/**
 * RINGING WHEN THE SITE IS CLOSED — Web Push (the owner's «اشعار بالمكالمة او رنين»). The browser's own push service
 * (Google's for Chrome and Android, Apple's for Safari) carries one short message — «فلان عم يرنّ عليك» or a missed
 * call — to the service worker (public/sw.js), which shows it and opens the call on a tap. Nothing else crosses it.
 *
 * The keys (VAPID) need no new setting: they are derived from the server's own secret (ENCRYPTION_KEY, else
 * AUTH_SECRET), the same on every start. VAPID_PUBLIC_KEY / VAPID_PRIVATE_KEY in the environment override them.
 * Changing the secret changes the keys; the browsers then subscribe again by themselves (push-client.ts compares).
 */

export interface PushKeys {
  publicKey: string;
  privateKey: string;
}

/** The P-256 key pair of this server, from its secret (or the environment), base64url like the browsers want. */
export function vapidKeys(source: NodeJS.ProcessEnv = process.env): PushKeys {
  const pub = (source["VAPID_PUBLIC_KEY"] ?? "").trim();
  const priv = (source["VAPID_PRIVATE_KEY"] ?? "").trim();
  if (pub && priv) return { publicKey: pub, privateKey: priv };
  const secret = (source["ENCRYPTION_KEY"] ?? "").trim() || (source["AUTH_SECRET"] ?? "").trim();
  if (!secret) throw new Error("vapid keys: no ENCRYPTION_KEY or AUTH_SECRET to derive them from");
  for (let round = 0; round < 8; round++) {
    const scalar = Buffer.from(crypto.hkdfSync("sha256", secret, "zaki-workspace", `web-push-vapid-${round}`, 32));
    try {
      const ecdh = crypto.createECDH("prime256v1");
      ecdh.setPrivateKey(scalar);
      return { publicKey: ecdh.getPublicKey().toString("base64url"), privateKey: scalar.toString("base64url") };
    } catch {
      // the scalar fell outside the curve's range (about one chance in 2^32): the next round takes another
    }
  }
  throw new Error("vapid keys: could not derive a key pair");
}

export interface PushMessage {
  /** «ring»: somebody is ringing; «missed»: nobody answered; «note»: one of the bell's notifications; «cancel»: the ring is over (the caller hung up, or somebody answered) */
  kind: "ring" | "missed" | "note" | "cancel";
  title: string;
  body: string;
  /** the page a tap opens */
  url: string;
  /** one notification per call: a second ring replaces the first */
  tag: string;
  /** the company the message comes from: a phone is woken only with THAT company's push key (none given: no phone push) */
  orgId?: string | null;
}

type Sender = (sub: { endpoint: string; keys: { p256dh: string; auth: string } }, payload: string, options: webpush.RequestOptions) => Promise<{ statusCode: number }>;

let sender: Sender | null = null;

/** Test hook: send through this instead of the real push services (never call from server code). */
export function setPushSenderForTests(next: Sender | null): void {
  sender = next;
}

/**
 * Sends one message to every browser these people subscribed. Best effort: a push service that is down never stops a
 * call; a browser the service no longer knows (404 / 410) is forgotten.
 */
export async function pushTo(userIds: string[], message: PushMessage): Promise<void> {
  // «cancel» goes to the browsers only (the phones' apps have their own cancel, `cancelRingOnPhones`), whatever the person chose about calls: a ring that was shown must be able to stop
  if (message.kind === "cancel") return pushToBrowsers(userIds, message);
  // C4.1: a person who switched «المكالمات» off in their own settings is not rung or told of a missed call when the site is closed (the live ring in an open tab is
  // not a push and is not touched)
  if (message.kind === "ring" || message.kind === "missed") userIds = await withCallsOn(userIds);
  if (userIds.length === 0) return;
  // the Android app's live line first (src/server/devices/hub.ts): a ring or a note reaches the phone as its own full-screen call or notification
  const onPhone = deliverToDevices(userIds, { kind: message.kind, title: message.title, body: message.body, url: message.url, tag: message.tag });
  // and the closed app: a high-priority push wakes it (the phone dedupes by tag, so the open live line and this push are one call screen). Best effort, never a reason to stop.
  const [woken, all] = await Promise.all([
    pushToPhones(userIds, { kind: message.kind, title: message.title, body: message.body, url: message.url, tag: message.tag }, message.orgId ?? null).catch((err) => {
      log.warn("push.phones_failed", { message: err instanceof Error ? err.message : String(err) });
      return new Set<string>();
    }),
    db.pushSubscription.findMany({ where: { userId: { in: userIds } }, select: { id: true, userId: true, endpoint: true, p256dh: true, auth: true, userAgent: true } }),
  ]);
  // the phones reached by a push show it themselves, like those on a live line: the Android browser of the same person stays quiet
  for (const id of woken) onPhone.add(id);
  // while the app is connected it shows the message itself: the browser of the same phone (an Android one) stays quiet, so nothing shows twice.
  // Laptops, other browsers and a phone whose app is not connected are reached by Web Push as before.
  const subs = all.filter((s) => !(onPhone.has(s.userId) && /android/i.test(s.userAgent ?? "")));
  await sendToSubs(subs, message);
}

type Sub = { id: string; endpoint: string; p256dh: string; auth: string };

/** The ring is over: every browser of these people closes the ring it shows (the tab need not be open). Best effort. */
async function pushToBrowsers(userIds: string[], message: PushMessage): Promise<void> {
  if (userIds.length === 0) return;
  const subs = await db.pushSubscription.findMany({ where: { userId: { in: userIds } }, select: { id: true, endpoint: true, p256dh: true, auth: true } });
  await sendToSubs(subs, message);
}

/** One message to these browsers (the keys, the urgency and the forgetting of a browser the service no longer knows). */
async function sendToSubs(subs: Sub[], message: PushMessage): Promise<void> {
  if (subs.length === 0) return;
  let keys: PushKeys;
  try {
    keys = vapidKeys();
  } catch (err) {
    log.warn("push.no_keys", { message: err instanceof Error ? err.message : String(err) });
    return;
  }
  const options: webpush.RequestOptions = {
    vapidDetails: { subject: appUrl().startsWith("https://") ? appUrl() : "mailto:calls@zakiai.io", publicKey: keys.publicKey, privateKey: keys.privateKey },
    // a ring is worth nothing a minute later; a note still matters the next day
    TTL: message.kind === "ring" || message.kind === "cancel" ? 45 : message.kind === "note" ? 86400 : 3600,
    urgency: message.kind === "ring" || message.kind === "cancel" ? "high" : "normal",
  };
  const payload = JSON.stringify(message);
  const send: Sender = sender ?? ((sub, body, opts) => webpush.sendNotification(sub, body, opts));
  await Promise.all(
    subs.map(async (s) => {
      try {
        await send({ endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } }, payload, options);
        await db.pushSubscription.update({ where: { id: s.id }, data: { lastUsedAt: new Date() } });
      } catch (err) {
        const status = (err as { statusCode?: number }).statusCode;
        if (status === 404 || status === 410) await db.pushSubscription.delete({ where: { id: s.id } }).catch(() => undefined);
        else log.warn("push.failed", { status, message: err instanceof Error ? err.message : String(err) });
      }
    }),
  );
}

/** The people among `userIds` who have not switched calls off (`User.chatPrefs.notifications.calls.on`). */
async function withCallsOn(userIds: string[]): Promise<string[]> {
  if (userIds.length === 0) return userIds;
  try {
    const rows = await db.user.findMany({ where: { id: { in: userIds } }, select: { id: true, chatPrefs: true } });
    const off = new Set(rows.filter((row) => !notifyOn(readChatPrefs(row.chatPrefs), "calls")).map((row) => row.id));
    return off.size === 0 ? userIds : userIds.filter((id) => !off.has(id));
  } catch (err) {
    // a failed read of the choices never stops a ring: everybody is rung, as before this step
    log.warn("push.prefs_failed", { message: err instanceof Error ? err.message : String(err) });
    return userIds;
  }
}

/** This browser of this person agrees to be rung (one row per browser; a browser that changed hands moves). */
export async function subscribe(userId: string, sub: { endpoint: string; p256dh: string; auth: string; userAgent?: string | null }): Promise<void> {
  const userAgent = sub.userAgent ? sub.userAgent.slice(0, 300) : null;
  await db.pushSubscription.upsert({
    where: { endpoint: sub.endpoint },
    create: { userId, endpoint: sub.endpoint, p256dh: sub.p256dh, auth: sub.auth, userAgent },
    update: { userId, p256dh: sub.p256dh, auth: sub.auth, userAgent },
  });
}

/** This browser no longer wants to be rung. Only its own person removes it. */
export async function unsubscribe(userId: string, endpoint: string): Promise<void> {
  await db.pushSubscription.deleteMany({ where: { endpoint, userId } });
}

/** C4.1 «الأجهزة»: the browsers this person allowed to receive notifications (never the keys: the address and the keys stay on the server). */
export async function listSubscriptions(userId: string): Promise<{ id: string; userAgent: string | null; createdAt: Date; lastUsedAt: Date | null }[]> {
  return db.pushSubscription.findMany({ where: { userId }, orderBy: { createdAt: "desc" }, select: { id: true, userAgent: true, createdAt: true, lastUsedAt: true } });
}

/** C4.1 «افصل»: removes ONE of the person's own browsers by its id. Somebody else's id (or one that does not exist) removes nothing and answers false. */
export async function removeSubscription(userId: string, id: string): Promise<boolean> {
  return (await db.pushSubscription.deleteMany({ where: { id, userId } })).count > 0;
}
