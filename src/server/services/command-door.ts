import type { Prisma } from "@prisma/client";
import { db } from "@/server/db";
import { overdueDueFilter, parseDueInput } from "@/lib/due-day";
import { resolveWindow, WindowError } from "@/lib/owner-board";
import { assertMemberCan } from "@/server/policy/actor";
import { DoorError } from "@/server/door/http";
import { commandOrderLimiter, DOOR_COMMAND_LIMITS } from "@/server/door/limits";
import type { CommandOrder, CommandOrderType } from "@/server/door/command-payload";
import { afterCommit, idempotently, type DoorPrincipal, type DoorWrite } from "@/server/services/api-door";
import { orgTimeZone } from "@/server/services/org-day";
import { instantBoard } from "@/server/services/instant-work";
import { isFeatureOn } from "@/server/services/features";
import { dispatchEvent } from "@/server/services/n8n";
import { createTaskInTx } from "@/server/services/tasks";
import { loadWorkScope, taskVisibleWhere, userSeesProject } from "@/server/services/team-scope";

/**
 * «مركز القيادة» (docs/contracts/command-door.v1.md): the one read door and the one narrow write door of Zaki Command.
 *
 * WHAT IT NEVER DOES. Nothing here names a person, a task title or a comment: the snapshot is COUNTS PER ROLE. The tasks it counts are the ones the token's own 🤖 account may
 * read by the app's own rule (`taskVisibleWhere`, the same one every list uses), inside the ONE space the token belongs to, and only those open to the whole space
 * (`visibility = SPACE`). So the owner's private space (any space the token is not in), a card «المعنيين بس» and a team's work the account is not in are never counted: the same silent
 * oversight rule as the rest of the door (src/server/services/api-door-work.ts). The token is made on «توكنات الأنظمة» for an agent account only, so it never acts as the owner.
 *
 * ROLE. Zaki Workspace has no role entity yet (see the contract, «what is missing»): a role here is a DEPARTMENT of the company, named by its name. A task counts for the department of
 * its project when the project has one; otherwise for the first department of the person who holds it; otherwise for `unclassified`.
 */

export const UNCLASSIFIED_ROLE = "unclassified";
const DAY_MS = 86_400_000;

export interface CommandSnapshot {
  system: "workspace";
  version: "v1";
  generated_at: string;
  range: { from: string; to: string };
  data: { tasks: { open_by_role: RoleCount[]; overdue: RoleCount[]; done_7d: number } };
}
export interface RoleCount {
  role: string;
  count: number;
}

const byRole = (a: RoleCount, b: RoleCount) => (a.role < b.role ? -1 : a.role > b.role ? 1 : 0);

/**
 * `GET /api/v1/command/snapshot?from=&to=`. Open and overdue are the tasks that existed by the END of `to` and are open now; `done_7d` is the tasks finished in the seven days up to the
 * end of `to` (or up to now, when `to` is today). The window is the owner board's own (`resolveWindow`: two real days in order, at most a year, a `to` in the future is cut at today;
 * none given: the last 14 days). `from` is validated and echoed: it does not change a number of v1.
 */
export async function doorCommandSnapshot(who: DoorPrincipal, input: { from?: string; to?: string }): Promise<CommandSnapshot> {
  const tz = await orgTimeZone(who.orgId);
  const now = new Date();
  let win: ReturnType<typeof resolveWindow>;
  try {
    win = resolveWindow({ from: input.from ?? null, to: input.to ?? null }, now, tz);
  } catch (err) {
    if (err instanceof WindowError) throw new DoorError(422, "door.validation_failed", "The query is not valid.", [{ path: "from", message: err.key === "ownerboard.range_too_long" ? "the range is too long" : "from and to must be two real days, in order" }]);
    throw err;
  }
  const asOf = new Date(Math.min(now.getTime(), win.end.getTime() - 1));

  // the account's own view of the one space: the app's rule decides, the door only narrows it further (open to the whole space)
  const scope = await loadWorkScope(who.issuerId);
  const base: Prisma.TaskWhereInput = {
    orgId: who.orgId,
    workspaceId: who.workspaceId,
    visibility: "SPACE",
    createdAt: { lt: win.end },
    AND: [taskVisibleWhere(scope)],
  };
  const open: Prisma.TaskWhereInput = { AND: [base, { archived: false, completedAt: null }] };
  const [openGroups, overdueGroups, done7d, departments] = await Promise.all([
    db.task.groupBy({ by: ["projectId", "assigneeId"], where: open, _count: { _all: true } }),
    db.task.groupBy({ by: ["projectId", "assigneeId"], where: { AND: [open, { dueDate: overdueDueFilter(asOf, tz) }] }, _count: { _all: true } }),
    db.task.count({ where: { AND: [base, { completedAt: { gt: new Date(asOf.getTime() - 7 * DAY_MS), lte: asOf } }] } }),
    db.department.findMany({ where: { orgId: who.orgId }, select: { id: true, name: true } }),
  ]);

  const projectIds = [...new Set([...openGroups, ...overdueGroups].map((g) => g.projectId))];
  const assigneeIds = [...new Set([...openGroups, ...overdueGroups].flatMap((g) => (g.assigneeId ? [g.assigneeId] : [])))];
  const [projects, memberships] = await Promise.all([
    projectIds.length ? db.project.findMany({ where: { id: { in: projectIds } }, select: { id: true, departmentId: true } }) : Promise.resolve([]),
    assigneeIds.length
      ? db.departmentMember.findMany({
          where: { userId: { in: assigneeIds }, department: { orgId: who.orgId }, user: { memberships: { some: { organizationId: who.orgId, status: "ACTIVE" } } } },
          orderBy: [{ createdAt: "asc" }, { id: "asc" }],
          select: { userId: true, departmentId: true },
        })
      : Promise.resolve([]),
  ]);
  const nameOf = new Map(departments.map((d) => [d.id, d.name]));
  const projectDept = new Map(projects.map((p) => [p.id, p.departmentId]));
  const personDept = new Map<string, string>();
  for (const m of memberships) if (!personDept.has(m.userId)) personDept.set(m.userId, m.departmentId);

  const roleOf = (g: { projectId: string; assigneeId: string | null }): string => {
    const deptId = projectDept.get(g.projectId) ?? (g.assigneeId ? personDept.get(g.assigneeId) : undefined);
    return (deptId ? nameOf.get(deptId) : undefined) ?? UNCLASSIFIED_ROLE;
  };
  const tally = (groups: typeof openGroups, listAll: boolean): RoleCount[] => {
    const counts = new Map<string, number>(listAll ? departments.map((d) => [d.name, 0] as const) : []);
    for (const g of groups) counts.set(roleOf(g), (counts.get(roleOf(g)) ?? 0) + g._count._all);
    return [...counts].map(([role, count]) => ({ role, count })).sort(byRole);
  };

  return {
    system: "workspace",
    version: "v1",
    generated_at: now.toISOString(),
    range: { from: win.from, to: win.to },
    // every role the company has is listed (zero included), so Command learns the names it may put in an order; `unclassified` only when it holds something
    data: { tasks: { open_by_role: tally(openGroups, true), overdue: tally(overdueGroups, true), done_7d: done7d } },
  };
}

// ---------- the order ----------

export interface CommandOrderAnswer {
  type: CommandOrderType;
  idempotency_key: string;
  task_id: string;
  number: number;
  role: string;
  created_at: string;
}

const rateLimited = (retryAfterSec: number, message: string) => new DoorError(429, "door.rate_limited", message, undefined, { "retry-after": String(Math.max(1, retryAfterSec)) });

/**
 * `POST /api/v1/command/orders`, type `workspace.create_task`. The task is made as the token's 🤖 account through `createTaskInTx` (the same chain every way of making a task passes:
 * «يضيف ويعدّل», the team rule, an active person), in the space the token belongs to: the role's own project of that space when it has one the account sees, else the space's
 * «مهام فورية» board. Nobody is assigned (a role is not a person, and the rank rule says who may give work to whom: the lead of the role takes it from the board). The first line of the
 * description names the role. Written once however often it is sent: the task, its audit row and the record of the answer are one transaction (`idempotently`), keyed by the company, the
 * token and the sender's `idempotency_key`; the same key with another body is 409.
 */
export async function doorCommandOrder(who: DoorPrincipal, order: CommandOrder): Promise<DoorWrite> {
  const limited = commandOrderLimiter.check(`c:${who.tokenId}`);
  if (!limited.ok) throw rateLimited(limited.retryAfterSec, "Too many orders for this token.");
  commandOrderLimiter.hit(`c:${who.tokenId}`);
  const since = new Date(Date.now() - DAY_MS);
  const placed = await db.idempotencyRecord.count({ where: { tokenId: who.tokenId, createdAt: { gte: since }, key: { contains: ":command.order:" } } });
  if (placed >= DOOR_COMMAND_LIMITS.ordersPerDay) throw rateLimited(3600, "The daily limit of orders for this token was reached.");

  const actor = { userId: who.issuerId, orgId: who.orgId };
  // the door every way of making a task passes (createTask): the section grid's «يضيف ويعدّل»
  await assertMemberCan(actor, "tasks.edit", "section.edit_denied", { spaceGuestsPass: true });

  // a role is a department of THIS company; an unknown one is a typed refusal that writes nothing
  const department = await db.department.findFirst({ where: { orgId: who.orgId, name: order.role }, select: { id: true, name: true } });
  if (!department) throw new DoorError(422, "door.command.unknown_role", "No role of this company has that name. Use a name from open_by_role of the snapshot.", { role: order.role });

  const tz = await orgTimeZone(who.orgId);
  const dueDate = order.due_at === undefined ? undefined : order.due_at ? parseDueInput(order.due_at, tz) : null;
  const place = await placeFor(who, department.id);
  const description = `الدور: ${department.name}${order.details_ar ? `\n\n${order.details_ar}` : ""}`;

  const out = await idempotently(who, "command.order", order.idempotency_key, order, async (tx) => {
    const made = await createTaskInTx(tx, actor, {
      visibility: "SPACE",
      workspaceId: who.workspaceId,
      projectId: place.projectId,
      boardId: place.boardId,
      ...(place.columnId ? { columnId: place.columnId } : {}),
      title: order.title_ar,
      description,
      dueDate,
      door: { apiTokenId: who.tokenId, externalRef: null },
    });
    await tx.auditLog.create({
      data: {
        action: "door.command.order",
        actorId: who.issuerId,
        orgId: who.orgId,
        target: made.id,
        workspaceId: who.workspaceId,
        // the role and the type only: never the title or the details
        meta: { tokenId: who.tokenId, via: "api-door", type: order.type, role: department.name, requestId: who.requestId },
      },
    });
    // task-visibility: the task was made by this very request, in this transaction; only its own number and moment are read back
    const row = await tx.task.findUniqueOrThrow({ where: { id: made.id }, select: { id: true, number: true, createdAt: true } });
    const body: CommandOrderAnswer = { type: order.type, idempotency_key: order.idempotency_key, task_id: row.id, number: row.number, role: department.name, created_at: row.createdAt.toISOString() };
    return { status: 201, body: { data: body } as unknown as Prisma.InputJsonObject, resourceType: "task", resourceId: row.id };
  });
  if (!out.replayed) {
    const a = (out.body as { data: CommandOrderAnswer }).data;
    await afterCommit(() => dispatchEvent(who.orgId, "task.created", { taskId: a.task_id, number: a.number, title: order.title_ar }));
  }
  return out;
}

/** The board the order lands on, in the token's space: the role's own project when the account sees one, else «مهام فورية». */
async function placeFor(who: DoorPrincipal, departmentId: string): Promise<{ projectId: string; boardId: string; columnId?: string }> {
  const projects = await db.project.findMany({
    where: { workspaceId: who.workspaceId, departmentId, systemKey: null, status: { not: "ARCHIVED" } },
    orderBy: { createdAt: "asc" },
    select: { id: true, teamId: true, workspaceId: true, boards: { where: { archived: false }, orderBy: { createdAt: "asc" }, take: 1, select: { id: true } } },
  });
  for (const p of projects) {
    const board = p.boards[0];
    if (board && (await userSeesProject(who.issuerId, p))) return { projectId: p.id, boardId: board.id };
  }
  const inbox = await isFeatureOn(who.orgId, "workInbox");
  const where = await instantBoard(who.workspaceId, inbox);
  return { projectId: where.projectId, boardId: where.boardId, columnId: where.columnId };
}

async function roleLine(role: string): Promise<string> {
  return `الدور: ${role}`;
}
