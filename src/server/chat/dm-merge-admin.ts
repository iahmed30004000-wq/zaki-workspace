import { db } from "@/server/db";
import { ForbiddenError, NotFoundError, type OrgAccessContext } from "@/server/auth";
import { applyDmMerge, planDmMerges, undoDmMerge, type MergePlan, type MergeRecord } from "@/server/chat/dm-merge";
import { freshnessOf, type Freshness } from "@/lib/db-backup";

/**
 * «دمج المحادثات المكررة» — the OWNER's screen over `dm-merge.ts` (the owner's order of 2026-12-05: no terminal, the buttons live in the workspace).
 * Nothing new is decided here: the plan is `planDmMerges`, the merge is `applyDmMerge` (one transaction, row locks, counts checked), the way back is `undoDmMerge`.
 * It adds only who may press (the OWNER rank; a staff member gets 403), the fresh plan before every press (a stale screen never merges what changed), and the
 * answer in numbers: never a message text, a file name or a comment.
 *
 * ⚠️ The backup before a merge: every merge writes, in its own transaction, the `AuditLog` row `chat.dm_merged` holding every row it changes — ids and the old
 * state of each person's membership, list order, folders and notification links. That row IS the copy of what changes, and `undoDmMerge` reads it. It is not a dump
 * of the database; 🔧 the full encrypted backup (`dbBackup`) is the card in «التكاملات», and this screen shows how old the last one is.
 */

const assertOwner = (ctx: OrgAccessContext): void => {
  if (ctx.orgRole !== "OWNER") throw new ForbiddenError("dm_merge.owner_only");
};

export interface ChatCounts {
  id: string;
  space: string;
  createdAt: string;
  messages: number;
  liveMessages: number;
  pinnedMessages: number;
  attachments: number;
  calls: number;
  scheduled: number;
  vectors: number;
  hasBoard: boolean;
}

export interface MergeItem {
  keeper: ChatCounts;
  twin: ChatCounts;
  people: Array<{ name: string; unreadKeeper: number; unreadTwin: number; unreadAfter: number; notes: string[] }>;
  rewrites: { orders: number; prefs: number; notifications: number };
  /** machine keys, each with its Arabic sentence; not empty = the merge is refused */
  blockers: string[];
}

export interface DoneMerge {
  auditId: string;
  at: string;
  people: string[];
  keeperId: string;
  twinId: string;
  by: string | null;
  moved: { messages: number; calls: number; scheduled: number; vectors: number };
  undone: boolean;
}

export interface MergeOverview {
  items: MergeItem[];
  done: DoneMerge[];
  backup: { lastSuccessAt: string | null; freshness: Freshness };
}

const counts = (c: MergePlan["keeper"]): ChatCounts => ({ id: c.id, space: c.space, createdAt: c.createdAt.toISOString(), messages: c.messages, liveMessages: c.liveMessages, pinnedMessages: c.pinnedMessages, attachments: c.attachments, calls: c.calls, scheduled: c.scheduled, vectors: c.vectors, hasBoard: c.hasBoard });

async function namesOf(ids: string[]): Promise<Map<string, string>> {
  const rows = await db.user.findMany({ where: { id: { in: [...new Set(ids)] } }, select: { id: true, name: true } });
  return new Map(rows.map((u) => [u.id, u.name]));
}

async function itemsOf(plans: MergePlan[]): Promise<MergeItem[]> {
  const names = await namesOf(plans.flatMap((p) => p.people.map((x) => x.userId)));
  return plans.map((p) => ({
    keeper: counts(p.keeper),
    twin: counts(p.twin),
    people: p.people.map((x) => ({ name: names.get(x.userId) ?? "؟", unreadKeeper: x.unreadKeeper, unreadTwin: x.unreadTwin, unreadAfter: x.unreadAfter, notes: x.notes })),
    rewrites: p.rewrites,
    blockers: p.blockers,
  }));
}

/** The pairs waiting (with the counts) and the merges already done (with their way back). Reads only. */
export async function dmMergeOverview(ctx: OrgAccessContext, now: Date = new Date()): Promise<MergeOverview> {
  assertOwner(ctx);
  const [plans, logs, last] = await Promise.all([
    planDmMerges({ orgId: ctx.orgId }),
    db.auditLog.findMany({ where: { orgId: ctx.orgId, action: "chat.dm_merged" }, orderBy: { createdAt: "desc" }, take: 50, select: { id: true, actorId: true, createdAt: true, meta: true } }),
    db.backupRun.findFirst({ where: { organizationId: ctx.orgId, status: "SUCCESS" }, orderBy: { startedAt: "desc" }, select: { startedAt: true, finishedAt: true } }),
  ]);
  const undone = new Set((await db.auditLog.findMany({ where: { orgId: ctx.orgId, action: "chat.dm_unmerged", target: { in: logs.map((l) => l.id) } }, select: { target: true } })).map((u) => u.target));
  const records = logs.map((l) => ({ log: l, r: l.meta as unknown as MergeRecord }));
  const names = await namesOf([...records.flatMap(({ r }) => r.pair), ...logs.flatMap((l) => (l.actorId ? [l.actorId] : []))]);
  const lastSuccessAt = last ? (last.finishedAt ?? last.startedAt) : null;
  return {
    items: await itemsOf(plans),
    done: records.map(({ log, r }) => ({
      auditId: log.id,
      at: log.createdAt.toISOString(),
      people: r.pair.map((id) => names.get(id) ?? "؟"),
      keeperId: r.keeperId,
      twinId: r.twinId,
      by: log.actorId ? (names.get(log.actorId) ?? null) : null,
      moved: { messages: r.messageIds.length, calls: r.callIds.length, scheduled: r.scheduledIds.length, vectors: r.vectorIds.length },
      undone: undone.has(log.id),
    })),
    backup: { lastSuccessAt: lastSuccessAt?.toISOString() ?? null, freshness: freshnessOf(lastSuccessAt, now) },
  };
}

/** The plan of ONE twin, read fresh. Throws NotFound when that pair is not (or no longer) a twin of this company. */
async function planOfTwin(ctx: OrgAccessContext, keeperId: string, twinId: string): Promise<MergePlan> {
  const plan = (await planDmMerges({ orgId: ctx.orgId, keeperIds: [keeperId] })).find((p) => p.twin.id === twinId);
  if (!plan) throw new NotFoundError("dm_merge.no_such_pair");
  return plan;
}

/** «جرّب»: the same plan the merge would follow, written nowhere. */
export async function tryDmMerge(ctx: OrgAccessContext, keeperId: string, twinId: string): Promise<MergeItem> {
  assertOwner(ctx);
  const [item] = await itemsOf([await planOfTwin(ctx, keeperId, twinId)]);
  return item!;
}

/** «ادمج»: ONE twin. The plan is read again now; a blocker refuses it (422 with the reasons) and changes nothing. */
export async function mergeOneDm(ctx: OrgAccessContext, keeperId: string, twinId: string): Promise<{ auditId: string; moved: number }> {
  assertOwner(ctx);
  return applyDmMerge(await planOfTwin(ctx, keeperId, twinId), ctx.userId);
}

/** «رجّع»: one merge put back from its record. A record of another company reads as «no such merge». */
export async function undoOneDm(ctx: OrgAccessContext, auditId: string): Promise<{ moved: number }> {
  assertOwner(ctx);
  return undoDmMerge(auditId, ctx.userId, ctx.orgId);
}
