import type { Prisma } from "@prisma/client";
import { db } from "@/server/db";
import { appUrl } from "@/server/env";
import { accessibleWorkspaceIds } from "@/server/services/access";
import { loadWorkScope, taskVisibleWhere, userSeesProject } from "@/server/services/team-scope";
import { DoorError } from "@/server/door/http";
import type { CommentBody, MoveBody } from "@/server/door/payload";
import { commentCardAs, moveCardAs, ownerBoardAs } from "@/server/door/work-acting";
import { replayable, taskOut, TASK_SELECT, type DoorPrincipal, type DoorTask, type DoorTaskRow, type DoorWrite } from "@/server/services/api-door";
import { openSpaceWhere } from "@/server/policy/private-space";

/**
 * «الباب»، section 12 of docs/contracts/workspace-door.v1.md: what «الميديا باير» needs so that a person's task there IS its Workspace
 * card (one id, both ways) and the card's log and the people numbers come from here, not from a second copy.
 *
 * NOTHING of the app's business is repeated: a move is the app's own move route run as the person who moved (src/server/door/work-acting.ts),
 * the numbers are the owner board's own route, the log is `TaskActivity`. What this file adds is only WHICH cards a token may see:
 *
 *   its own (`apiTokenId`), as v1 always allowed; and, with `tasks.read.all`, the cards of THE TOKEN'S SPACE that are open to the
 *   whole space (`visibility = SPACE`) and that the token's identity sees by the app's own rule (`taskVisibleWhere`: its teams).
 *
 * So a card of another space (the owner's private space included) and a card «المعنيين بس» are the same 404 as a card that does not
 * exist, for every route below, whoever made the token: silent oversight never travels through a token.
 * No message body, no comment, no price and no free text of an activity row leaves here: an activity is its event, its moment,
 * its columns and (for a token that may see people) who did it. And the DESCRIPTION of a card the token did not make itself never
 * leaves (`cardOut`): «اعمل منها مهمة» writes the chat message, its author and its link there, and a person writes anything there.
 * ⚠️ The TITLE does leave (a card without its title is no card), and a card made from a message is titled with the message's first line.
 * 🔧 Said in the contract and on «توكنات الأنظمة»; the space's people see the same title on the board.
 */

const NOT_FOUND = () => new DoorError(404, "door.not_found", "Not found.");
const BAD_CURSOR = () => new DoorError(422, "door.validation_failed", "The query is not valid.", [{ path: "cursor", message: "not a cursor this route returned" }]);
const seesPeople = (who: DoorPrincipal) => who.permissions.includes("tasks.read.all");

/** A card as this token may have it: with its people when the token sees people, and with its description only when the token wrote it. */
function cardOut(who: DoorPrincipal, row: DoorTaskRow): DoorTask {
  const out = taskOut(row, seesPeople(who));
  return row.apiTokenId === who.tokenId ? out : { ...out, description: null };
}

/** The cards this token may read (see the header). Built from the database on every request. */
async function readableWhere(who: DoorPrincipal): Promise<Prisma.TaskWhereInput> {
  // the token's own cards, never one that lives in a private space closed to the token's person
  const own: Prisma.TaskWhereInput = { apiTokenId: who.tokenId, project: { workspace: openSpaceWhere(who.issuerId) } };
  if (!seesPeople(who)) return { orgId: who.orgId, ...own };
  const open: Prisma.TaskWhereInput = { workspaceId: who.workspaceId, visibility: "SPACE", AND: [taskVisibleWhere(await loadWorkScope(who.issuerId))] };
  return { orgId: who.orgId, OR: [own, open] };
}

/** `GET /api/v1/tasks/:id`: a card the token may read; anything else (another space's, a private one, another company's, none) is the same 404. */
export async function doorReadTask(who: DoorPrincipal, taskId: string): Promise<DoorTask> {
  // task-visibility: `readableWhere` is the door's rule: the token's own cards, or the SPACE-visible cards of its space through `taskVisibleWhere`
  const row = await db.task.findFirst({ where: { AND: [{ id: taskId }, await readableWhere(who)] }, select: TASK_SELECT });
  if (!row) throw NOT_FOUND();
  return cardOut(who, row);
}

/** `GET /api/v1/boards/:id/tasks`: the open cards of one board of the token's space, newest first. A board of another space, or of a team the token's identity is not in, is 404. */
export async function doorBoardTasks(who: DoorPrincipal, boardId: string, opts: { limit: number; cursor?: string }): Promise<{ data: DoorTask[]; nextCursor: string | null }> {
  const board = await db.board.findFirst({
    where: { id: boardId, archived: false, project: { workspaceId: who.workspaceId, systemKey: null, workspace: { organizationId: who.orgId } } },
    select: { id: true, project: { select: { workspaceId: true, teamId: true } } },
  });
  if (!board || !(await userSeesProject(who.issuerId, board.project))) throw new DoorError(404, "door.board_not_found", "That board does not exist in the space this token reads.");
  const readable = await readableWhere(who);
  // the cursor is a card of THIS list or nothing: an id from anywhere else must not say whether it exists
  // task-visibility: `readableWhere` is the door's rule: the token's own cards, or the SPACE-visible cards of its space through `taskVisibleWhere`
  if (opts.cursor && !(await db.task.findFirst({ where: { AND: [{ id: opts.cursor, boardId: board.id, archived: false }, readable] }, select: { id: true } }))) throw BAD_CURSOR();
  // task-visibility: `readableWhere` is the door's rule: the token's own cards, or the SPACE-visible cards of its space through `taskVisibleWhere`
  const rows = await db.task.findMany({
    where: { AND: [{ boardId: board.id, archived: false }, readable] },
    orderBy: [{ createdAt: "desc" }, { id: "desc" }],
    take: opts.limit + 1,
    ...(opts.cursor ? { cursor: { id: opts.cursor }, skip: 1 } : {}),
    select: TASK_SELECT,
  });
  const page = rows.slice(0, opts.limit);
  return { data: page.map((r) => cardOut(who, r)), nextCursor: rows.length > opts.limit ? (page[page.length - 1]?.id ?? null) : null };
}

// ---------- the move ----------

const ACTOR_REFUSED = () => new DoorError(422, "door.actor_not_allowed", "actorUserId is not a person this token may act for.");

/**
 * Who the move is done as. Nobody named: the token's own identity (its 🤖 account, else its maker). Somebody named: an ACTIVE person of
 * the company who reaches the token's space. Unknown, another company's, stopped, outside the space: ONE answer, so a sender learns
 * nothing about who exists. (No rank is compared: `tasks.move` is held only while the token's maker is of the OWNER rank, the top one;
 * `authenticateDoor` cuts it otherwise.) Whether that person may move THIS card is not decided here: the app's move route decides it,
 * as for a drag.
 */
async function resolveMover(who: DoorPrincipal, actorUserId: string | undefined): Promise<string> {
  if (!actorUserId || actorUserId === who.issuerId) return who.issuerId;
  const member = await db.organizationMember.findUnique({
    where: { organizationId_userId: { organizationId: who.orgId, userId: actorUserId } },
    select: { status: true, role: true },
  });
  if (!member || member.status !== "ACTIVE") throw ACTOR_REFUSED();
  if (!(await accessibleWorkspaceIds(actorUserId)).includes(who.workspaceId)) throw ACTOR_REFUSED();
  return actorUserId;
}

/**
 * `POST /api/v1/tasks/:id/move`. The card must be one the token may read and the column one of its board (both 404 otherwise); then
 * the app's own move route runs as the mover and is the only judge. One audit row says which token did it and for whom (never the title).
 */
export async function doorMoveTask(who: DoorPrincipal, clientKey: string, taskId: string, input: MoveBody): Promise<DoorWrite> {
  return replayable(who, "task.move", clientKey, { taskId, ...input }, async () => {
    // task-visibility: `readableWhere` is the door's rule: the token's own cards, or the SPACE-visible cards of its space through `taskVisibleWhere`
    const task = await db.task.findFirst({ where: { AND: [{ id: taskId }, await readableWhere(who)] }, select: { id: true, boardId: true, columnId: true } });
    if (!task) throw NOT_FOUND();
    const column = await db.boardColumn.findFirst({ where: { id: input.columnId, boardId: task.boardId }, select: { id: true } });
    if (!column) throw new DoorError(404, "door.column_not_found", "That column does not exist on the card's board.");
    const moverId = await resolveMover(who, input.actorUserId);

    const moved = await moveCardAs(moverId, task.id, { columnId: column.id, ...(input.position !== undefined ? { index: input.position } : {}) });
    if (!moved.ok) {
      const why = moved.reason ? ` (${moved.reason})` : "";
      // 401: the named person cannot act at all (their account is not usable): the sender named somebody it may not
      if (moved.status === 401) throw ACTOR_REFUSED();
      if (moved.status === 403) throw new DoorError(403, "door.forbidden", `The person the card is moved for may not move it${why}.`);
      if (moved.status === 404) throw NOT_FOUND();
      if (moved.status === 422) throw new DoorError(422, "door.validation_failed", `The card cannot be moved there${why}.`, moved.missing ? { missing: moved.missing } : undefined);
      throw new DoorError(500, "door.internal", "Something went wrong on our side.");
    }
    // task-visibility: the card was read through `readableWhere` a few lines above and has just been moved by this request
    const row = await db.task.findUniqueOrThrow({ where: { id: task.id }, select: TASK_SELECT });
    return {
      status: 200,
      body: { data: cardOut(who, row) } as unknown as Prisma.InputJsonObject,
      resourceType: "task",
      resourceId: task.id,
      // one audit row per key, born with the record of the answer (never the title)
      sealed: async (tx) => {
        await tx.auditLog.create({
          data: {
            action: "door.task.moved",
            actorId: moverId,
            orgId: who.orgId,
            target: task.id,
            workspaceId: who.workspaceId,
            meta: { tokenId: who.tokenId, via: "api-door", from: task.columnId, to: column.id, named: moverId !== who.issuerId, requestId: who.requestId },
          },
        });
      },
    };
  });
}

// ---------- a comment ----------

export interface DoorComment {
  id: string;
  taskId: string;
  at: string;
}

/**
 * `POST /api/v1/tasks/:id/comments`. The card must be one the token may read (404 otherwise); then the app's own comment route runs as
 * the writer (`resolveMover`: the person named, else the token's identity) and is the only judge, exactly as for a move. It writes the
 * comment, the `task.commented` line of «سجل النشاط» and the notice to the card's people. One audit row says which token did it and
 * for whom: never the text. The answer carries no text either.
 */
export async function doorCommentTask(who: DoorPrincipal, clientKey: string, taskId: string, input: CommentBody): Promise<DoorWrite> {
  return replayable(who, "task.comment", clientKey, { taskId, ...input }, async () => {
    // task-visibility: `readableWhere` is the door's rule: the token's own cards, or the SPACE-visible cards of its space through `taskVisibleWhere`
    const task = await db.task.findFirst({ where: { AND: [{ id: taskId }, await readableWhere(who)] }, select: { id: true } });
    if (!task) throw NOT_FOUND();
    const writerId = await resolveMover(who, input.actorUserId);

    const made = await commentCardAs(writerId, task.id, input.text);
    if (!made.ok || !made.json) {
      const why = made.reason ? ` (${made.reason})` : "";
      if (made.status === 401) throw ACTOR_REFUSED();
      if (made.status === 403) throw new DoorError(403, "door.forbidden", `The person the comment is written for may not write on this card${why}.`);
      if (made.status === 404) throw NOT_FOUND();
      if (made.status === 422) throw new DoorError(422, "door.validation_failed", `The comment was not accepted${why}.`);
      throw new DoorError(500, "door.internal", "Something went wrong on our side.");
    }
    const comment = made.json.comment;
    const out: DoorComment = { id: comment.id, taskId: task.id, at: new Date(comment.createdAt).toISOString() };
    return {
      status: 201,
      body: { data: out } as unknown as Prisma.InputJsonObject,
      resourceType: "task",
      resourceId: task.id,
      sealed: async (tx) => {
        await tx.auditLog.create({
          data: {
            action: "door.task.commented",
            actorId: writerId,
            orgId: who.orgId,
            target: task.id,
            workspaceId: who.workspaceId,
            meta: { tokenId: who.tokenId, via: "api-door", commentId: comment.id, named: writerId !== who.issuerId, requestId: who.requestId },
          },
        });
      },
    };
  });
}

// ---------- «سجل النشاط» ----------

export interface DoorActivity {
  id: string;
  taskId: string;
  /** The event as the app records it: `task.moved`, `task.completed`, `task.reopened`, `task.created`, `task.updated`, `task.commented` ... (the name only, never its text). */
  event: string;
  at: string;
  /** Who did it. Only for a token that may see people (`tasks.read.all`); null for any other token. */
  actor: { id: string; name: string } | null;
  /**
   * The column it left and the column it entered: both for `task.moved`; `to` alone for `task.completed` / `task.reopened` (the tick
   * box moves the card too, and records only where it went). Null for every other event; a column deleted since has a null name.
   */
  from: { id: string; name: string | null } | null;
  to: { id: string; name: string | null } | null;
}

const ACTIVITY_SELECT = {
  id: true,
  taskId: true,
  event: true,
  meta: true,
  createdAt: true,
  actor: { select: { id: true, name: true } },
} satisfies Prisma.TaskActivitySelect;
type ActivityRow = Prisma.TaskActivityGetPayload<{ select: typeof ACTIVITY_SELECT }>;

const columnIdsOf = (row: ActivityRow): { from: string | null; to: string | null } => {
  if (row.meta === null || typeof row.meta !== "object" || Array.isArray(row.meta)) return { from: null, to: null };
  const meta = row.meta as Record<string, unknown>;
  const id = (key: string) => (typeof meta[key] === "string" ? (meta[key] as string) : null);
  if (row.event === "task.moved") return { from: id("from"), to: id("to") };
  // the tick box (`setTaskCompletion`) moves the card into / out of the finished column and records the column it went to
  if (row.event === "task.completed" || row.event === "task.reopened") return { from: null, to: id("columnId") };
  return { from: null, to: null };
};

/** The rows as the door hands them over: the event and its columns. `meta` itself never leaves (it can hold free text of other events). */
async function activitiesOut(who: DoorPrincipal, rows: ActivityRow[]): Promise<DoorActivity[]> {
  const ids = new Set<string>();
  for (const r of rows) {
    const c = columnIdsOf(r);
    if (c.from) ids.add(c.from);
    if (c.to) ids.add(c.to);
  }
  const columns = ids.size ? await db.boardColumn.findMany({ where: { id: { in: [...ids] }, board: { project: { workspaceId: who.workspaceId } } }, select: { id: true, name: true } }) : [];
  const nameOf = new Map(columns.map((c) => [c.id, c.name]));
  const column = (id: string | null) => (id ? { id, name: nameOf.get(id) ?? null } : null);
  const people = seesPeople(who);
  return rows.map((r) => {
    const c = columnIdsOf(r);
    return { id: r.id, taskId: r.taskId, event: r.event, at: r.createdAt.toISOString(), actor: people ? { id: r.actor.id, name: r.actor.name } : null, from: column(c.from), to: column(c.to) };
  });
}

/** `GET /api/v1/tasks/:id/activity`: the card's «سجل النشاط», newest first. */
export async function doorTaskActivity(who: DoorPrincipal, taskId: string, opts: { limit: number; cursor?: string }): Promise<{ data: DoorActivity[]; nextCursor: string | null }> {
  // task-visibility: `readableWhere` is the door's rule: the token's own cards, or the SPACE-visible cards of its space through `taskVisibleWhere`
  const task = await db.task.findFirst({ where: { AND: [{ id: taskId }, await readableWhere(who)] }, select: { id: true } });
  if (!task) throw NOT_FOUND();
  // the cursor is a line of THIS card's log or nothing
  if (opts.cursor && !(await db.taskActivity.findFirst({ where: { id: opts.cursor, taskId: task.id }, select: { id: true } }))) throw BAD_CURSOR();
  const rows = await db.taskActivity.findMany({
    where: { taskId: task.id },
    orderBy: [{ createdAt: "desc" }, { id: "desc" }],
    take: opts.limit + 1,
    ...(opts.cursor ? { cursor: { id: opts.cursor }, skip: 1 } : {}),
    select: ACTIVITY_SELECT,
  });
  const page = rows.slice(0, opts.limit);
  return { data: await activitiesOut(who, page), nextCursor: rows.length > opts.limit ? (page[page.length - 1]?.id ?? null) : null };
}

// ---------- what changed ----------

export interface DoorChange extends DoorActivity {
  /** The card as it is NOW (not as it was at the event). */
  task: DoorTask;
}

/** `<ISO instant>_<activity id>`: where the next page starts. Neither part can hold an underscore. */
const CURSOR = /^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z)_([A-Za-z0-9]{1,40})$/;

export function parseChangesCursor(cursor: string): { at: Date; id: string } | null {
  const m = CURSOR.exec(cursor);
  if (!m) return null;
  const at = new Date(m[1] as string);
  return Number.isNaN(at.getTime()) ? null : { at, id: m[2] as string };
}

/**
 * `GET /api/v1/tasks/changes?since=`: every line written to «سجل النشاط» of a card the token may read, at or after `since`, OLDEST
 * first, so a move made inside Workspace reaches the sender. `since` is inclusive: the sender passes the `at` of the last change it
 * holds and drops the ids it already has. A card that stops being readable (made private, moved to another space) stops appearing.
 */
export async function doorTaskChanges(who: DoorPrincipal, opts: { since?: Date; cursor?: { at: Date; id: string }; limit: number }): Promise<{ data: DoorChange[]; nextCursor: string | null }> {
  const after: Prisma.TaskActivityWhereInput = opts.cursor
    ? { OR: [{ createdAt: { gt: opts.cursor.at } }, { createdAt: opts.cursor.at, id: { gt: opts.cursor.id } }] }
    : { createdAt: { gte: opts.since ?? new Date(0) } };
  const rows = await db.taskActivity.findMany({
    where: { AND: [after, { task: await readableWhere(who) }] },
    orderBy: [{ createdAt: "asc" }, { id: "asc" }],
    take: opts.limit + 1,
    select: { ...ACTIVITY_SELECT, task: { select: TASK_SELECT } },
  });
  const page = rows.slice(0, opts.limit);
  const out = await activitiesOut(who, page);
  const last = page[page.length - 1];
  return {
    data: out.map((a, i) => ({ ...a, task: cardOut(who, page[i]!.task) })),
    nextCursor: rows.length > opts.limit && last ? `${last.createdAt.toISOString()}_${last.id}` : null,
  };
}

// ---------- the people numbers ----------

export interface DoorPersonStats {
  id: string;
  name: string;
  /** Finished in the window (credited as «لوحة المالك» credits it). */
  completed: number;
  /** Open now, and of those the ones past their due day. */
  open: number;
  overdue: number;
  /** Finished on or before the due day ÷ finished that had a due day, 0 to 100; null when none had a due day (never 0). */
  completedOnTimePercent: number | null;
  /** The person's page of «لوحة المالك» (it opens for whoever may read it, after signing in). */
  link: string;
}

export interface DoorPeopleStats {
  window: { from: string; to: string; timeZone: string };
  people: DoorPersonStats[];
}

/**
 * `GET /api/v1/people/stats`: the people table of «لوحة المالك», as the person who made the token reads it (the owner: everybody),
 * computed by the board's own route. Counts only. A maker who has no such table (the feature off, or no board of people) is 404.
 */
export async function doorPeopleStats(who: DoorPrincipal, window: { from?: string; to?: string }): Promise<DoorPeopleStats> {
  // the board answers for the maker's OWN company (their oldest active membership): it must be the token's, or there is no answer
  const home = await db.organizationMember.findFirst({ where: { userId: who.makerId, status: "ACTIVE" }, orderBy: { createdAt: "asc" }, select: { organizationId: true } });
  if (home?.organizationId !== who.orgId) throw NOT_FOUND();
  const board = await ownerBoardAs(who.makerId, window);
  if (!board.ok || !board.json) {
    if (board.status === 422) throw new DoorError(422, "door.validation_failed", "from and to must be two days (YYYY-MM-DD) in order, at most 92 days apart.");
    if (board.status === 401 || board.status === 403 || board.status === 404) throw NOT_FOUND();
    throw new DoorError(500, "door.internal", "Something went wrong on our side.");
  }
  const { overview } = board.json;
  const base = appUrl();
  return {
    window: { from: overview.window.from, to: overview.window.to, timeZone: overview.window.timeZone },
    people: overview.people.map((p) => ({
      id: p.userId,
      name: p.name,
      completed: p.completed,
      open: p.openTasks,
      overdue: p.overdue,
      completedOnTimePercent: p.onTimeRate,
      link: `${base}/owner/people/${p.userId}`,
    })),
  };
}
