import { db } from "@/server/db";
import { ValidationError } from "@/server/auth";
import { log } from "@/server/log";
import { featureOn } from "@/lib/features";
import { deliverToDevices } from "@/server/devices/hub";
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

/** The key of THIS company (a message is sent only through the key of the company it comes from, never another's). */
async function keyFor(orgId: string): Promise<ServiceAccount | null> {
  const row = await db.integration.findUnique({ where: { orgId_type: { orgId, type: "MOBILE_PUSH" } }, select: { connected: true, secretEnc: true } });
  if (!row?.connected || !row.secretEnc) return null;
  const s = decryptSecrets<Partial<ServiceAccount>>(row.secretEnc);
  return s?.projectId && s.clientEmail && s.privateKey ? { projectId: s.projectId, clientEmail: s.clientEmail, privateKey: s.privateKey } : null;
}

const AT_ONCE = 20;

/**
 * Sends one message to every phone of these people that has an address, through the key of the company `orgId` (no company, no key: nobody is woken); answers
 * the people it reached. Only people who are ACTIVE in that company and whose company has the app's connection on are woken. A phone the push service no longer
 * knows is forgotten. The phone dedupes by `tag` (the same ring through the live line and through this push is one call screen).
 */
export async function pushToPhones(userIds: string[], message: PhoneMessage, orgId: string | null): Promise<Set<string>> {
  const reached = new Set<string>();
  if (userIds.length === 0 || !orgId) return reached;
  const devices = await db.appDevice.findMany({ where: { userId: { in: userIds }, pushToken: { not: null } }, select: { id: true, userId: true, pushToken: true } });
  if (devices.length === 0) return reached;
  const sa = await keyFor(orgId);
  if (!sa) return reached;
  const members = await db.organizationMember.findMany({ where: { organizationId: orgId, status: "ACTIVE", userId: { in: [...new Set(devices.map((d) => d.userId))] } }, select: { userId: true, organization: { select: { settings: true } } } });
  const allowed = new Set(members.filter((m) => featureOn(m.organization.settings, "appConnection")).map((m) => m.userId));
  const targets = devices.filter((d) => allowed.has(d.userId));
  // a few at a time: a big group call is not hundreds of requests at once
  for (let i = 0; i < targets.length; i += AT_ONCE) {
    await Promise.all(
      targets.slice(i, i + AT_ONCE).map(async (d) => {
        const result = await sendToPhone(sa, d.pushToken!, message, d.userId);
        if (result === "sent") reached.add(d.userId);
        else if (result === "gone") await db.appDevice.updateMany({ where: { id: d.id, pushToken: d.pushToken }, data: { pushToken: null, pushTokenAt: null } }).catch(() => undefined);
        else log.warn("phone_push.failed", { kind: message.kind });
      }),
    );
  }
  return reached;
}

/** «وقّفت»: the ring of this call is over on these people's phones (the caller hung up, or somebody answered). */
export async function cancelRingOnPhones(userIds: string[], callId: string, orgId: string): Promise<void> {
  const event = { kind: "cancel" as const, title: "", body: "", url: `/calls/${callId}`, tag: `call-${callId}` };
  deliverToDevices(userIds, event); // the phones on a live line stop at once too
  await pushToPhones(userIds, event, orgId);
}

/** The app gives (or renews) its address at the push service, under its own key. Only a plausible token is kept. */
export async function setDevicePushToken(deviceId: string, token: string | null): Promise<void> {
  if (token !== null && !/^[A-Za-z0-9:_\-.]{20,4096}$/.test(token)) throw new ValidationError([{ path: "token", message: "mobilepush.token_invalid" }]);
  await db.$transaction(async (tx) => {
    // one phone, one person: a phone that was paired to somebody else before gives its address to this pairing only (the old person's calls never ring here)
    if (token) await tx.appDevice.updateMany({ where: { pushToken: token, id: { not: deviceId } }, data: { pushToken: null, pushTokenAt: null } });
    await tx.appDevice.update({ where: { id: deviceId }, data: { pushToken: token, pushTokenAt: token ? new Date() : null } });
  });
}
