import { Prisma } from "@prisma/client";
import { db } from "@/server/db";
import { emitRealtime } from "@/server/realtime/emit";
import { reportDmTwins, type DmRow } from "@/server/chat/dm-twins";
import { ValidationError } from "@/server/auth";

/**
 * «دمج المحادثات الخاصة المكررة» — two people, one private chat. The OWNER's order of 2026-12-05 («نفّذ»), after the report of `dm-twins` listed the doubles.
 *
 * The rules (docs/app/DM-MERGE-PLAN is the owner's text; this is the code):
 *  - The OLDEST chat of the pair stays («the keeper»); every other one («the twin») is emptied into it.
 *  - NOTHING is deleted. A message keeps its id, author, time and everything tied to it (files, reactions, replies, tasks, reminders); only its `conversationId`
 *    changes, so it falls into place by time. Calls, scheduled messages, search vectors and an empty whiteboard follow. The twin row stays: archived, closed, with no key
 *    and no members (a DM is listed through its members), so it is out of every list and nothing opens it by mistake.
 *  - Each person's own state is merged so that nothing hides a message from them: the read mark that never loses an unread one, a pin or a mute of either chat
 *    holds, an archive holds only when both were archived.
 *  - One transaction per twin, under row locks, checked before it commits (a mismatch rolls everything back). The way back is written in the same transaction
 *    (`AuditLog` row `chat.dm_merged`, ids and old values only, never a message text) and `undoDmMerge` reads it.
 *  - A dry run is the default of the script (`scripts/merge-dm-twins.ts`); only `--apply` writes.
 */

/** A call that started this recently and has no end is a live call: its pair is not touched. */
export const LIVE_CALL_MS = 12 * 60 * 60 * 1000;

// ───────────────────────────────────────── pure rules ─────────────────────────────────────────

export interface MemberState {
  lastReadAt: Date;
  lastDeliveredAt: Date | null;
  mutedUntil: Date | null;
  pinnedAt: Date | null;
  archivedAt: Date | null;
  markedUnread: boolean;
}

const later = (a: Date | null, b: Date | null): Date | null => (a && b ? (a > b ? a : b) : (a ?? b));
const earlier = (a: Date | null, b: Date | null): Date | null => (a && b ? (a < b ? a : b) : (a ?? b));

/** The two read marks of one person: the candidates for the merged chat. `countAfter(mark)` is how many messages of others the merged chat holds after it. */
export function pickReadMark(a: Date, b: Date, unreadSum: number, countAfter: (mark: Date) => number): Date {
  const high = a > b ? a : b;
  const low = a > b ? b : a;
  // the later mark when it loses no unread message (it hides none), else the earlier one
  return countAfter(high) >= unreadSum ? high : low;
}

/** One person's rows of the two chats as ONE row. `readMark` comes from `pickReadMark`. */
export function mergeMemberState(keeper: MemberState, twin: MemberState, readMark: Date): MemberState {
  return {
    lastReadAt: readMark,
    lastDeliveredAt: later(keeper.lastDeliveredAt, twin.lastDeliveredAt),
    mutedUntil: later(keeper.mutedUntil, twin.mutedUntil),
    pinnedAt: earlier(keeper.pinnedAt, twin.pinnedAt),
    archivedAt: keeper.archivedAt && twin.archivedAt ? earlier(keeper.archivedAt, twin.archivedAt) : null,
    markedUnread: keeper.markedUnread || twin.markedUnread,
  };
}

/** A JSON value with every id `from` in an array of ids put to `to` (the first place kept, no duplicate). Anything else is returned as it was. */
export function swapId<T>(value: T, from: string, to: string): T {
  if (Array.isArray(value)) {
    if (value.some((x) => x === from)) {
      const seen = new Set<unknown>();
      return value.map((x) => (x === from ? to : x)).filter((x) => (typeof x === "string" ? (seen.has(x) ? false : (seen.add(x), true)) : true)) as T;
    }
    return value.map((x) => swapId(x, from, to)) as T;
  }
  if (value && typeof value === "object") {
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(value as Record<string, unknown>)) out[k] = swapId(v, from, to);
    return out as T;
  }
  return value;
}

/** An old notification link into the twin, pointed at the keeper (the rest of the link, a message anchor included, stays). */
export function swapLink(url: string, from: string, to: string): string {
  const head = `/chat/${from}`;
  return url === head || url.startsWith(`${head}?`) || url.startsWith(`${head}#`) || url.startsWith(`${head}/`) ? `/chat/${to}${url.slice(head.length)}` : url;
}

// ───────────────────────────────────────── the plan (read only) ─────────────────────────────────────────

export interface ChatFacts {
  id: string;
  space: string;
  messages: number;
  liveMessages: number;
  pinnedMessages: number;
  attachments: number;
  calls: number;
  scheduled: number;
  vectors: number;
  hasBoard: boolean;
  createdAt: Date;
}

export interface PersonPlan {
  userId: string;
  unreadKeeper: number;
  unreadTwin: number;
  /** the unread number the merged chat will show */
  unreadAfter: number;
  /** a difference the person's two chats had that the merge settled (so the owner sees it): machine keys `dm_merge.n.*` */
  notes: string[];
}

export interface MergePlan {
  orgId: string;
  keeper: ChatFacts;
  twin: ChatFacts;
  people: [PersonPlan, PersonPlan];
  /** places that name the twin: how many rows each rewrite will touch */
  rewrites: { orders: number; prefs: number; notifications: number };
  /** machine keys (`dm_merge.b.*`, each has its Arabic sentence): the merge is refused while this is not empty */
  blockers: string[];
}

async function facts(row: DmRow): Promise<ChatFacts> {
  const id = row.id;
  const [messages, liveMessages, pinnedMessages, attachments, calls, scheduled, vectors, board] = await Promise.all([
    db.chatMessage.count({ where: { conversationId: id } }),
    db.chatMessage.count({ where: { conversationId: id, deletedAt: null } }),
    db.chatMessage.count({ where: { conversationId: id, pinned: true, deletedAt: null } }),
    db.messageAttachment.count({ where: { message: { conversationId: id } } }),
    db.call.count({ where: { conversationId: id } }),
    db.scheduledChatMessage.count({ where: { conversationId: id } }),
    db.searchEmbedding.count({ where: { conversationId: id } }),
    db.whiteboard.count({ where: { conversationId: id } }),
  ]);
  return { id, space: row.spaceName ?? "—", messages, liveMessages, pinnedMessages, attachments, calls, scheduled, vectors, hasBoard: board > 0, createdAt: row.createdAt };
}

/** What a person has unread in these chats after a read mark (the list's own rule: others' messages, not deleted, not a system line). */
async function unreadAfter(client: Prisma.TransactionClient | typeof db, conversationIds: string[], userId: string, mark: Date): Promise<number> {
  return client.chatMessage.count({ where: { conversationId: { in: conversationIds }, authorId: { not: userId }, deletedAt: null, kind: { not: "SYSTEM" }, createdAt: { gt: mark } } });
}

async function personPlan(client: Prisma.TransactionClient | typeof db, keeperId: string, twinId: string, userId: string): Promise<{ plan: PersonPlan; keeper: MemberState | null; twin: MemberState | null; readMark: Date | null }> {
  const [k, t] = await Promise.all([
    client.conversationMember.findUnique({ where: { conversationId_userId: { conversationId: keeperId, userId } }, select: { lastReadAt: true, lastDeliveredAt: true, mutedUntil: true, pinnedAt: true, archivedAt: true, markedUnread: true } }),
    client.conversationMember.findUnique({ where: { conversationId_userId: { conversationId: twinId, userId } }, select: { lastReadAt: true, lastDeliveredAt: true, mutedUntil: true, pinnedAt: true, archivedAt: true, markedUnread: true } }),
  ]);
  const unreadKeeper = k ? await unreadAfter(client, [keeperId], userId, k.lastReadAt) : 0;
  const unreadTwin = t ? await unreadAfter(client, [twinId], userId, t.lastReadAt) : 0;
  const notes: string[] = [];
  if (!k && !t) return { plan: { userId, unreadKeeper, unreadTwin, unreadAfter: 0, notes }, keeper: null, twin: null, readMark: null };
  const kState = k ?? t!;
  const tState = t ?? k!;
  // the counts of the merged chat are read from both chats' messages while they are still apart
  const counts = new Map<number, number>();
  const countAfter = (mark: Date) => counts.get(mark.getTime()) ?? 0;
  for (const mark of [kState.lastReadAt, tState.lastReadAt]) counts.set(mark.getTime(), await unreadAfter(client, [keeperId, twinId], userId, mark));
  const readMark = pickReadMark(kState.lastReadAt, tState.lastReadAt, unreadKeeper + unreadTwin, countAfter);
  if (kState.mutedUntil && !tState.mutedUntil) notes.push("dm_merge.n.muted_keeper");
  if (!kState.mutedUntil && tState.mutedUntil) notes.push("dm_merge.n.muted_twin");
  if (Boolean(kState.pinnedAt) !== Boolean(tState.pinnedAt)) notes.push("dm_merge.n.pinned");
  if (Boolean(kState.archivedAt) !== Boolean(tState.archivedAt)) notes.push("dm_merge.n.archived");
  return { plan: { userId, unreadKeeper, unreadTwin, unreadAfter: counts.get(readMark.getTime()) ?? 0, notes }, keeper: k, twin: t, readMark };
}

/** Reads everything and writes nothing: one plan per twin (a pair with three chats gives two plans, both into the oldest). `orgId` limits it to one company. */
export async function planDmMerges(opts: { orgId?: string; keeperIds?: readonly string[] } = {}): Promise<MergePlan[]> {
  const report = await reportDmTwins(opts.orgId);
  const plans: MergePlan[] = [];
  for (const pair of report.pairs) {
    const [keeperRow, ...twinRows] = pair.rows;
    if (!keeperRow) continue;
    if (opts.keeperIds && !opts.keeperIds.includes(keeperRow.id)) continue;
    for (const twinRow of twinRows) plans.push(await planOne(pair.orgId, pair.pair, keeperRow, twinRow));
  }
  return plans;
}

async function planOne(orgId: string, pair: [string, string], keeperRow: DmRow, twinRow: DmRow): Promise<MergePlan> {
  const [keeper, twin, a, b] = await Promise.all([facts(keeperRow), facts(twinRow), personPlan(db, keeperRow.id, twinRow.id, pair[0]), personPlan(db, keeperRow.id, twinRow.id, pair[1])]);
  const blockers = await blockersOf(db, orgId, pair, keeperRow.id, twinRow.id);
  const [orderRows, prefRows, notificationRows] = await Promise.all([
    db.userChatOrder.findMany({ where: { orgId, userId: { in: pair } }, select: { order: true } }),
    db.user.findMany({ where: { id: { in: pair } }, select: { chatPrefs: true } }),
    db.notification.findMany({ where: { userId: { in: pair }, linkUrl: { startsWith: `/chat/${twinRow.id}` } }, select: { linkUrl: true } }),
  ]);
  const names = (v: unknown) => JSON.stringify(v ?? null).includes(`"${twinRow.id}"`);
  const orders = orderRows.filter((o) => names(o.order)).length;
  const prefs = prefRows.filter((u) => names(u.chatPrefs)).length;
  return { orgId, keeper, twin, people: [a.plan, b.plan], rewrites: { orders, prefs, notifications: notificationRows.filter((n) => n.linkUrl && swapLink(n.linkUrl, twinRow.id, keeperRow.id) !== n.linkUrl).length }, blockers };
}

async function blockersOf(client: Prisma.TransactionClient | typeof db, orgId: string, pair: [string, string], keeperId: string, twinId: string): Promise<string[]> {
  const out: string[] = [];
  const rows = await client.conversation.findMany({ where: { id: { in: [keeperId, twinId] } }, select: { id: true, orgId: true, kind: true, archivedAt: true, members: { select: { userId: true } } } });
  if (rows.length !== 2) out.push("dm_merge.b.gone");
  for (const r of rows) {
    if (r.orgId !== orgId || r.kind !== "DM") out.push("dm_merge.b.other_company");
    if (r.archivedAt) out.push("dm_merge.b.archived");
    const ids = [...new Set(r.members.map((m) => m.userId))].sort();
    if (ids.length !== 2 || ids[0] !== [...pair].sort()[0] || ids[1] !== [...pair].sort()[1]) out.push("dm_merge.b.not_two");
  }
  const live = await client.call.count({ where: { conversationId: { in: [keeperId, twinId] }, endedAt: null, startedAt: { gt: new Date(Date.now() - LIVE_CALL_MS) } } });
  if (live > 0) out.push("dm_merge.b.live_call");
  return [...new Set(out)];
}

// ───────────────────────────────────────── the merge ─────────────────────────────────────────

export interface MergeRecord {
  keeperId: string;
  twinId: string;
  orgId: string;
  pair: [string, string];
  messageIds: string[];
  callIds: string[];
  scheduledIds: string[];
  vectorIds: string[];
  boardId: string | null;
  keeperMembers: Array<{ userId: string; old: Record<string, string | boolean | null> }>;
  twinMembers: Array<{ userId: string; old: Record<string, string | boolean | null> }>;
  orders: Array<{ id: string; old: Prisma.JsonValue }>;
  prefs: Array<{ userId: string; old: Prisma.JsonValue | null }>;
  notifications: Array<{ id: string; old: string }>;
  keeperOld: { lastMessageAt: string | null };
  twinOld: { dmKey: string | null; archivedAt: string | null; closedAt: string | null; lastMessageAt: string | null };
}

const iso = (d: Date | null | undefined): string | null => (d ? d.toISOString() : null);
const memberOld = (m: { userId: string } & MemberState): Record<string, string | boolean | null> => ({ lastReadAt: iso(m.lastReadAt), lastDeliveredAt: iso(m.lastDeliveredAt), mutedUntil: iso(m.mutedUntil), pinnedAt: iso(m.pinnedAt), archivedAt: iso(m.archivedAt), markedUnread: m.markedUnread });
const MEMBER_SELECT = { userId: true, lastReadAt: true, lastDeliveredAt: true, mutedUntil: true, pinnedAt: true, archivedAt: true, markedUnread: true } as const;

/** Empties the twin of the plan into its keeper, in one transaction. Throws (and changes nothing) on any blocker or mismatch. Returns the id of the `AuditLog` row that undoes it. */
export async function applyDmMerge(plan: Pick<MergePlan, "orgId" | "keeper" | "twin">, actorId: string | null = null): Promise<{ auditId: string; moved: number }> {
  const keeperId = plan.keeper.id;
  const twinId = plan.twin.id;
  return db.$transaction(
    async (tx) => {
      // the two rows, in id order, so two merges can never wait on each other
      await tx.$queryRaw`SELECT id FROM "Conversation" WHERE id IN (${keeperId}, ${twinId}) ORDER BY id FOR UPDATE`;
      const members = await tx.conversationMember.findMany({ where: { conversationId: { in: [keeperId, twinId] } }, select: { userId: true } });
      const pair = [...new Set(members.map((m) => m.userId))].sort() as string[];
      if (pair.length !== 2) throw new ValidationError([{ path: "pair", message: "dm_merge.b.not_two" }]);
      const blockers = await blockersOf(tx, plan.orgId, [pair[0]!, pair[1]!], keeperId, twinId);
      if (blockers.length) throw new ValidationError(blockers.map((message) => ({ path: "pair", message })));

      const [messages, calls, scheduled, vectors, twinBoard, keeperBoard, keeperRow, twinRow] = await Promise.all([
        tx.chatMessage.findMany({ where: { conversationId: twinId }, select: { id: true } }),
        tx.call.findMany({ where: { conversationId: twinId }, select: { id: true } }),
        tx.scheduledChatMessage.findMany({ where: { conversationId: twinId }, select: { id: true } }),
        tx.searchEmbedding.findMany({ where: { conversationId: twinId }, select: { id: true } }),
        tx.whiteboard.findUnique({ where: { conversationId: twinId }, select: { id: true } }),
        tx.whiteboard.findUnique({ where: { conversationId: keeperId }, select: { id: true } }),
        tx.conversation.findUniqueOrThrow({ where: { id: keeperId }, select: { lastMessageAt: true } }),
        tx.conversation.findUniqueOrThrow({ where: { id: twinId }, select: { dmKey: true, archivedAt: true, closedAt: true, lastMessageAt: true } }),
      ]);
      const keeperBefore = await tx.chatMessage.count({ where: { conversationId: keeperId } });

      // each person: the merged row, decided while the two chats are still apart
      const record: MergeRecord = {
        keeperId, twinId, orgId: plan.orgId, pair: [pair[0]!, pair[1]!],
        messageIds: messages.map((m) => m.id), callIds: calls.map((c) => c.id), scheduledIds: scheduled.map((s) => s.id), vectorIds: vectors.map((v) => v.id),
        boardId: twinBoard && !keeperBoard ? twinBoard.id : null,
        keeperMembers: [], twinMembers: [], orders: [], prefs: [], notifications: [],
        keeperOld: { lastMessageAt: iso(keeperRow.lastMessageAt) },
        twinOld: { dmKey: twinRow.dmKey, archivedAt: iso(twinRow.archivedAt), closedAt: iso(twinRow.closedAt), lastMessageAt: iso(twinRow.lastMessageAt) },
      };
      const merged: Array<{ userId: string; keeperHad: boolean; state: MemberState }> = [];
      for (const userId of record.pair) {
        const p = await personPlan(tx, keeperId, twinId, userId);
        const [k, t] = await Promise.all([
          tx.conversationMember.findUnique({ where: { conversationId_userId: { conversationId: keeperId, userId } }, select: MEMBER_SELECT }),
          tx.conversationMember.findUnique({ where: { conversationId_userId: { conversationId: twinId, userId } }, select: MEMBER_SELECT }),
        ]);
        if (k) record.keeperMembers.push({ userId, old: memberOld(k) });
        if (t) record.twinMembers.push({ userId, old: memberOld(t) });
        if (!p.keeper && !p.twin) continue;
        const state = mergeMemberState(p.keeper ?? p.twin!, p.twin ?? p.keeper!, p.readMark!);
        merged.push({ userId, keeperHad: !!k, state });
      }

      // 1 · everything of the twin goes to the keeper
      await tx.chatMessage.updateMany({ where: { id: { in: record.messageIds } }, data: { conversationId: keeperId } });
      await tx.call.updateMany({ where: { id: { in: record.callIds } }, data: { conversationId: keeperId } });
      await tx.scheduledChatMessage.updateMany({ where: { id: { in: record.scheduledIds } }, data: { conversationId: keeperId } });
      await tx.searchEmbedding.updateMany({ where: { id: { in: record.vectorIds } }, data: { conversationId: keeperId } });
      if (record.boardId) await tx.whiteboard.update({ where: { id: record.boardId }, data: { conversationId: keeperId } });

      // 2 · each person's own state, as one row on the keeper
      for (const m of merged) {
        if (m.keeperHad) await tx.conversationMember.update({ where: { conversationId_userId: { conversationId: keeperId, userId: m.userId } }, data: m.state });
        else await tx.conversationMember.create({ data: { conversationId: keeperId, userId: m.userId, ...m.state } });
      }
      const newest = await tx.chatMessage.aggregate({ where: { conversationId: keeperId, deletedAt: null }, _max: { createdAt: true } });
      await tx.conversation.update({ where: { id: keeperId }, data: { lastMessageAt: newest._max.createdAt } });

      // 3 · what names the twin by its id
      for (const o of await tx.userChatOrder.findMany({ where: { orgId: plan.orgId, userId: { in: record.pair } }, select: { id: true, order: true } })) {
        const next = swapId(o.order, twinId, keeperId);
        if (JSON.stringify(next) === JSON.stringify(o.order)) continue;
        record.orders.push({ id: o.id, old: o.order });
        await tx.userChatOrder.update({ where: { id: o.id }, data: { order: next as Prisma.InputJsonValue } });
      }
      for (const u of await tx.user.findMany({ where: { id: { in: record.pair } }, select: { id: true, chatPrefs: true } })) {
        if (u.chatPrefs === null) continue;
        const next = swapId(u.chatPrefs, twinId, keeperId);
        if (JSON.stringify(next) === JSON.stringify(u.chatPrefs)) continue;
        record.prefs.push({ userId: u.id, old: u.chatPrefs });
        await tx.user.update({ where: { id: u.id }, data: { chatPrefs: next as Prisma.InputJsonValue } });
      }
      for (const n of await tx.notification.findMany({ where: { userId: { in: record.pair }, linkUrl: { startsWith: `/chat/${twinId}` } }, select: { id: true, linkUrl: true } })) {
        if (!n.linkUrl) continue;
        const next = swapLink(n.linkUrl, twinId, keeperId);
        if (next === n.linkUrl) continue;
        record.notifications.push({ id: n.id, old: n.linkUrl });
        await tx.notification.update({ where: { id: n.id }, data: { linkUrl: next } });
      }

      // 4 · the twin: kept for the record, out of every list (a private chat is listed through its people)
      await tx.conversationMember.deleteMany({ where: { conversationId: twinId } });
      const now = new Date();
      await tx.conversation.update({ where: { id: twinId }, data: { dmKey: null, archivedAt: now, closedAt: row0(twinRow.closedAt, now), lastMessageAt: null } });

      // 5 · checked before it commits: nothing lost, nothing left behind
      const keeperAfter = await tx.chatMessage.count({ where: { conversationId: keeperId } });
      const twinAfter = await tx.chatMessage.count({ where: { conversationId: twinId } });
      if (keeperAfter !== keeperBefore + record.messageIds.length || twinAfter !== 0) throw new Error("dm_merge.count_mismatch");
      if ((await tx.conversationMember.count({ where: { conversationId: keeperId } })) !== 2) throw new Error("dm_merge.members_mismatch");

      const audit = await tx.auditLog.create({ data: { orgId: plan.orgId, actorId, action: "chat.dm_merged", target: twinId, conversationId: keeperId, meta: record as unknown as Prisma.InputJsonValue } });
      for (const userId of record.pair) {
        await emitRealtime(tx, plan.orgId, "conversation.changed", { conversationId: keeperId, userId });
        await emitRealtime(tx, plan.orgId, "membership.changed", { conversationId: twinId, userId });
      }
      return { auditId: audit.id, moved: record.messageIds.length };
    },
    { timeout: 60_000, maxWait: 20_000 },
  );
}

const row0 = (closed: Date | null, now: Date): Date => closed ?? now;

/** Puts one merge back exactly as the `AuditLog` row says: the same messages, calls and so on return to the twin, the old values return. What was written to the keeper afterwards stays there. */
export async function undoDmMerge(auditId: string, actorId: string | null = null, orgId?: string): Promise<{ moved: number }> {
  return db.$transaction(
    async (tx) => {
      const log = await tx.auditLog.findUnique({ where: { id: auditId }, select: { action: true, meta: true, orgId: true } });
      if (!log || log.action !== "chat.dm_merged" || !log.orgId || (orgId && log.orgId !== orgId)) throw new ValidationError([{ path: "auditId", message: "dm_merge.no_such_merge" }]);
      const done = await tx.auditLog.count({ where: { action: "chat.dm_unmerged", target: auditId } });
      if (done > 0) throw new ValidationError([{ path: "auditId", message: "dm_merge.already_undone" }]);
      const r = log.meta as unknown as MergeRecord;
      await tx.$queryRaw`SELECT id FROM "Conversation" WHERE id IN (${r.keeperId}, ${r.twinId}) ORDER BY id FOR UPDATE`;
      await tx.chatMessage.updateMany({ where: { id: { in: r.messageIds }, conversationId: r.keeperId }, data: { conversationId: r.twinId } });
      await tx.call.updateMany({ where: { id: { in: r.callIds } }, data: { conversationId: r.twinId } });
      await tx.scheduledChatMessage.updateMany({ where: { id: { in: r.scheduledIds } }, data: { conversationId: r.twinId } });
      await tx.searchEmbedding.updateMany({ where: { id: { in: r.vectorIds } }, data: { conversationId: r.twinId } });
      if (r.boardId) await tx.whiteboard.update({ where: { id: r.boardId }, data: { conversationId: r.twinId } });
      const asDates = (old: Record<string, string | boolean | null>) => ({
        lastReadAt: new Date(old["lastReadAt"] as string),
        lastDeliveredAt: old["lastDeliveredAt"] ? new Date(old["lastDeliveredAt"] as string) : null,
        mutedUntil: old["mutedUntil"] ? new Date(old["mutedUntil"] as string) : null,
        pinnedAt: old["pinnedAt"] ? new Date(old["pinnedAt"] as string) : null,
        archivedAt: old["archivedAt"] ? new Date(old["archivedAt"] as string) : null,
        markedUnread: old["markedUnread"] === true,
      });
      for (const m of r.keeperMembers) await tx.conversationMember.update({ where: { conversationId_userId: { conversationId: r.keeperId, userId: m.userId } }, data: asDates(m.old) });
      for (const m of r.twinMembers) await tx.conversationMember.create({ data: { conversationId: r.twinId, userId: m.userId, ...asDates(m.old) } });
      for (const o of r.orders) await tx.userChatOrder.update({ where: { id: o.id }, data: { order: o.old as Prisma.InputJsonValue } });
      for (const p of r.prefs) await tx.user.update({ where: { id: p.userId }, data: { chatPrefs: (p.old ?? Prisma.DbNull) as Prisma.InputJsonValue } });
      for (const n of r.notifications) await tx.notification.update({ where: { id: n.id }, data: { linkUrl: n.old } });
      await tx.conversation.update({ where: { id: r.keeperId }, data: { lastMessageAt: r.keeperOld.lastMessageAt ? new Date(r.keeperOld.lastMessageAt) : null } });
      // the keeper's newest message may now be older than what was merged in, and may be newer than before (a message sent after): the newest live one decides
      const newest = await tx.chatMessage.aggregate({ where: { conversationId: r.keeperId, deletedAt: null }, _max: { createdAt: true } });
      await tx.conversation.update({ where: { id: r.keeperId }, data: { lastMessageAt: newest._max.createdAt } });
      const twinNewest = await tx.chatMessage.aggregate({ where: { conversationId: r.twinId, deletedAt: null }, _max: { createdAt: true } });
      await tx.conversation.update({ where: { id: r.twinId }, data: { dmKey: r.twinOld.dmKey, archivedAt: r.twinOld.archivedAt ? new Date(r.twinOld.archivedAt) : null, closedAt: r.twinOld.closedAt ? new Date(r.twinOld.closedAt) : null, lastMessageAt: twinNewest._max.createdAt } });
      await tx.auditLog.create({ data: { orgId: log.orgId, actorId, action: "chat.dm_unmerged", target: auditId, conversationId: r.keeperId } });
      for (const userId of r.pair) {
        await emitRealtime(tx, log.orgId, "conversation.changed", { conversationId: r.keeperId, userId });
        await emitRealtime(tx, log.orgId, "conversation.changed", { conversationId: r.twinId, userId });
      }
      return { moved: r.messageIds.length };
    },
    { timeout: 60_000, maxWait: 20_000 },
  );
}
