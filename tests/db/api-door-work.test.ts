import { beforeEach, describe, expect, it } from "vitest";
import type { Prisma } from "@prisma/client";
import * as systemTokensRoute from "@/app/api/system-tokens/route";
import * as tokensRoute from "@/app/api/integrations/api-tokens/route";
import * as tasksRoute from "@/app/api/v1/tasks/route";
import * as taskRoute from "@/app/api/v1/tasks/[id]/route";
import * as boardTasksRoute from "@/app/api/v1/boards/[id]/tasks/route";
import * as moveRoute from "@/app/api/v1/tasks/[id]/move/route";
import * as commentRoute from "@/app/api/v1/tasks/[id]/comments/route";
import * as appCommentsRoute from "@/app/api/tasks/[id]/comments/route";
import * as activityRoute from "@/app/api/v1/tasks/[id]/activity/route";
import * as changesRoute from "@/app/api/v1/tasks/changes/route";
import * as statsRoute from "@/app/api/v1/people/stats/route";
import * as appMoveRoute from "@/app/api/tasks/[id]/move/route";
import * as appTaskRoute from "@/app/api/tasks/[id]/route";
import * as appCompleteRoute from "@/app/api/tasks/[id]/complete/route";
import * as ownerBoardRoute from "@/app/api/owner-board/route";
import { withFeature, type FeatureKey } from "@/lib/features";
import { dayKeyOf } from "@/lib/owner-board";
import { orgTimeZone } from "@/server/services/org-day";
import { failureLimiter } from "@/server/door/limits";
import type { Overview } from "@/server/services/owner-board";
import { call, db, loginAs, logout, makeOrg, makeProject, makeTask, makeTeam, makeUser, makeWorkspace, uid } from "./helpers";

/**
 * «الباب»، section 12 of docs/contracts/workspace-door.v1.md: what «الميديا باير» was given on 2026-11-30 so that a person's task there IS its
 * Workspace card. Through the real route handlers and a real PostgreSQL.
 *
 * The two gates the owner asked for:
 *   - a move through /api/v1 shows in the card's «سجل النشاط» with the right person;
 *   - /api/v1/people/stats equals «لوحة المالك» for the same window.
 * And the two refusals: a token without the scope, and a card of the private space («🌱 خطتي — خاص»), which no token ever sees.
 */

const DOOR = "http://localhost/api/v1";
const PRIVATE_SPACE = "🌱 خطتي — خاص";

beforeEach(() => {
  failureLimiter.reset("unknown");
});

async function setFeature(orgId: string, key: FeatureKey, on: boolean) {
  const org = await db.organization.findUniqueOrThrow({ where: { id: orgId }, select: { settings: true } });
  await db.organization.update({ where: { id: orgId }, data: { settings: withFeature(org.settings, key, on) as Prisma.InputJsonValue } });
}

/**
 * A company; «الإعلانات» (the token's space) with the admin as its manager, the member, a second member (the media buyer), and a guest;
 * the owner's private space with nobody but him; a person of the company who is in neither.
 */
async function world() {
  const team = await makeTeam();
  const buyer = await makeUser({ orgId: team.org.id, role: "MEMBER", name: "ميديا باير" });
  const outsider = await makeUser({ orgId: team.org.id, role: "MEMBER", name: "برّا المساحة" });
  const space = await makeWorkspace(
    team.org.id,
    [{ userId: team.admin.id, role: "ADMIN" }, { userId: team.member.id }, { userId: buyer.id }, { userId: team.guest.id, role: "GUEST" }],
    "الإعلانات",
  );
  const work = await makeProject(space.id, "حملات");
  const secretSpace = await makeWorkspace(team.org.id, [{ userId: team.owner.id, role: "ADMIN" }], PRIVATE_SPACE);
  const secret = await makeProject(secretSpace.id, "خطتي");
  await setFeature(team.org.id, "apiDoor", true);
  const card = (over: Partial<Parameters<typeof makeTask>[0]> = {}) =>
    makeTask({ orgId: team.org.id, workspaceId: space.id, projectId: work.project.id, boardId: work.board.id, columnId: work.todo.id, creatorId: team.member.id, ...over });
  const secretCard = () =>
    makeTask({ orgId: team.org.id, workspaceId: secretSpace.id, projectId: secret.project.id, boardId: secret.board.id, columnId: secret.todo.id, creatorId: team.owner.id, assigneeId: team.owner.id, title: "خطة خاصة" });
  return { ...team, buyer, outsider, space, ...work, secretSpace, secret, card, secretCard };
}
type World = Awaited<ReturnType<typeof world>>;

/** The owner makes the token of «الميديا باير» on «توكنات الأنظمة»: the only way to get the three scopes. */
async function mintSystem(w: World, body: Record<string, unknown> = {}) {
  await loginAs(w.owner.id);
  const r = await call(systemTokensRoute.POST, { url: "http://localhost/api/system-tokens", body: { system: "mediabuyer", workspaceId: w.space.id, ...body } });
  expect(r.status, r.text).toBe(201);
  logout();
  return { token: r.json!["token"] as string, id: (r.json!["item"] as { id: string }).id, permissions: (r.json!["item"] as { permissions: string[] }).permissions };
}

/** A token as v1 always made them, on «الأتمتة»: it holds none of the three. */
async function mintPlain(w: World, permissions = ["tasks.read", "tasks.write"]) {
  await loginAs(w.owner.id);
  const r = await call(tokensRoute.POST, { url: "http://localhost/api/integrations/api-tokens", body: { name: "System 7", permissions, workspaceId: w.space.id, expiresInDays: null } });
  expect(r.status, r.text).toBe(201);
  logout();
  return r.json!["token"] as string;
}

const bearer = (token: string) => ({ authorization: `Bearer ${token}` });
const getTask = (token: string, id: string) => call(taskRoute.GET, { url: `${DOOR}/tasks/${id}`, method: "GET", params: { id }, headers: bearer(token) });
const boardTasks = (token: string, id: string, query = "") => call(boardTasksRoute.GET, { url: `${DOOR}/boards/${id}/tasks${query}`, method: "GET", params: { id }, headers: bearer(token) });
const activity = (token: string, id: string, query = "") => call(activityRoute.GET, { url: `${DOOR}/tasks/${id}/activity${query}`, method: "GET", params: { id }, headers: bearer(token) });
const changes = (token: string, query: string) => call(changesRoute.GET, { url: `${DOOR}/tasks/changes${query}`, method: "GET", headers: bearer(token) });
const stats = (token: string, query = "") => call(statsRoute.GET, { url: `${DOOR}/people/stats${query}`, method: "GET", headers: bearer(token) });
const move = (token: string, id: string, body: unknown, key: string | null = `mb-move-${uid()}-abc`) =>
  call(moveRoute.POST, { url: `${DOOR}/tasks/${id}/move`, method: "POST", params: { id }, body, headers: { ...bearer(token), ...(key ? { "idempotency-key": key } : {}) } });

const comment = (token: string, id: string, body: unknown, key: string | null = `mb-comment-${uid()}-abc`) =>
  call(commentRoute.POST, { url: `${DOOR}/tasks/${id}/comments`, method: "POST", params: { id }, body, headers: { ...bearer(token), ...(key ? { "idempotency-key": key } : {}) } });
const commentsOf = (taskId: string) => db.taskComment.findMany({ where: { taskId }, orderBy: { createdAt: "asc" } });

const errorOf = (res: { json: Record<string, unknown> | null }) => res.json?.["error"] as { code: string; message: string } | undefined;
const dataOf = <T,>(res: { json: Record<string, unknown> | null }) => res.json?.["data"] as T;
type TaskData = { id: string; status: string; description: string | null; column: { id: string; name: string }; finishedAt: string | null; assigneeIds?: string[] };
type ActivityData = { id: string; taskId: string; event: string; at: string; actor: { id: string; name: string } | null; from: { id: string; name: string | null } | null; to: { id: string; name: string | null } | null };

const movesOf = (taskId: string) => db.taskActivity.findMany({ where: { taskId, event: "task.moved" }, orderBy: { createdAt: "asc" } });
const columnOf = async (taskId: string) => (await db.task.findUniqueOrThrow({ where: { id: taskId }, select: { columnId: true } })).columnId;

/** A move made INSIDE Workspace, the way the browser does it. */
async function appMove(userId: string, taskId: string, columnId: string) {
  await loginAs(userId);
  const r = await call(appMoveRoute.POST, { url: `http://localhost/api/tasks/${taskId}/move`, method: "POST", params: { id: taskId }, body: { columnId } });
  logout();
  return r;
}

// ---------------------------------------------------------------------------------------------
// who holds the scopes
// ---------------------------------------------------------------------------------------------

describe("the three scopes are the system's, never picked by hand", () => {
  it("a token of «الميديا باير» made on «توكنات الأنظمة» holds them; «الأتمتة» refuses each of them, for the owner too", async () => {
    const w = await world();
    const mb = await mintSystem(w);
    expect([...mb.permissions].sort()).toEqual(["people.stats.read", "tasks.comment", "tasks.move", "tasks.read", "tasks.read.all", "tasks.write"]);

    for (const who of [w.owner, w.admin]) {
      await loginAs(who.id);
      for (const scope of ["tasks.read.all", "tasks.move", "people.stats.read", "tasks.comment"]) {
        const r = await call(tokensRoute.POST, { url: "http://localhost/api/integrations/api-tokens", body: { name: "by hand", permissions: ["tasks.read", scope], workspaceId: w.space.id, expiresInDays: null } });
        expect(r.status, `${who.name} ${scope}`).toBe(403);
        expect(r.json?.["message"], scope).toBe("door.err.system_only");
      }
    }
    logout();
    expect(await db.apiToken.count({ where: { organizationId: w.org.id } })).toBe(1);
  });
});

// ---------------------------------------------------------------------------------------------
// reading
// ---------------------------------------------------------------------------------------------

describe("tasks.read.all: the open cards of the token's space", () => {
  it("a token WITHOUT the scope still reads only what it made: a person's card is 404 and the board list is 403", async () => {
    const w = await world();
    const plain = await mintPlain(w);
    const card = await w.card({ assigneeId: w.buyer.id });

    expect((await getTask(plain, card.id)).status).toBe(404);
    expect((await activity(plain, card.id)).status).toBe(404);
    const list = await boardTasks(plain, w.board.id);
    expect(list.status).toBe(403);
    expect(errorOf(list)?.code).toBe("door.forbidden");

    // and what it made itself carries no person, exactly as before
    const made = await call(tasksRoute.POST, { url: `${DOOR}/tasks`, method: "POST", body: { title: "من النظام", boardId: w.board.id }, headers: { ...bearer(plain), "idempotency-key": `k-${uid()}-abcdefgh` } });
    expect(made.status).toBe(201);
    const own = await getTask(plain, dataOf<TaskData>(made).id);
    expect(own.status).toBe(200);
    expect(Object.keys(dataOf<Record<string, unknown>>(own))).not.toContain("assigneeIds");
  });

  it("with the scope: a person's card is read by its id and on its board, with the ids of who holds it", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const card = await w.card({ assigneeId: w.buyer.id, title: "حملة الجمعة" });
    await db.taskCoAssignee.create({ data: { taskId: card.id, userId: w.member.id } });
    const archived = await w.card({ title: "مؤرشفة" });
    await db.task.update({ where: { id: archived.id }, data: { archived: true } });

    const one = await getTask(token, card.id);
    expect(one.status, one.text).toBe(200);
    expect(dataOf<TaskData>(one)).toMatchObject({ id: card.id, status: "open", column: { id: w.todo.id, name: "todo" }, assigneeIds: [w.buyer.id, w.member.id] });

    const list = await boardTasks(token, w.board.id);
    expect(list.status).toBe(200);
    expect(dataOf<TaskData[]>(list).map((t) => t.id)).toEqual([card.id]);
    expect(list.json?.["nextCursor"]).toBeNull();
    // nothing but the contract's fields: no creator, no space, no company
    expect(Object.keys(dataOf<Record<string, unknown>[]>(list)[0]!).sort()).toEqual(
      ["assigneeIds", "boardId", "column", "createdAt", "description", "dueDate", "externalRef", "finishedAt", "id", "number", "priority", "status", "title", "updatedAt"].sort(),
    );
  });

  it("the DESCRIPTION of a card the token did not write never leaves (it can hold a chat message); the token's own description does", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    // what «اعمل منها مهمة» writes: the message, its author and its link, on a card open to the whole space
    const fromChat = await w.card({ assigneeId: w.buyer.id, title: "اتصل بالزبون" });
    await db.task.update({ where: { id: fromChat.id }, data: { description: "نص رسالة من الدردشة فيه اسم ورقم\n\nمن رسالة Member بالدردشة: /chat/c1?m=m1" } });
    const made = await call(tasksRoute.POST, { url: `${DOOR}/tasks`, method: "POST", body: { title: "من الميديا باير", description: "وصف كتبه النظام نفسه", boardId: w.board.id }, headers: { ...bearer(token), "idempotency-key": `k-${uid()}-abcdefgh` } });
    const ownId = dataOf<TaskData>(made).id;
    const since = new Date(Date.now() - 60_000).toISOString();
    expect((await appMove(w.member.id, fromChat.id, w.done.id)).status).toBe(200);

    const answers = [
      await getTask(token, fromChat.id),
      await boardTasks(token, w.board.id),
      await changes(token, `?since=${encodeURIComponent(since)}`),
      await move(token, fromChat.id, { columnId: w.todo.id, actorUserId: w.buyer.id }),
    ];
    for (const res of answers) {
      expect(res.status, res.text).toBe(200);
      expect(res.text).not.toContain("نص رسالة من الدردشة");
      expect(res.text).not.toContain("/chat/c1");
    }
    expect(dataOf<TaskData>(answers[0]!)).toMatchObject({ id: fromChat.id, description: null });
    // its own card: the description it sent comes back, on the same routes
    expect(dataOf<TaskData>(await getTask(token, ownId)).description).toBe("وصف كتبه النظام نفسه");
    expect(dataOf<TaskData[]>(answers[1]!).find((t) => t.id === ownId)?.description).toBe("وصف كتبه النظام نفسه");
  });

  it("the board list pages with limit and cursor", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const ids: string[] = [];
    for (let i = 0; i < 3; i++) ids.push((await w.card({ title: `بطاقة ${i}` })).id);

    const first = await boardTasks(token, w.board.id, "?limit=2");
    const seen = dataOf<TaskData[]>(first).map((t) => t.id);
    expect(seen).toHaveLength(2);
    const next = await boardTasks(token, w.board.id, `?limit=2&cursor=${first.json?.["nextCursor"] as string}`);
    seen.push(...dataOf<TaskData[]>(next).map((t) => t.id));
    expect(next.json?.["nextCursor"]).toBeNull();
    expect([...seen].sort()).toEqual([...ids].sort());

    // a cursor is a card of this list or nothing: a card of the private space, or no card at all, is the same 422
    const hidden = await w.secretCard();
    for (const cursor of [hidden.id, "no-such-card"]) {
      const bad = await boardTasks(token, w.board.id, `?cursor=${cursor}`);
      expect(bad.status, cursor).toBe(422);
      expect(errorOf(bad)?.code, cursor).toBe("door.validation_failed");
    }
  });

  it("a card of the PRIVATE space is never visible: by id, by its board, in its log, to a move, in the changes; though the owner made the token", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const hidden = await w.secretCard();
    const since = new Date(Date.now() - 60_000).toISOString();
    // the owner works on his private card inside the app: a line of its log is written
    expect((await appMove(w.owner.id, hidden.id, w.secret.done.id)).status).toBe(200);
    expect(await movesOf(hidden.id)).toHaveLength(1);

    const byId = await getTask(token, hidden.id);
    expect(byId.status).toBe(404);
    expect(errorOf(byId)?.code).toBe("door.not_found");
    const byBoard = await boardTasks(token, w.secret.board.id);
    expect(byBoard.status).toBe(404);
    expect(errorOf(byBoard)?.code).toBe("door.board_not_found");
    expect((await activity(token, hidden.id)).status).toBe(404);

    const moved = await move(token, hidden.id, { columnId: w.secret.todo.id, actorUserId: w.owner.id });
    expect(moved.status).toBe(404);
    expect(await columnOf(hidden.id)).toBe(w.secret.done.id);
    expect(await movesOf(hidden.id)).toHaveLength(1);

    const feed = await changes(token, `?since=${encodeURIComponent(since)}`);
    expect(feed.status).toBe(200);
    expect(JSON.stringify(feed.json)).not.toContain(hidden.id);
    expect(JSON.stringify(feed.json)).not.toContain("خطة خاصة");
  });

  it("a card «المعنيين بس» of the token's own space is hidden the same way, and so is another company's card", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const closed = await w.card({ assigneeId: w.buyer.id, title: "للمعنيين" });
    await db.task.update({ where: { id: closed.id }, data: { visibility: "PARTICIPANTS" } });
    const other = await world();
    const foreign = await other.card();

    for (const id of [closed.id, foreign.id]) {
      expect((await getTask(token, id)).status, id).toBe(404);
      expect((await activity(token, id)).status, id).toBe(404);
      expect((await move(token, id, { columnId: w.done.id })).status, id).toBe(404);
    }
    expect(dataOf<TaskData[]>(await boardTasks(token, w.board.id))).toEqual([]);
    expect((await boardTasks(token, other.board.id)).status).toBe(404);
    expect(await columnOf(closed.id)).toBe(w.todo.id);
  });
});

// ---------------------------------------------------------------------------------------------
// the move
// ---------------------------------------------------------------------------------------------

describe("POST /api/v1/tasks/:id/move", () => {
  it("GATE: a move through v1 is in the card's «سجل النشاط» with the person who moved it, and finishing sets the finish time as the app does", async () => {
    const w = await world();
    const { token, id: tokenId } = await mintSystem(w);
    const card = await w.card({ assigneeId: w.buyer.id });

    const res = await move(token, card.id, { columnId: w.done.id, actorUserId: w.buyer.id });
    expect(res.status, res.text).toBe(200);
    expect(dataOf<TaskData>(res)).toMatchObject({ id: card.id, status: "done", column: { id: w.done.id, name: "done" } });
    expect(dataOf<TaskData>(res).finishedAt).not.toBeNull();

    // the database: ONE task.moved line, under the media buyer, with the two columns; completedAt set
    const lines = await movesOf(card.id);
    expect(lines).toHaveLength(1);
    expect(lines[0]).toMatchObject({ actorId: w.buyer.id, meta: { from: w.todo.id, to: w.done.id } });
    expect((await db.task.findUniqueOrThrow({ where: { id: card.id } })).completedAt).not.toBeNull();

    // the app: the owner opens the card and reads the line with the right name
    await loginAs(w.owner.id);
    const detail = await call(appTaskRoute.GET, { url: `http://localhost/api/tasks/${card.id}`, method: "GET", params: { id: card.id } });
    logout();
    expect(detail.status).toBe(200);
    const shown = (detail.json?.["task"] as { activities: { event: string; actor: { id: string; name: string } }[] }).activities.filter((a) => a.event === "task.moved");
    expect(shown).toHaveLength(1);
    expect(shown[0]?.actor).toEqual({ id: w.buyer.id, name: "ميديا باير" });

    // the audit trail says which token did it, for whom: never the title
    const audit = await db.auditLog.findMany({ where: { orgId: w.org.id, action: "door.task.moved" } });
    expect(audit).toHaveLength(1);
    expect(audit[0]).toMatchObject({ actorId: w.buyer.id, target: card.id, meta: { tokenId, via: "api-door", from: w.todo.id, to: w.done.id, named: true } });
    expect(JSON.stringify(audit[0])).not.toContain(card.title);

    // moved back out: open again, the finish time cleared, a second line
    const back = await move(token, card.id, { columnId: w.todo.id, actorUserId: w.buyer.id });
    expect(dataOf<TaskData>(back)).toMatchObject({ status: "open", finishedAt: null });
    expect((await db.task.findUniqueOrThrow({ where: { id: card.id } })).completedAt).toBeNull();
    expect(await movesOf(card.id)).toHaveLength(2);
  });

  it("nobody named: the move is the token's own identity (its maker here), and `position` places the card in the column", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const first = await w.card();
    const second = await w.card();
    await move(token, first.id, { columnId: w.done.id });
    const res = await move(token, second.id, { columnId: w.done.id, position: 0 });
    expect(res.status, res.text).toBe(200);

    expect((await movesOf(second.id))[0]?.actorId).toBe(w.owner.id);
    const audit = await db.auditLog.findFirst({ where: { orgId: w.org.id, action: "door.task.moved", target: second.id } });
    expect(audit?.meta).toMatchObject({ named: false });
    const inDone = await db.task.findMany({ where: { columnId: w.done.id }, orderBy: { position: "asc" }, select: { id: true } });
    expect(inDone.map((t) => t.id)).toEqual([second.id, first.id]);
  });

  it("a token WITHOUT tasks.move is refused (403) and nothing moves", async () => {
    const w = await world();
    const plain = await mintPlain(w);
    const made = await call(tasksRoute.POST, { url: `${DOOR}/tasks`, method: "POST", body: { title: "من النظام", boardId: w.board.id }, headers: { ...bearer(plain), "idempotency-key": `k-${uid()}-abcdefgh` } });
    const id = dataOf<TaskData>(made).id;

    const res = await move(plain, id, { columnId: w.done.id });
    expect(res.status).toBe(403);
    expect(errorOf(res)?.code).toBe("door.forbidden");
    expect(await columnOf(id)).toBe(w.todo.id);
    expect(await movesOf(id)).toHaveLength(0);
  });

  it("a name the token may not use is ONE refusal (422), never a silent move under another name", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const card = await w.card();
    const elsewhere = await makeUser({ orgId: (await makeOrg()).id, role: "OWNER", name: "شركة تانية" });
    const stopped = await makeUser({ orgId: w.org.id, role: "MEMBER", name: "موقوف" });
    await db.workspaceMember.create({ data: { workspaceId: w.space.id, userId: stopped.id, role: "MEMBER" } });
    await db.organizationMember.update({ where: { organizationId_userId: { organizationId: w.org.id, userId: stopped.id } }, data: { status: "SUSPENDED" } });

    for (const [why, actorUserId] of [["unknown", "no-such-person"], ["outside the space", w.outsider.id], ["another company", elsewhere.id], ["suspended", stopped.id]] as const) {
      const res = await move(token, card.id, { columnId: w.done.id, actorUserId });
      expect(res.status, why).toBe(422);
      expect(errorOf(res)?.code, why).toBe("door.actor_not_allowed");
    }
    expect(await columnOf(card.id)).toBe(w.todo.id);
    expect(await movesOf(card.id)).toHaveLength(0);
    expect(await db.auditLog.count({ where: { orgId: w.org.id, action: "door.task.moved" } })).toBe(0);
  });

  it("the three scopes are the OWNER rank's: a maker who is demoted keeps the token WITHOUT them (no move in a colleague's name, no people, no numbers)", async () => {
    const w = await world();
    const partner = await makeUser({ orgId: w.org.id, role: "OWNER", name: "شريك" });
    await db.organizationMember.update({ where: { organizationId_userId: { organizationId: w.org.id, userId: partner.id } }, data: { primaryOwner: false } });
    await loginAs(partner.id);
    const made = await call(systemTokensRoute.POST, { url: "http://localhost/api/system-tokens", body: { system: "mediabuyer", workspaceId: w.space.id } });
    expect(made.status, made.text).toBe(201);
    logout();
    const token = made.json!["token"] as string;
    const card = await w.card({ assigneeId: w.buyer.id });
    expect((await getTask(token, card.id)).status).toBe(200);

    // the partner becomes a member who still manages integrations and is in the space: the token lives, as a plain v1 token
    for (const role of ["ADMIN", "MEMBER"] as const) {
      await db.organizationMember.update({ where: { organizationId_userId: { organizationId: w.org.id, userId: partner.id } }, data: { role, capabilities: ["integrations.manage"] } });
      await db.workspaceMember.upsert({ where: { workspaceId_userId: { workspaceId: w.space.id, userId: partner.id } }, create: { workspaceId: w.space.id, userId: partner.id, role: "ADMIN" }, update: {} });

      for (const actorUserId of [w.owner.id, w.admin.id, w.buyer.id, undefined]) {
        const res = await move(token, card.id, { columnId: w.done.id, ...(actorUserId ? { actorUserId } : {}) });
        expect(res.status, `${role} ${actorUserId}`).toBe(403);
        expect(errorOf(res)?.code).toBe("door.forbidden");
      }
      expect((await getTask(token, card.id)).status, role).toBe(404);
      expect((await boardTasks(token, w.board.id)).status, role).toBe(403);
      expect((await stats(token)).status, role).toBe(403);
      // what v1 always gave it still works
      const own = await call(tasksRoute.POST, { url: `${DOOR}/tasks`, method: "POST", body: { title: "من النظام", boardId: w.board.id }, headers: { ...bearer(token), "idempotency-key": `k-${uid()}-abcdefgh` } });
      expect(own.status, role).toBe(201);
      expect(Object.keys(dataOf<Record<string, unknown>>(await getTask(token, dataOf<TaskData>(own).id)))).not.toContain("assigneeIds");
    }
    expect(await columnOf(card.id)).toBe(w.todo.id);
    expect(await movesOf(card.id)).toHaveLength(0);

    // an owner again: the scopes are back, nothing had to be re-made
    await db.organizationMember.update({ where: { organizationId_userId: { organizationId: w.org.id, userId: partner.id } }, data: { role: "OWNER" } });
    expect((await move(token, card.id, { columnId: w.done.id, actorUserId: w.buyer.id })).status).toBe(200);
  });

  it("«باسم مين»: a token that acts as a 🤖 account moves as it when nobody is named, and as the person when one is", async () => {
    const w = await world();
    const bot = await makeUser({ orgId: w.org.id, role: "MEMBER", name: "ميوز 🤖" });
    await db.organizationMember.update({ where: { organizationId_userId: { organizationId: w.org.id, userId: bot.id } }, data: { agent: true } });
    await db.workspaceMember.create({ data: { workspaceId: w.space.id, userId: bot.id, role: "MEMBER" } });
    const { token } = await mintSystem(w, { actsAsId: bot.id });
    const card = await w.card({ assigneeId: w.buyer.id });

    expect((await move(token, card.id, { columnId: w.done.id })).status).toBe(200);
    expect((await move(token, card.id, { columnId: w.todo.id, actorUserId: w.buyer.id })).status).toBe(200);
    expect((await movesOf(card.id)).map((m) => m.actorId)).toEqual([bot.id, w.buyer.id]);
    const audit = await db.auditLog.findMany({ where: { orgId: w.org.id, action: "door.task.moved" }, orderBy: { createdAt: "asc" } });
    expect(audit.map((a) => [a.actorId, (a.meta as { named: boolean }).named])).toEqual([[bot.id, false], [w.buyer.id, true]]);
  });

  it("the rules for who may move a card stay the app's: a partner of the space who cannot drag it cannot be moved for either", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const card = await w.card();

    // the app refuses the guest's own drag ...
    const direct = await appMove(w.guest.id, card.id, w.done.id);
    expect(direct.status).toBe(403);
    // ... and the door gives the same verdict when the token names the guest
    const res = await move(token, card.id, { columnId: w.done.id, actorUserId: w.guest.id });
    expect(res.status).toBe(403);
    expect(errorOf(res)?.code).toBe("door.forbidden");
    expect(await columnOf(card.id)).toBe(w.todo.id);
    expect(await movesOf(card.id)).toHaveLength(0);
    expect(await db.auditLog.count({ where: { orgId: w.org.id, action: "door.task.moved" } })).toBe(0);
  });

  it("the same Idempotency-Key and body moves once and answers twice; a different body under it is 409; no key is 400", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const card = await w.card();
    const key = `mb-move-${uid()}-same`;

    const first = await move(token, card.id, { columnId: w.done.id, actorUserId: w.buyer.id }, key);
    // somebody moves it back inside the app: a blind retry of the old request must NOT move it again
    expect((await appMove(w.member.id, card.id, w.todo.id)).status).toBe(200);
    const again = await move(token, card.id, { actorUserId: w.buyer.id, columnId: w.done.id }, key);
    expect(first.status).toBe(200);
    expect(again.status).toBe(200);
    expect(again.headers.get("idempotent-replayed")).toBe("true");
    expect(again.json).toEqual(first.json);
    expect(await columnOf(card.id)).toBe(w.todo.id);
    expect((await movesOf(card.id)).map((m) => m.actorId)).toEqual([w.buyer.id, w.member.id]);
    expect(await db.auditLog.count({ where: { orgId: w.org.id, action: "door.task.moved", target: card.id } })).toBe(1);

    const other = await move(token, card.id, { columnId: w.todo.id, actorUserId: w.buyer.id }, key);
    expect(other.status).toBe(409);
    expect(errorOf(other)?.code).toBe("door.idempotency_conflict");

    const noKey = await move(token, card.id, { columnId: w.done.id }, null);
    expect(noKey.status).toBe(400);
    expect(errorOf(noKey)?.code).toBe("door.idempotency_key_required");
  });

  it("a project's required field stops a finish as it does in the app, and the answer names the field", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    await setFeature(w.org.id, "customFields", true);
    await db.projectField.create({ data: { orgId: w.org.id, projectId: w.project.id, label: "الميزانية", type: "NUMBER", required: true, position: 1 } });
    const card = await w.card({ assigneeId: w.buyer.id });

    const res = await move(token, card.id, { columnId: w.done.id, actorUserId: w.buyer.id });
    expect(res.status, res.text).toBe(422);
    expect(res.json?.["error"]).toMatchObject({ code: "door.validation_failed", details: { missing: ["الميزانية"] } });
    expect(await columnOf(card.id)).toBe(w.todo.id);
    expect(await db.auditLog.count({ where: { orgId: w.org.id, action: "door.task.moved" } })).toBe(0);
  });

  it("a column of another board is 404; an unknown field and a customer field are 422; nothing moves", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const card = await w.card();
    const otherBoard = await makeProject(w.space.id, "مشروع تاني");

    const wrong = await move(token, card.id, { columnId: otherBoard.done.id });
    expect(wrong.status).toBe(404);
    expect(errorOf(wrong)?.code).toBe("door.column_not_found");
    const extra = await move(token, card.id, { columnId: w.done.id, assigneeId: w.buyer.id });
    expect(extra.status).toBe(422);
    expect(errorOf(extra)?.code).toBe("door.validation_failed");
    const customer = await move(token, card.id, { columnId: w.done.id, customerPhone: "x" });
    expect(customer.status).toBe(422);
    expect(errorOf(customer)?.code).toBe("door.customer_data_rejected");
    expect(await columnOf(card.id)).toBe(w.todo.id);
  });
});

// ---------------------------------------------------------------------------------------------
// a comment
// ---------------------------------------------------------------------------------------------

describe("many door writes at the same moment", () => {
  // the test database's pool is about nine connections: these bursts are larger than it
  it("20 comments with different keys at once all succeed, each written once with its record and audit row; the rest of the app is not held up", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const card = await w.card({ assigneeId: w.buyer.id });

    const started = Date.now();
    const burst = Promise.all(Array.from({ length: 20 }, (_, i) => comment(token, card.id, { text: `تعليق ${i}`, actorUserId: w.buyer.id })));
    // a plain read by somebody else, in the middle of the burst
    const bystander = db.organization.findUnique({ where: { id: w.org.id }, select: { id: true } }).then(() => Date.now() - started);
    const results = await burst;

    expect(results.map((r) => r.status)).toEqual(Array(20).fill(201));
    expect(await bystander).toBeLessThan(3_000);
    expect(Date.now() - started).toBeLessThan(15_000);
    expect(await commentsOf(card.id)).toHaveLength(20);
    expect(new Set((await commentsOf(card.id)).map((c) => c.body)).size).toBe(20);
    expect(await db.auditLog.count({ where: { orgId: w.org.id, action: "door.task.commented" } })).toBe(20);
    expect(await db.idempotencyRecord.count({ where: { organizationId: w.org.id, key: { contains: ":task.comment:" } } })).toBe(20);
  });

  it("12 moves of 12 cards at once all succeed, and 12 identical comments under ONE key write one comment", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const cards = await Promise.all(Array.from({ length: 12 }, () => w.card({ assigneeId: w.buyer.id })));

    const moves = await Promise.all(cards.map((c) => move(token, c.id, { columnId: w.done.id, actorUserId: w.buyer.id })));
    expect(moves.map((r) => r.status)).toEqual(Array(12).fill(200));
    expect(await db.taskActivity.count({ where: { taskId: { in: cards.map((c) => c.id) }, event: "task.moved" } })).toBe(12);
    expect(await db.auditLog.count({ where: { orgId: w.org.id, action: "door.task.moved" } })).toBe(12);

    const key = `mb-comment-${uid()}-burst`;
    const twins = await Promise.all(Array.from({ length: 12 }, () => comment(token, cards[0]!.id, { text: "مرة وحدة", actorUserId: w.buyer.id }, key)));
    expect(twins.map((r) => r.status)).toEqual(Array(12).fill(201));
    expect(new Set(twins.map((r) => (r.json?.["data"] as { id: string }).id)).size).toBe(1);
    expect(twins.filter((r) => r.headers.get("idempotent-replayed") === "true")).toHaveLength(11);
    expect(await commentsOf(cards[0]!.id)).toHaveLength(1);
    expect(await db.auditLog.count({ where: { orgId: w.org.id, action: "door.task.commented" } })).toBe(1);
  });
});

describe("POST /api/v1/tasks/:id/comments", () => {
  const TEXT = "خلصت تجهيز الحملة، ناقص الموافقة على الميزانية";

  it("a comment through v1 is the person's comment: on the card, in its log, in the app, in the audit trail; the answer carries no text", async () => {
    const w = await world();
    const { token, id: tokenId } = await mintSystem(w);
    const card = await w.card({ assigneeId: w.buyer.id });
    const since = new Date(Date.now() - 1_000).toISOString();

    const res = await comment(token, card.id, { text: `  ${TEXT}  `, actorUserId: w.buyer.id });
    expect(res.status, res.text).toBe(201);
    const data = dataOf<{ id: string; taskId: string; at: string }>(res);
    expect(Object.keys(data).sort()).toEqual(["at", "id", "taskId"]);
    expect(data.taskId).toBe(card.id);
    expect(res.text).not.toContain("الحملة");

    // the database: one comment, by the media buyer, trimmed; one `task.commented` line under them
    const rows = await commentsOf(card.id);
    expect(rows).toHaveLength(1);
    expect(rows[0]).toMatchObject({ id: data.id, authorId: w.buyer.id, body: TEXT });
    const lines = await db.taskActivity.findMany({ where: { taskId: card.id, event: "task.commented" } });
    expect(lines.map((l) => l.actorId)).toEqual([w.buyer.id]);

    // the app: the owner opens the card's comments and reads it under the right name
    await loginAs(w.owner.id);
    const shown = await call(appCommentsRoute.GET, { url: `http://localhost/api/tasks/${card.id}/comments`, method: "GET", params: { id: card.id } });
    logout();
    expect((shown.json?.["comments"] as { body: string; author: { id: string; name: string } }[])[0]).toMatchObject({ body: TEXT, author: { id: w.buyer.id, name: "ميديا باير" } });

    // the audit trail: the token, the person, the comment's id: never its text
    const audit = await db.auditLog.findMany({ where: { orgId: w.org.id, action: "door.task.commented" } });
    expect(audit).toHaveLength(1);
    expect(audit[0]).toMatchObject({ actorId: w.buyer.id, target: card.id, meta: { tokenId, via: "api-door", commentId: data.id, named: true } });
    expect(JSON.stringify(audit[0])).not.toContain("الحملة");

    // and the door's own log and changes say THAT a comment was written, by whom, never what
    const log = await activity(token, card.id);
    expect(dataOf<ActivityData[]>(log)[0]).toMatchObject({ event: "task.commented", actor: { id: w.buyer.id }, from: null, to: null });
    const feed = await changes(token, `?since=${encodeURIComponent(since)}`);
    expect(dataOf<ActivityData[]>(feed).map((r) => r.event)).toEqual(["task.commented"]);
    for (const answer of [log, feed]) expect(answer.text).not.toContain("الحملة");
  });

  it("nobody named: the comment is the token's own identity: its 🤖 account when it has one, else its maker", async () => {
    const w = await world();
    const bot = await makeUser({ orgId: w.org.id, role: "MEMBER", name: "ميوز 🤖" });
    await db.organizationMember.update({ where: { organizationId_userId: { organizationId: w.org.id, userId: bot.id } }, data: { agent: true } });
    await db.workspaceMember.create({ data: { workspaceId: w.space.id, userId: bot.id, role: "MEMBER" } });
    const asBot = await mintSystem(w, { actsAsId: bot.id });
    const asOwner = await mintSystem(w);
    const card = await w.card();

    expect((await comment(asBot.token, card.id, { text: "من البوت" })).status).toBe(201);
    expect((await comment(asOwner.token, card.id, { text: "من صاحب المفتاح" })).status).toBe(201);
    expect((await comment(asBot.token, card.id, { text: "باسم الشخص", actorUserId: w.buyer.id })).status).toBe(201);
    expect((await commentsOf(card.id)).map((c) => c.authorId)).toEqual([bot.id, w.owner.id, w.buyer.id]);
    const audit = await db.auditLog.findMany({ where: { orgId: w.org.id, action: "door.task.commented" }, orderBy: { createdAt: "asc" } });
    expect(audit.map((a) => (a.meta as { named: boolean }).named)).toEqual([false, false, true]);
  });

  it("REFUSED for a card the token may not read: the private space, «المعنيين بس», another company; nothing is written anywhere", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const hidden = await w.secretCard();
    const closed = await w.card({ assigneeId: w.buyer.id });
    await db.task.update({ where: { id: closed.id }, data: { visibility: "PARTICIPANTS" } });
    const other = await world();
    const foreign = await other.card();

    for (const [why, id, actorUserId] of [["private space", hidden.id, w.owner.id], ["participants only", closed.id, w.buyer.id], ["another company", foreign.id, undefined], ["no such card", "no-such-card", undefined]] as const) {
      const res = await comment(token, id, { text: TEXT, ...(actorUserId ? { actorUserId } : {}) });
      expect(res.status, why).toBe(404);
      expect(errorOf(res)?.code, why).toBe("door.not_found");
    }
    expect(await db.taskComment.count({ where: { taskId: { in: [hidden.id, closed.id, foreign.id] } } })).toBe(0);
    expect(await db.taskActivity.count({ where: { taskId: { in: [hidden.id, closed.id, foreign.id] }, event: "task.commented" } })).toBe(0);
    expect(await db.auditLog.count({ where: { action: "door.task.commented", orgId: { in: [w.org.id, other.org.id] } } })).toBe(0);
  });

  it("a token WITHOUT tasks.comment is refused (403): a plain v1 token, and a system token born before the scope existed", async () => {
    const w = await world();
    const card = await w.card();
    const plain = await mintPlain(w);
    const older = await mintSystem(w);
    await db.apiToken.update({ where: { id: older.id }, data: { permissions: ["tasks.write", "tasks.read", "tasks.read.all", "tasks.move", "people.stats.read"] } });

    for (const token of [plain, older.token]) {
      const res = await comment(token, card.id, { text: TEXT });
      expect(res.status).toBe(403);
      expect(errorOf(res)?.code).toBe("door.forbidden");
    }
    expect(await commentsOf(card.id)).toHaveLength(0);
    // what the older token was born with still works
    expect((await move(older.token, card.id, { columnId: w.done.id })).status).toBe(200);
  });

  it("a name the token may not use is 422; a person who may not write on the card is the app's 403; nothing is written", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const card = await w.card();

    for (const actorUserId of ["no-such-person", w.outsider.id]) {
      const res = await comment(token, card.id, { text: TEXT, actorUserId });
      expect(res.status, actorUserId).toBe(422);
      expect(errorOf(res)?.code).toBe("door.actor_not_allowed");
    }
    const guest = await comment(token, card.id, { text: TEXT, actorUserId: w.guest.id });
    expect(guest.status).toBe(403);
    expect(errorOf(guest)?.code).toBe("door.forbidden");
    expect(await commentsOf(card.id)).toHaveLength(0);
    expect(await db.auditLog.count({ where: { orgId: w.org.id, action: "door.task.commented" } })).toBe(0);
  });

  it("the same Idempotency-Key writes ONE comment: sent again, and sent twice at the same moment; a different text under it is 409; no key is 400", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const card = await w.card();
    const key = `mb-comment-${uid()}-same`;

    const first = await comment(token, card.id, { text: TEXT, actorUserId: w.buyer.id }, key);
    const again = await comment(token, card.id, { actorUserId: w.buyer.id, text: TEXT }, key);
    expect(first.status).toBe(201);
    expect(again.status).toBe(201);
    expect(again.headers.get("idempotent-replayed")).toBe("true");
    expect(again.json).toEqual(first.json);
    expect(await commentsOf(card.id)).toHaveLength(1);

    const twinKey = `mb-comment-${uid()}-twin`;
    const twins = await Promise.all([1, 2, 3].map(() => comment(token, card.id, { text: "مرة وحدة بس", actorUserId: w.buyer.id }, twinKey)));
    expect(twins.map((t) => t.status)).toEqual([201, 201, 201]);
    expect(new Set(twins.map((t) => (t.json?.["data"] as { id: string }).id)).size).toBe(1);
    expect(twins.filter((t) => t.headers.get("idempotent-replayed") === "true")).toHaveLength(2);
    expect((await commentsOf(card.id)).map((c) => c.body)).toEqual([TEXT, "مرة وحدة بس"]);
    expect(await db.auditLog.count({ where: { orgId: w.org.id, action: "door.task.commented" } })).toBe(2);

    const other = await comment(token, card.id, { text: "نص تاني", actorUserId: w.buyer.id }, key);
    expect(other.status).toBe(409);
    expect(errorOf(other)?.code).toBe("door.idempotency_conflict");
    const noKey = await comment(token, card.id, { text: TEXT }, null);
    expect(noKey.status).toBe(400);
    expect(errorOf(noKey)?.code).toBe("door.idempotency_key_required");
    expect(await commentsOf(card.id)).toHaveLength(2);
  });

  it("the text is short and the body is strict: empty, too long, an unknown field and a customer field are 422", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const card = await w.card();

    for (const body of [{}, { text: "" }, { text: "   " }, { text: "ن".repeat(2001) }, { text: TEXT, body: "x" }, { text: TEXT, visibility: "PRIVATE" }, { text: 5 }]) {
      const res = await comment(token, card.id, body);
      expect(res.status, JSON.stringify(body).slice(0, 40)).toBe(422);
      expect(errorOf(res)?.code).toBe("door.validation_failed");
    }
    const customer = await comment(token, card.id, { text: TEXT, customerPhone: "x" });
    expect(customer.status).toBe(422);
    expect(errorOf(customer)?.code).toBe("door.customer_data_rejected");
    expect((await comment(token, card.id, { text: "ن".repeat(2000) })).status).toBe(201);
    expect(await commentsOf(card.id)).toHaveLength(1);
  });
});

// ---------------------------------------------------------------------------------------------
// the log and the changes
// ---------------------------------------------------------------------------------------------

describe("GET /api/v1/tasks/:id/activity and /tasks/changes", () => {
  it("the log: event, who, when, the column names of a move, newest first; nothing else of a line leaves", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const card = await w.card();
    await db.taskActivity.create({ data: { taskId: card.id, actorId: w.member.id, event: "task.commented", meta: { excerpt: "نص تعليق سري" }, createdAt: new Date(Date.now() - 5_000) } });
    expect((await appMove(w.member.id, card.id, w.done.id)).status).toBe(200);

    const res = await activity(token, card.id);
    expect(res.status, res.text).toBe(200);
    const rows = dataOf<ActivityData[]>(res);
    expect(rows.map((r) => r.event)).toEqual(["task.moved", "task.commented"]);
    expect(rows[0]).toMatchObject({ taskId: card.id, actor: { id: w.member.id, name: "Member" }, from: { id: w.todo.id, name: "todo" }, to: { id: w.done.id, name: "done" } });
    expect(new Date(rows[0]!.at).getTime()).toBeGreaterThan(Date.now() - 60_000);
    expect(rows[1]).toMatchObject({ actor: { id: w.member.id, name: "Member" }, from: null, to: null });
    expect(Object.keys(rows[0]!).sort()).toEqual(["actor", "at", "event", "from", "id", "taskId", "to"]);
    expect(res.text).not.toContain("نص تعليق سري");
    expect(res.text).not.toContain("meta");

    // one line a page
    const page = await activity(token, card.id, "?limit=1");
    expect(dataOf<ActivityData[]>(page)).toHaveLength(1);
    const rest = await activity(token, card.id, `?limit=1&cursor=${page.json?.["nextCursor"] as string}`);
    expect(dataOf<ActivityData[]>(rest).map((r) => r.event)).toEqual(["task.commented"]);
    expect(rest.json?.["nextCursor"]).toBeNull();

    // a cursor is a line of this card's log or nothing: a line of another card's log is 422
    const other = await w.card();
    const foreign = await db.taskActivity.create({ data: { taskId: other.id, actorId: w.member.id, event: "task.updated" } });
    expect((await activity(token, card.id, `?cursor=${foreign.id}`)).status).toBe(422);
  });

  it("finishing a card with the TICK BOX inside Workspace reaches the sender too: the line says where the card went, and the card is done", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const card = await w.card({ assigneeId: w.buyer.id });
    const since = new Date(Date.now() - 1_000).toISOString();
    const tick = async (complete: boolean) => {
      await loginAs(w.buyer.id);
      const r = await call(appCompleteRoute.POST, { url: `http://localhost/api/tasks/${card.id}/complete`, method: "POST", params: { id: card.id }, body: { complete } });
      logout();
      expect(r.status, r.text).toBe(200);
    };
    await tick(true);
    const done = dataOf<(ActivityData & { task: TaskData })[]>(await changes(token, `?since=${encodeURIComponent(since)}`));
    expect(done).toHaveLength(1);
    expect(done[0]).toMatchObject({ event: "task.completed", actor: { id: w.buyer.id }, from: null, to: { id: w.done.id, name: "done" }, task: { id: card.id, status: "done", column: { id: w.done.id } } });

    await tick(false);
    const log = dataOf<ActivityData[]>(await activity(token, card.id));
    expect(log.map((r) => [r.event, r.to?.name])).toEqual([["task.reopened", "todo"], ["task.completed", "done"]]);
  });

  it("a token that may not see people (plain tasks.read) reads the log of ITS OWN card with no person in it", async () => {
    const w = await world();
    const plain = await mintPlain(w);
    const made = await call(tasksRoute.POST, { url: `${DOOR}/tasks`, method: "POST", body: { title: "من النظام", boardId: w.board.id }, headers: { ...bearer(plain), "idempotency-key": `k-${uid()}-abcdefgh` } });
    const id = dataOf<TaskData>(made).id;
    expect((await appMove(w.member.id, id, w.done.id)).status).toBe(200);

    const res = await activity(plain, id);
    expect(res.status, res.text).toBe(200);
    const moved = dataOf<ActivityData[]>(res).find((r) => r.event === "task.moved");
    expect(moved).toMatchObject({ actor: null, to: { id: w.done.id, name: "done" } });
    expect(res.text).not.toContain(w.member.id);
    expect(res.text).not.toContain("Member");

    const feed = await changes(plain, `?since=${encodeURIComponent(new Date(Date.now() - 60_000).toISOString())}`);
    expect(feed.status).toBe(200);
    expect(dataOf<(ActivityData & { task: TaskData })[]>(feed).every((c) => c.actor === null && c.taskId === id)).toBe(true);
    expect(feed.text).not.toContain("assigneeIds");
  });

  it("GATE: a move made INSIDE Workspace reaches the sender through the changes, oldest first, with the card as it is now", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    const a = await w.card({ assigneeId: w.buyer.id });
    const b = await w.card();
    const since = new Date(Date.now() - 1_000).toISOString();
    expect((await appMove(w.buyer.id, a.id, w.done.id)).status).toBe(200);
    expect((await appMove(w.member.id, b.id, w.done.id)).status).toBe(200);
    expect((await appMove(w.member.id, b.id, w.todo.id)).status).toBe(200);

    const feed = await changes(token, `?since=${encodeURIComponent(since)}`);
    expect(feed.status, feed.text).toBe(200);
    const rows = dataOf<(ActivityData & { task: TaskData })[]>(feed);
    expect(rows.map((r) => [r.taskId, r.to?.name])).toEqual([[a.id, "done"], [b.id, "done"], [b.id, "todo"]]);
    expect(rows[0]).toMatchObject({ event: "task.moved", actor: { id: w.buyer.id, name: "ميديا باير" }, task: { id: a.id, status: "done", assigneeIds: [w.buyer.id] } });
    // `task` is NOW: both lines of card b show it open again
    expect(rows[1]?.task.status).toBe("open");
    expect(feed.json?.["nextCursor"]).toBeNull();

    // paging: one line a page, the cursor continues exactly after it, nothing twice, nothing lost
    const seen: string[] = [];
    let page = await changes(token, `?since=${encodeURIComponent(since)}&limit=1`);
    for (let i = 0; i < 5; i++) {
      seen.push(...dataOf<ActivityData[]>(page).map((r) => r.id));
      const cursor = page.json?.["nextCursor"] as string | null;
      if (!cursor) break;
      page = await changes(token, `?cursor=${encodeURIComponent(cursor)}&limit=1`);
    }
    expect(seen).toEqual(rows.map((r) => r.id));

    // `since` is inclusive: asking again from the last line returns that line (the sender drops the id it holds)
    const last = rows[rows.length - 1]!;
    const resume = await changes(token, `?since=${encodeURIComponent(last.at)}`);
    expect(dataOf<ActivityData[]>(resume).map((r) => r.id)).toEqual([last.id]);
  });

  it("the changes ask for exactly one of since and cursor, and a made-up cursor is 422", async () => {
    const w = await world();
    const { token } = await mintSystem(w);
    for (const q of ["", "?since=yesterday", `?since=${encodeURIComponent(new Date().toISOString())}&cursor=x`, "?cursor=not-a-cursor", "?since=2026-11-30", `?since=${encodeURIComponent("0000-01-01T00:00:00+14:00")}`, `?since=${encodeURIComponent("9999-12-31T23:59:59Z")}`]) {
      const r = await changes(token, q);
      expect(r.status, q).toBe(422);
      expect(errorOf(r)?.code, q).toBe("door.validation_failed");
    }
  });
});

// ---------------------------------------------------------------------------------------------
// the people numbers
// ---------------------------------------------------------------------------------------------

describe("GET /api/v1/people/stats", () => {
  const day = (offset: number) => new Date(Date.now() + offset * 86_400_000);
  /** A day of the COMPANY's calendar (the board counts in the company's zone: between 21:00 and 24:00 UTC it is already tomorrow in Damascus). */
  const key = async (orgId: string, d: Date) => dayKeyOf(d, await orgTimeZone(orgId));

  async function seeded() {
    const w = await world();
    // the media buyer: one finished on time, one finished late, one open and overdue, one open
    await w.card({ assigneeId: w.buyer.id, columnId: w.done.id, completedAt: new Date(), dueDate: day(2) });
    await w.card({ assigneeId: w.buyer.id, columnId: w.done.id, completedAt: new Date(), dueDate: day(-4) });
    await w.card({ assigneeId: w.buyer.id, dueDate: day(-3) });
    await w.card({ assigneeId: w.buyer.id });
    // the member: one finished with no due day, two open
    await w.card({ assigneeId: w.member.id, columnId: w.done.id, completedAt: new Date() });
    await w.card({ assigneeId: w.member.id });
    await w.card({ assigneeId: w.member.id, dueDate: day(5) });
    // the owner's private card counts for the owner on the board, and so here: a number, never the card
    await w.secretCard();
    return w;
  }

  it("GATE: equals «لوحة المالك» for the same window, person by person, with the link to the person's page", async () => {
    const w = await seeded();
    const { token } = await mintSystem(w);
    const from = await key(w.org.id, day(-10));
    const to = await key(w.org.id, day(0));

    const res = await stats(token, `?from=${from}&to=${to}`);
    expect(res.status, res.text).toBe(200);
    const data = dataOf<{ window: { from: string; to: string; timeZone: string }; people: { id: string; name: string; completed: number; open: number; overdue: number; completedOnTimePercent: number | null; link: string }[] }>(res);

    await loginAs(w.owner.id);
    const board = await call(ownerBoardRoute.GET, { url: `http://localhost/api/owner-board?from=${from}&to=${to}`, method: "GET" });
    logout();
    expect(board.status).toBe(200);
    const overview = board.json?.["overview"] as Overview;

    expect(data.window).toEqual({ from: overview.window.from, to: overview.window.to, timeZone: overview.window.timeZone });
    expect(data.people.length).toBeGreaterThanOrEqual(5);
    expect(data.people.map((p) => p.id)).toEqual(overview.people.map((p) => p.userId));
    for (const p of overview.people) {
      const mine = data.people.find((x) => x.id === p.userId);
      expect(mine, p.name).toEqual({
        id: p.userId,
        name: p.name,
        completed: p.completed,
        open: p.openTasks,
        overdue: p.overdue,
        completedOnTimePercent: p.onTimeRate,
        link: `http://localhost:3000/owner/people/${p.userId}`,
      });
    }
    // and the numbers are the ones the seed means (so «equal» is not «both empty»)
    expect(data.people.find((p) => p.id === w.buyer.id)).toMatchObject({ completed: 2, open: 2, overdue: 1, completedOnTimePercent: 50 });
    expect(data.people.find((p) => p.id === w.member.id)).toMatchObject({ completed: 1, open: 2, overdue: 0, completedOnTimePercent: null });
    expect(data.people.find((p) => p.id === w.owner.id)).toMatchObject({ open: 1 });
    // counts only: no title of any card, the private one included
    expect(res.text).not.toContain("خطة خاصة");
    expect(res.text).not.toContain("Task ");
  });

  it("no window: the board's own default (14 days); a bad or half window is 422", async () => {
    const w = await seeded();
    const { token } = await mintSystem(w);
    const res = await stats(token);
    expect(res.status, res.text).toBe(200);
    const window = dataOf<{ window: { from: string; to: string } }>(res).window;
    expect((new Date(window.to).getTime() - new Date(window.from).getTime()) / 86_400_000).toBe(13);

    for (const q of ["?from=2026-11-01", "?from=2026-11-10&to=2026-11-01", "?from=2026-01-01&to=2026-11-01", "?from=x&to=y"]) {
      const bad = await stats(token, q);
      expect(bad.status, q).toBe(422);
      expect(errorOf(bad)?.code, q).toBe("door.validation_failed");
    }
  });

  it("the numbers are the token's own company's or nothing: a maker whose first company is another one gets 404, never that company's people", async () => {
    const w = await seeded();
    const { token } = await mintSystem(w);
    const elsewhere = await makeOrg();
    await makeUser({ orgId: elsewhere.id, role: "MEMBER", name: "موظف شركة تانية" });
    await db.organizationMember.create({ data: { organizationId: elsewhere.id, userId: w.owner.id, role: "OWNER", primaryOwner: true, createdAt: new Date("2020-01-01T00:00:00Z") } });

    const res = await stats(token);
    expect(res.status, res.text).toBe(404);
    expect(res.text).not.toContain("موظف شركة تانية");
  });

  it("a token WITHOUT people.stats.read is refused (403); with «لوحة المالك» switched off it is 404", async () => {
    const w = await seeded();
    const plain = await mintPlain(w);
    const refused = await stats(plain);
    expect(refused.status).toBe(403);
    expect(errorOf(refused)?.code).toBe("door.forbidden");
    expect(refused.text).not.toContain("ميديا باير");

    const { token } = await mintSystem(w);
    await setFeature(w.org.id, "ownerBoard", false);
    const off = await stats(token);
    expect(off.status).toBe(404);
    expect(errorOf(off)?.code).toBe("door.not_found");
  });
});
