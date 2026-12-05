import { db } from "@/server/db";
import { HQ_SYSTEM_KEY } from "@/server/chat/hq";
import { NotFoundError, type OrgAccessContext } from "@/server/auth";

/**
 * «محادثات خاصة مكرّرة» — two private chats of the SAME two people in the SAME place.
 *
 * A private chat belongs to a space (the owner's decision of 2026-10-25), so two chats of one pair in DIFFERENT spaces are two chats on purpose; two in the SAME
 * place are a twin: an old row from before the pair key (`dmKey` stayed NULL for every row but the oldest) or one written by a path that did not look first.
 * `openDm` now looks by the pair too (see `findDmOfPair`); this module only REPORTS what is already there, so the owner decides what to merge. It writes nothing.
 */

export interface DmRow {
  id: string;
  orgId: string;
  dmKey: string | null;
  spaceId: string | null;
  /** the name of the space the chat lives in (null: from before spaces) */
  spaceName?: string | null;
  /** the space is «الشركة»: its private chats are the ones from before spaces too (no space) */
  hq: boolean;
  createdAt: Date;
  /** messages that are not deleted */
  messages: number;
  lastMessageAt: Date | null;
  /** the people of the row (a private chat has two; the saved chat and a broken row do not, and are never reported) */
  memberIds: string[];
}

export interface DmTwinGroup {
  orgId: string;
  pair: [string, string];
  /** the place: «الشركة» (also the chats with no space) or one space */
  place: string;
  /** oldest first: the first is the one that keeps the key and the history, the rest are the twins */
  rows: DmRow[];
}

/** One pair of people with more than one private chat, wherever they are: what the owner asked to see in full. */
export interface DmPairReport {
  orgId: string;
  pair: [string, string];
  /** oldest first: the first is the one a merge would keep */
  rows: DmRow[];
  /** at least two of the chats are in the same place (a twin), not only in different spaces */
  samePlace: boolean;
}

export interface DmSplitPair {
  orgId: string;
  pair: [string, string];
  /** one chat per place, on purpose */
  places: string[];
}

export interface DmTwinReport {
  /** EVERY pair with two or more private chats, in any place */
  pairs: DmPairReport[];
  twins: DmTwinGroup[];
  /** the same two people with a chat in more than one space: not a fault */
  byDesign: DmSplitPair[];
}

const HQ_PLACE = "hq";

export function placeOf(row: Pick<DmRow, "spaceId" | "hq">): string {
  return row.hq || !row.spaceId ? HQ_PLACE : row.spaceId;
}

/** Pure: the report of a list of private chats. */
export function dmTwinReport(rows: readonly DmRow[]): DmTwinReport {
  const byPair = new Map<string, { orgId: string; pair: [string, string]; places: Map<string, DmRow[]> }>();
  for (const row of rows) {
    const people = [...new Set(row.memberIds)].sort();
    if (people.length !== 2) continue;
    const pair: [string, string] = [people[0]!, people[1]!];
    const key = `${row.orgId}\u0000${pair[0]}\u0000${pair[1]}`;
    const at = byPair.get(key) ?? { orgId: row.orgId, pair, places: new Map<string, DmRow[]>() };
    const place = placeOf(row);
    at.places.set(place, [...(at.places.get(place) ?? []), row]);
    byPair.set(key, at);
  }
  const twins: DmTwinGroup[] = [];
  const byDesign: DmSplitPair[] = [];
  const pairs: DmPairReport[] = [];
  const oldestFirst = (list: DmRow[]) => [...list].sort((a, b) => a.createdAt.getTime() - b.createdAt.getTime() || (a.id < b.id ? -1 : 1));
  for (const { orgId, pair, places } of byPair.values()) {
    const all = [...places.values()].flat();
    if (all.length > 1) pairs.push({ orgId, pair, rows: oldestFirst(all), samePlace: [...places.values()].some((l) => l.length > 1) });
    for (const [place, list] of places) {
      if (list.length > 1) twins.push({ orgId, pair, place, rows: [...list].sort((a, b) => a.createdAt.getTime() - b.createdAt.getTime() || (a.id < b.id ? -1 : 1)) });
    }
    if (places.size > 1) byDesign.push({ orgId, pair, places: [...places.keys()].sort() });
  }
  return { pairs, twins, byDesign };
}

/** Reads every private chat (read only) and reports. `orgId` limits it to one company. */
export async function reportDmTwins(orgId?: string): Promise<DmTwinReport> {
  const found = await db.conversation.findMany({
    where: { kind: "DM", archivedAt: null, ...(orgId ? { orgId } : {}) },
    select: {
      id: true,
      orgId: true,
      dmKey: true,
      spaceId: true,
      createdAt: true,
      lastMessageAt: true,
      space: { select: { systemKey: true, name: true } },
      members: { select: { userId: true } },
      _count: { select: { messages: { where: { deletedAt: null } } } },
    },
  });
  return dmTwinReport(
    found.map((c) => ({
      id: c.id,
      orgId: c.orgId,
      dmKey: c.dmKey,
      spaceId: c.spaceId,
      spaceName: c.space?.name ?? null,
      hq: c.space?.systemKey === HQ_SYSTEM_KEY,
      createdAt: c.createdAt,
      messages: c._count.messages,
      lastMessageAt: c.lastMessageAt,
      memberIds: c.members.map((m) => m.userId),
    })),
  );
}

/**
 * The private chat of two people in a place, whatever key it carries: the oldest one. `hq` (also: no space) looks at the chats with no space and at «الشركة»'s own.
 * Used by `openDm` so a chat that was never given its key is found instead of a twin being written beside it.
 */
export async function findDmOfPair(orgId: string, a: string, b: string, place: { spaceId: string | null; hq: boolean }): Promise<{ id: string; dmKey: string | null } | null> {
  const where = place.hq || !place.spaceId ? { OR: [{ spaceId: null }, { space: { systemKey: HQ_SYSTEM_KEY } }] } : { spaceId: place.spaceId };
  return db.conversation.findFirst({
    where: { orgId, kind: "DM", archivedAt: null, AND: [where, { members: { some: { userId: a } } }, { members: { some: { userId: b } } }] },
    orderBy: [{ createdAt: "asc" }, { id: "asc" }],
    select: { id: true, dmKey: true },
  });
}

/**
 * The oldest private chat of two people in ANY place of the company. «شخصين = محادثة وحدة»: when the pair already has a chat in another space, opening
 * it from this one gives that chat, not a second one (the owner saw the same person twice in his list). Both are in it already, so nothing new is shown to anybody.
 */
export async function findDmOfPairAnywhere(orgId: string, a: string, b: string): Promise<{ id: string; dmKey: string | null } | null> {
  return db.conversation.findFirst({
    where: { orgId, kind: "DM", archivedAt: null, AND: [{ members: { some: { userId: a } } }, { members: { some: { userId: b } } }] },
    orderBy: [{ createdAt: "asc" }, { id: "asc" }],
    select: { id: true, dmKey: true },
  });
}

/** What the owner reads: every pair with more than one private chat of his company, the people by name, the chats by space and dates. Read only; no message text. */
export interface DmTwinOverview {
  pairs: Array<{
    people: [string, string];
    samePlace: boolean;
    /** oldest first: the first is the one a merge would keep */
    chats: Array<{ id: string; space: string; key: string | null; createdAt: string; lastMessageAt: string | null; messages: number }>;
  }>;
  /** the number of pairs with a twin in the same place (the rest are the same two people in different spaces) */
  samePlaceCount: number;
}

/** The OWNER's alone (404 for everybody else). Writes nothing. */
export async function dmTwinOverview(ctx: OrgAccessContext): Promise<DmTwinOverview> {
  if (ctx.orgRole !== "OWNER") throw new NotFoundError("chat.e.not_found");
  const report = await reportDmTwins(ctx.orgId);
  const ids = [...new Set(report.pairs.flatMap((p) => p.pair))];
  const names = new Map((await db.user.findMany({ where: { id: { in: ids } }, select: { id: true, name: true } })).map((u) => [u.id, u.name]));
  return {
    pairs: report.pairs.map((p) => ({
      people: [names.get(p.pair[0]) ?? "?", names.get(p.pair[1]) ?? "?"],
      samePlace: p.samePlace,
      chats: p.rows.map((r) => ({ id: r.id, space: r.spaceName ?? "—", key: r.dmKey, createdAt: r.createdAt.toISOString(), lastMessageAt: r.lastMessageAt?.toISOString() ?? null, messages: r.messages })),
    })),
    samePlaceCount: report.pairs.filter((p) => p.samePlace).length,
  };
}
