import type { Prisma } from "@prisma/client";
import { db } from "@/server/db";
import { NotFoundError } from "@/server/auth";
import { CALL_TIMINGS_DEFAULT, ringStateOf, timingsOf, withTimings, type CallTimings, type RingState } from "@/lib/call-timings";
import { loadCallFacts, canJoinCall } from "@/server/policy/call";
import { emitRealtime } from "@/server/realtime/emit";
import { hasLine } from "@/server/devices/hub";
import { isOnline } from "@/server/realtime/presence";

/**
 * THE CALLER'S SIDE OF A RING — what the other person's devices have said, read back as one word (`src/lib/call-timings.ts`). A device that starts to ring says so
 * (`markRinging`: the app's own ring, the phone's closed-app ring through its key, the browser's ring); the starter's call detail then reads «عم يرن…». The two
 * times (how long it rings, how long «عم يتصل…» may last) are the company's own numbers.
 */

/** The company's timings, read from its settings (the defaults while it has none). */
export async function callTimings(orgId: string): Promise<CallTimings> {
  const org = await db.organization.findUnique({ where: { id: orgId }, select: { settings: true } });
  return org ? timingsOf(org.settings) : CALL_TIMINGS_DEFAULT;
}

export async function saveCallTimings(orgId: string, actorId: string, next: CallTimings): Promise<CallTimings> {
  await db.$transaction(async (tx) => {
    await tx.$queryRaw`SELECT 1 FROM "Organization" WHERE id = ${orgId} FOR UPDATE`;
    const org = await tx.organization.findUnique({ where: { id: orgId }, select: { settings: true } });
    await tx.organization.update({ where: { id: orgId }, data: { settings: withTimings(org?.settings ?? {}, next) as Prisma.InputJsonValue } });
    await tx.auditLog.create({ data: { action: "calls.timings", actorId, orgId, target: orgId, meta: { ringSeconds: next.ringSeconds, reachSeconds: next.reachSeconds } } });
  });
  return timingsOf({ calls: next });
}

/**
 * One of this person's devices is ringing for this call: the first time, it is written on their seat and the call's screens hear it (`call.changed`), so the
 * caller's «عم يتصل…» becomes «عم يرن…». Quiet for a call that is over, one the person may not join, or one they started themselves.
 */
export async function markRinging(userId: string, callId: string): Promise<boolean> {
  const loaded = await loadCallFacts(userId, callId);
  if (!loaded) throw new NotFoundError("calls.e.not_found");
  const { facts, org } = loaded;
  if (facts.endedAt || facts.startedById === userId) return false;
  if (!canJoinCall(facts, org)) throw new NotFoundError("calls.e.not_found");
  const now = new Date();
  const first = await db.callPerson.updateMany({ where: { callId, userId, ringingAt: null }, data: { ringingAt: now } });
  let wrote = first.count > 0;
  if (!wrote) {
    const seat = await db.callPerson.findUnique({ where: { callId_userId: { callId, userId } }, select: { id: true } });
    if (!seat) {
      // no seat yet (a private call has none until somebody joins): this one is the ring's own
      wrote = await db.callPerson.create({ data: { callId, userId, ringingAt: now } }).then(() => true, () => false);
    }
  }
  if (wrote && facts.conversationId) await emitRealtime(db, facts.orgId, "call.changed", { conversationId: facts.conversationId, callId, userId });
  return wrote;
}

/** Whether some device of this person could hear a ring now: a phone on the line, a phone with a push address, a browser that agreed to be rung, or a screen open. */
export async function reachable(userId: string): Promise<boolean> {
  if (hasLine(userId) || (await isOnline(userId))) return true;
  const [phones, browsers] = await Promise.all([
    db.appDevice.count({ where: { userId, pushToken: { not: null } } }),
    db.pushSubscription.count({ where: { userId } }),
  ]);
  return phones + browsers > 0;
}

/** Whether this person is in another call right now (joined, not ended), other than [exceptCallId]. */
export async function busyElsewhere(userId: string, exceptCallId: string): Promise<boolean> {
  return (await db.callPerson.count({ where: { userId, joinedAt: { not: null }, removedAt: null, callId: { not: exceptCallId }, call: { endedAt: null } } })) > 0;
}

/** The starter's view of a private call: the other person's word. Null for a call that is not a private one, or for anybody but its starter. */
export async function ringStateFor(call: {
  id: string;
  startedAt: Date;
  endedAt: Date | null;
  startedById: string;
  conversationId: string | null;
  orgId: string;
}, kind: "DM" | "GROUP" | "TOPIC" | "MEETING", viewerId: string, endedHow: "declined" | "missed" | "answered" | null, timings: CallTimings): Promise<RingState | null> {
  if (kind !== "DM" || call.startedById !== viewerId || !call.conversationId) return null;
  const other = await db.conversationMember.findFirst({ where: { conversationId: call.conversationId, userId: { not: call.startedById } }, select: { userId: true } });
  if (!other) return null;
  const seat = await db.callPerson.findUnique({ where: { callId_userId: { callId: call.id, userId: other.userId } }, select: { joinedAt: true, ringingAt: true } });
  const ended = !!call.endedAt;
  return ringStateOf({
    answered: !!seat?.joinedAt,
    endedHow,
    ended,
    ageMs: Date.now() - call.startedAt.getTime(),
    ringing: !!seat?.ringingAt,
    busyElsewhere: ended ? false : await busyElsewhere(other.userId, call.id),
    reachable: ended ? false : await reachable(other.userId),
    timings,
  });
}
