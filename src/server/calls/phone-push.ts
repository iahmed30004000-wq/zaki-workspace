import { db } from "@/server/db";
import { ValidationError } from "@/server/auth";
import { log } from "@/server/log";
import { decryptSecrets } from "@/server/crypto";
import { getIntegration, upsertIntegration } from "@/server/services/integrations";
import { parseServiceAccount, sendToPhone, type PhoneMessage, type ServiceAccount } from "./fcm";

/**
 * A CLOSED APP IS WOKEN BY A PUSH (the owner's order of 2026-12-16: a call rings in full on a phone whose app is closed or locked).
 * The company's Firebase service-account key lives in the integrations table (`MOBILE_PUSH`): encrypted, write-only (the site shows only the project's name and
 * the service account's address, never the key). A phone's own address at the push service is `AppDevice.pushToken`, sent by the app with its own key.
 * Best effort everywhere: a push service that is down, or a company with no key, never stops a call or a notification.
 */
export interface MobilePushStatus {
  connected: boolean;
  projectId: string | null;
  clientEmail: string | null;
}

export async function mobilePushStatus(orgId: string): Promise<MobilePushStatus> {
  const row = await getIntegration(orgId, "MOBILE_PUSH");
  const config = (row?.config ?? null) as { projectId?: unknown; clientEmail?: unknown } | null;
  if (!row?.connected || !row.secretEnc) return { connected: false, projectId: null, clientEmail: null };
  return {
    connected: true,
    projectId: typeof config?.projectId === "string" ? config.projectId : null,
    clientEmail: typeof config?.clientEmail === "string" ? config.clientEmail : null,
  };
}

/** Keeps the key (for whoever holds `integrations.manage`; the route checks). A file that is not a service-account key is refused with a word, and nothing is stored. */
export async function saveMobilePushKey(orgId: string, text: string): Promise<MobilePushStatus> {
  const sa = parseServiceAccount(text);
  if (!sa) throw new ValidationError([{ path: "serviceAccount", message: "mobilepush.key_invalid" }]);
  await upsertIntegration(orgId, "MOBILE_PUSH", { connected: true, secrets: { ...sa }, config: { projectId: sa.projectId, clientEmail: sa.clientEmail } });
  return { connected: true, projectId: sa.projectId, clientEmail: sa.clientEmail };
}

/** The key is dropped (the row stays, as for every integration that has a history). */
export async function removeMobilePushKey(orgId: string): Promise<void> {
  await upsertIntegration(orgId, "MOBILE_PUSH", { connected: false, secrets: null });
}

/** The key of the first company of these people that has one connected. */
async function keyFor(userIds: string[]): Promise<ServiceAccount | null> {
  const orgs = await db.organizationMember.findMany({ where: { userId: { in: userIds }, status: "ACTIVE" }, select: { organizationId: true } });
  const orgIds = [...new Set(orgs.map((o) => o.organizationId))];
  if (orgIds.length === 0) return null;
  const rows = await db.integration.findMany({ where: { type: "MOBILE_PUSH", connected: true, orgId: { in: orgIds }, secretEnc: { not: null } }, orderBy: { createdAt: "asc" }, select: { secretEnc: true } });
  for (const row of rows) {
    const s = decryptSecrets<Partial<ServiceAccount>>(row.secretEnc);
    if (s?.projectId && s.clientEmail && s.privateKey) return { projectId: s.projectId, clientEmail: s.clientEmail, privateKey: s.privateKey };
  }
  return null;
}

/**
 * Sends one message to every phone of these people that has an address; answers the people it reached. A phone the push service no longer knows is forgotten. The phone dedupes by `tag`
 * (the same ring through the live line and through this push is one call screen).
 */
export async function pushToPhones(userIds: string[], message: PhoneMessage): Promise<Set<string>> {
  const reached = new Set<string>();
  if (userIds.length === 0) return reached;
  const devices = await db.appDevice.findMany({ where: { userId: { in: userIds }, pushToken: { not: null } }, select: { id: true, userId: true, pushToken: true } });
  if (devices.length === 0) return reached;
  const sa = await keyFor(userIds);
  if (!sa) return reached;
  await Promise.all(
    devices.map(async (d) => {
      const result = await sendToPhone(sa, d.pushToken!, message);
      if (result === "sent") reached.add(d.userId);
      else if (result === "gone") await db.appDevice.updateMany({ where: { id: d.id, pushToken: d.pushToken }, data: { pushToken: null, pushTokenAt: null } }).catch(() => undefined);
      else log.warn("phone_push.failed", { kind: message.kind });
    }),
  );
  return reached;
}

/** «وقّفت»: the ring of this call is over on these people's phones (the caller hung up, or somebody answered). */
export async function cancelRingOnPhones(userIds: string[], callId: string): Promise<void> {
  await pushToPhones(userIds, { kind: "cancel", title: "", body: "", url: `/calls/${callId}`, tag: `call-${callId}` });
}

/** The app gives (or renews) its address at the push service, under its own key. Only a plausible token is kept. */
export async function setDevicePushToken(deviceId: string, token: string | null): Promise<void> {
  if (token !== null && !/^[A-Za-z0-9:_\-.]{20,4096}$/.test(token)) throw new ValidationError([{ path: "token", message: "mobilepush.token_invalid" }]);
  await db.appDevice.update({ where: { id: deviceId }, data: { pushToken: token, pushTokenAt: token ? new Date() : null } });
}
