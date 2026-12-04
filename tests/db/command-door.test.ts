import { beforeEach, describe, expect, it } from "vitest";
import type { Prisma } from "@prisma/client";
import * as systemTokensRoute from "@/app/api/system-tokens/route";
import * as systemTokenRoute from "@/app/api/system-tokens/[id]/route";
import * as tokensRoute from "@/app/api/integrations/api-tokens/route";
import * as tasksRoute from "@/app/api/v1/tasks/route";
import * as snapshotRoute from "@/app/api/v1/command/snapshot/route";
import * as ordersRoute from "@/app/api/v1/command/orders/route";
import { withFeature } from "@/lib/features";
import { failureLimiter } from "@/server/door/limits";
import { call, db, loginAs, logout, makeProject, makeTask, makeTeam, makeUser, makeWorkspace, uid } from "./helpers";

/**
 * «مركز القيادة» (docs/contracts/command-door.v1.md): the read door and the one narrow write door, through the real route handlers and a real PostgreSQL.
 *
 * What is proven here: the contract of both doors; that a repeated `idempotency_key` writes once; that the owner's private space (and a card «المعنيين بس», and a
 * space the token is not in) never moves a number; that the order is written by the bot account and never by the owner; that any other order type is a typed error;
 * that the token is stored hashed, is made for an agent account only and dies on revoke.
 */

const DOOR = "http://localhost/api/v1/command";
const PRIVATE_SPACE = "🌱 خطتي — خاص";
const DAY = 86_400_000;

beforeEach(() => {
  failureLimiter.reset("unknown");
});

async function world() {
  const team = await makeTeam();
  const orgId = team.org.id;
  const bot = await makeUser({ orgId, role: "MEMBER", name: "مركز القيادة 🤖" });
  await db.organizationMember.updateMany({ where: { userId: bot.id, organizationId: orgId }, data: { agent: true } });
  const person = await makeUser({ orgId, role: "MEMBER", name: "سلمى الاسم-الحقيقي" });
  const person2 = await makeUser({ orgId, role: "MEMBER", name: "عمر الاسم-الحقيقي" });

  const space = await makeWorkspace(orgId, [{ userId: team.admin.id, role: "ADMIN" }, { userId: bot.id }, { userId: person.id }, { userId: person2.id }], "العمليات");
  const work = await makeProject(space.id, "تشغيل");
  // the owner's private space: nobody but him, and the bot is NOT in it
  const secretSpace = await makeWorkspace(orgId, [{ userId: team.owner.id, role: "ADMIN" }], PRIVATE_SPACE);
  const secret = await makeProject(secretSpace.id, "خطتي");
  // a second space the bot IS in: it is not the token's space, so it is not counted either
  const otherSpace = await makeWorkspace(orgId, [{ userId: bot.id }, { userId: person.id }], "مساحة تانية");
  const other = await makeProject(otherSpace.id, "تاني");

  const org = await db.organization.findUniqueOrThrow({ where: { id: orgId }, select: { settings: true } });
  await db.organization.update({ where: { id: orgId }, data: { settings: withFeature(org.settings, "apiDoor", true) as Prisma.InputJsonValue } });

  const media = await db.department.create({ data: { orgId, name: "الميديا باير" } });
  const support = await db.department.create({ data: { orgId, name: "الدعم" } });
  await db.departmentMember.create({ data: { departmentId: media.id, userId: person.id } });
  await db.departmentMember.create({ data: { departmentId: support.id, userId: person2.id } });

  const card = (over: Partial<Parameters<typeof makeTask>[0]> = {}) =>
    makeTask({ orgId, workspaceId: space.id, projectId: work.project.id, boardId: work.board.id, columnId: work.todo.id, creatorId: team.member.id, ...over });
  return { ...team, orgId, bot, person, person2, space, work, secretSpace, secret, otherSpace, other, media, support, card };
}
type World = Awaited<ReturnType<typeof world>>;

/** The owner makes the token of «مركز القيادة» on «توكنات الأنظمة», for the bot account. */
async function mint(w: World, body: Record<string, unknown> = {}) {
  await loginAs(w.owner.id);
  const r = await call(systemTokensRoute.POST, { url: "http://localhost/api/system-tokens", body: { system: "command", workspaceId: w.space.id, actsAsId: w.bot.id, ...body } });
  logout();
  return r;
}
async function token(w: World): Promise<string> {
  const r = await mint(w);
  expect(r.status, r.text).toBe(201);
  return r.json!["token"] as string;
}

const bearer = (t: string) => ({ authorization: `Bearer ${t}` });
const snapshot = (t: string, query = "") => call(snapshotRoute.GET, { url: `${DOOR}/snapshot${query}`, method: "GET", headers: bearer(t) });
const order = (t: string, body: unknown) => call(ordersRoute.POST, { url: `${DOOR}/orders`, method: "POST", body, headers: bearer(t) });
const newOrder = (over: Record<string, unknown> = {}) => ({
  type: "workspace.create_task",
  idempotency_key: `cmd-${uid()}-order`,
  role: "الميديا باير",
  title_ar: "راجع حملة الأسبوع",
  details_ar: "القرار وافق عليه المالك",
  due_at: "2026-12-20",
  ...over,
});
const errorOf = (r: { json: Record<string, unknown> | null }) => r.json?.["error"] as { code: string; message: string; details?: unknown } | undefined;
type Snap = { system: string; version: string; generated_at: string; range: { from: string; to: string }; data: { tasks: { open_by_role: { role: string; count: number }[]; overdue: { role: string; count: number }[]; done_7d: number } } };
const countOf = (rows: { role: string; count: number }[], role: string) => rows.find((r) => r.role === role)?.count;

// ---------------------------------------------------------------------------------------------
// the token
// ---------------------------------------------------------------------------------------------

describe("the token of «مركز القيادة»", () => {
  it("is made on «توكنات الأنظمة» by the owner for a 🤖 account, holds exactly the two scopes and is stored hashed", async () => {
    const w = await world();
    const r = await mint(w);
    expect(r.status, r.text).toBe(201);
    const item = r.json!["item"] as { permissions: string[]; name: string };
    expect([...item.permissions].sort()).toEqual(["command.read", "command.write"]);
    expect(item.name).toBe("مركز القيادة");

    const plain = r.json!["token"] as string;
    const row = await db.apiToken.findFirstOrThrow({ where: { organizationId: w.orgId } });
    expect(row.system).toBe("command");
    expect(row.actsAsId).toBe(w.bot.id);
    // only the prefix and the hash are stored, never the token itself
    expect(row.tokenHash).not.toContain(plain);
    expect(plain).not.toContain(row.tokenHash);
    expect(JSON.stringify(row)).not.toContain(plain.split(".")[1] as string);
    expect(row.tokenHash).toMatch(/^[0-9a-f]{64}$/);
  });

  it("is never made in the owner's name: no 🤖 account is a refusal, and a person is no 🤖 account", async () => {
    const w = await world();
    const none = await mint(w, { actsAsId: null });
    expect(none.status).toBe(403);
    expect(none.json?.["message"]).toBe("door.err.system_agent");
    const asPerson = await mint(w, { actsAsId: w.person.id });
    expect(asPerson.status).toBe(403);
    expect(asPerson.json?.["message"]).toBe("door.err.agent");
    const asOwner = await mint(w, { actsAsId: w.owner.id });
    expect(asOwner.status).toBe(403);
    expect(await db.apiToken.count({ where: { organizationId: w.orgId } })).toBe(0);
  });

  it("is the owner's alone, and the scopes cannot be picked by hand on «الأتمتة»", async () => {
    const w = await world();
    await loginAs(w.admin.id);
    const byAdmin = await call(systemTokensRoute.POST, { url: "http://localhost/api/system-tokens", body: { system: "command", workspaceId: w.space.id, actsAsId: w.bot.id } });
    expect(byAdmin.status).toBe(403);
    await loginAs(w.owner.id);
    for (const scope of ["command.read", "command.write"]) {
      const r = await call(tokensRoute.POST, { url: "http://localhost/api/integrations/api-tokens", body: { name: "by hand", permissions: [scope], workspaceId: w.space.id, expiresInDays: null } });
      expect(r.status, scope).toBe(403);
      expect(r.json?.["message"]).toBe("door.err.system_only");
    }
    logout();
    expect(await db.apiToken.count({ where: { organizationId: w.orgId } })).toBe(0);
  });

  it("is listed on the owner's screen with its scopes, and revoking it kills it at once", async () => {
    const w = await world();
    const t = await token(w);
    await loginAs(w.owner.id);
    const list = await call(systemTokensRoute.GET, { url: "http://localhost/api/system-tokens", method: "GET" });
    const systems = list.json!["systems"] as { key: string; requiresAgent: boolean }[];
    expect(systems.find((s) => s.key === "command")?.requiresAgent).toBe(true);
    const id = (await db.apiToken.findFirstOrThrow({ where: { organizationId: w.orgId } })).id;
    expect((await snapshot(t)).status).toBe(200);
    const revoked = await call(systemTokenRoute.DELETE, { url: `http://localhost/api/system-tokens/${id}`, method: "DELETE", params: { id } });
    expect(revoked.status, revoked.text).toBe(200);
    logout();
    expect((await snapshot(t)).status).toBe(401);
    expect((await order(t, newOrder())).status).toBe(401);
  });

  it("dies when its bot account is stopped or leaves the space", async () => {
    const w = await world();
    const t = await token(w);
    await db.workspaceMember.deleteMany({ where: { workspaceId: w.space.id, userId: w.bot.id } });
    expect((await snapshot(t)).status).toBe(401);
  });

  it("holds neither door's scope when it is another system's token, and does not open the old doors", async () => {
    const w = await world();
    await loginAs(w.owner.id);
    const mb = await call(systemTokensRoute.POST, { url: "http://localhost/api/system-tokens", body: { system: "mediabuyer", workspaceId: w.space.id } });
    logout();
    expect(mb.status, mb.text).toBe(201);
    const other = mb.json!["token"] as string;
    expect((await snapshot(other)).status).toBe(403);
    expect((await order(other, newOrder())).status).toBe(403);
    // and the command token is not a v1 task token
    const t = await token(w);
    const v1 = await call(tasksRoute.GET, { url: "http://localhost/api/v1/tasks", method: "GET", headers: bearer(t) });
    expect(v1.status).toBe(403);
  });

  it("no token at all, a garbage one, and the switch «باب الربط» off are all refused", async () => {
    const w = await world();
    expect((await call(snapshotRoute.GET, { url: `${DOOR}/snapshot`, method: "GET" })).status).toBe(401);
    expect((await snapshot("zws_000000000000.nothingnothingnothingnothingnothingnothingnoth")).status).toBe(401);
    const t = await token(w);
    const org = await db.organization.findUniqueOrThrow({ where: { id: w.orgId }, select: { settings: true } });
    await db.organization.update({ where: { id: w.orgId }, data: { settings: withFeature(org.settings, "apiDoor", false) as Prisma.InputJsonValue } });
    expect((await snapshot(t)).status).toBe(404);
    expect((await order(t, newOrder())).status).toBe(404);
  });
});

// ---------------------------------------------------------------------------------------------
// the snapshot
// ---------------------------------------------------------------------------------------------

describe("GET /api/v1/command/snapshot", () => {
  it("has the contract's shape, counts open and overdue per role and done in the last 7 days", async () => {
    const w = await world();
    const now = Date.now();
    // held by a person of «الميديا باير»: 2 open, 1 of them overdue
    await w.card({ assigneeId: w.person.id, title: "ميديا ١", dueDate: new Date(now - 3 * DAY) });
    await w.card({ assigneeId: w.person.id, title: "ميديا ٢", dueDate: new Date(now + 5 * DAY) });
    // held by a person of «الدعم»: 1 open
    await w.card({ assigneeId: w.person2.id, title: "دعم ١" });
    // nobody, no department: unclassified
    await w.card({ title: "بدون دور" });
    // done 2 days ago (counts) and done 20 days ago (does not)
    await w.card({ assigneeId: w.person.id, title: "منجزة حديثًا", completedAt: new Date(now - 2 * DAY), columnId: w.work.done.id });
    await w.card({ assigneeId: w.person.id, title: "منجزة قديمة", completedAt: new Date(now - 20 * DAY), columnId: w.work.done.id });

    const t = await token(w);
    const r = await snapshot(t);
    expect(r.status, r.text).toBe(200);
    const body = r.json as unknown as Snap;
    expect(body.system).toBe("workspace");
    expect(body.version).toBe("v1");
    expect(new Date(body.generated_at).getTime()).toBeGreaterThan(now - 5_000);
    expect(body.range.from).toMatch(/^\d{4}-\d{2}-\d{2}$/);
    expect(body.range.to).toMatch(/^\d{4}-\d{2}-\d{2}$/);
    expect(Object.keys(body).sort()).toEqual(["data", "generated_at", "range", "system", "version"]);
    expect(Object.keys(body.data)).toEqual(["tasks"]);
    expect(Object.keys(body.data.tasks).sort()).toEqual(["done_7d", "open_by_role", "overdue"]);
    for (const row of [...body.data.tasks.open_by_role, ...body.data.tasks.overdue]) expect(Object.keys(row).sort()).toEqual(["count", "role"]);

    const open = body.data.tasks.open_by_role;
    expect(countOf(open, "الميديا باير")).toBe(2);
    expect(countOf(open, "الدعم")).toBe(1);
    expect(countOf(open, "unclassified")).toBe(1);
    expect(countOf(body.data.tasks.overdue, "الميديا باير")).toBe(1);
    expect(countOf(body.data.tasks.overdue, "الدعم")).toBe(0);
    expect(body.data.tasks.done_7d).toBe(1);
    expect(r.headers.get("cache-control")).toBe("no-store");
  });

  it("a project of a department counts for that department, before the person who holds the card", async () => {
    const w = await world();
    const proj = await makeProject(w.space.id, "مشروع الدعم");
    await db.project.update({ where: { id: proj.project.id }, data: { departmentId: w.support.id } });
    await makeTask({ orgId: w.orgId, workspaceId: w.space.id, projectId: proj.project.id, boardId: proj.board.id, columnId: proj.todo.id, creatorId: w.member.id, assigneeId: w.person.id });
    const body = (await snapshot(await token(w))).json as unknown as Snap;
    expect(countOf(body.data.tasks.open_by_role, "الدعم")).toBe(1);
    expect(countOf(body.data.tasks.open_by_role, "الميديا باير")).toBe(0);
  });

  it("names no person, no title and no description: only role names and numbers", async () => {
    const w = await world();
    await w.card({ assigneeId: w.person.id, title: "عنوان-سري-للمهمة" });
    const r = await snapshot(await token(w));
    expect(r.status).toBe(200);
    for (const secret of ["عنوان-سري-للمهمة", "الاسم-الحقيقي", "سلمى", "عمر", w.person.id, w.person.email, "خطتي"]) {
      if (secret) expect(r.text, secret).not.toContain(secret);
    }
  });

  it("answers the range it was asked for, and refuses a half or a wrong one", async () => {
    const w = await world();
    const t = await token(w);
    const ok = (await snapshot(t, "?from=2026-11-01&to=2026-11-10")).json as unknown as Snap;
    expect(ok.range).toEqual({ from: "2026-11-01", to: "2026-11-10" });
    for (const q of ["?from=2026-11-01", "?to=2026-11-10", "?from=2026-11-10&to=2026-11-01", "?from=nope&to=2026-11-01", "?from=2020-01-01&to=2026-11-01", "?x=1"]) {
      const r = await snapshot(t, q);
      expect(r.status, q).toBe(422);
      expect(errorOf(r)?.code, q).toBe("door.validation_failed");
    }
  });

  it("as of an earlier `to`, a task created later is not there", async () => {
    const w = await world();
    await w.card({ assigneeId: w.person.id });
    const t = await token(w);
    const past = (await snapshot(t, "?from=2020-01-01&to=2020-01-02")).json as unknown as Snap;
    expect(countOf(past.data.tasks.open_by_role, "الميديا باير")).toBe(0);
  });
});

describe("the private space never leaks through the snapshot", () => {
  it("the owner's private space, another space of the bot, a card «المعنيين بس» and an archived card move no number", async () => {
    const w = await world();
    await w.card({ assigneeId: w.person.id });
    const t = await token(w);
    const before = (await snapshot(t)).text.replace(/"generated_at":"[^"]+"/, "");

    // the owner's private space: an overdue card for a person of «الميديا باير», and cards in no department
    for (let i = 0; i < 3; i++) {
      await makeTask({ orgId: w.orgId, workspaceId: w.secretSpace.id, projectId: w.secret.project.id, boardId: w.secret.board.id, columnId: w.secret.todo.id, creatorId: w.owner.id, assigneeId: w.person.id, title: "خطة خاصة", dueDate: new Date(Date.now() - DAY) });
    }
    await makeTask({ orgId: w.orgId, workspaceId: w.secretSpace.id, projectId: w.secret.project.id, boardId: w.secret.board.id, columnId: w.secret.todo.id, creatorId: w.owner.id, completedAt: new Date(), title: "منجزة خاصة" });
    // a space the bot is in, but that is not the token's space
    await makeTask({ orgId: w.orgId, workspaceId: w.otherSpace.id, projectId: w.other.project.id, boardId: w.other.board.id, columnId: w.other.todo.id, creatorId: w.person.id, assigneeId: w.person.id });
    // a card of the token's own space that is private to its people
    const priv = await w.card({ assigneeId: w.person.id });
    await db.task.update({ where: { id: priv.id }, data: { visibility: "PARTICIPANTS" } });
    // an archived card
    const gone = await w.card({ assigneeId: w.person.id });
    await db.task.update({ where: { id: gone.id }, data: { archived: true } });

    const after = (await snapshot(t)).text.replace(/"generated_at":"[^"]+"/, "");
    expect(after).toBe(before);
    expect(after).not.toContain("خطة");
    expect(after).not.toContain(PRIVATE_SPACE);
  });

  it("not even when the token's own space is the owner's private space: the owner's oversight is never lent to the door", async () => {
    const w = await world();
    // the bot is added to the private space by hand; the token is then made for THAT space
    await db.workspaceMember.create({ data: { workspaceId: w.secretSpace.id, userId: w.bot.id } });
    await makeTask({ orgId: w.orgId, workspaceId: w.secretSpace.id, projectId: w.secret.project.id, boardId: w.secret.board.id, columnId: w.secret.todo.id, creatorId: w.owner.id, assigneeId: w.owner.id, title: "خطة خاصة" });
    const privateOnly = await db.task.findFirstOrThrow({ where: { workspaceId: w.secretSpace.id } });
    await db.task.update({ where: { id: privateOnly.id }, data: { visibility: "PARTICIPANTS" } });
    const t = (await mint(w, { workspaceId: w.secretSpace.id })).json!["token"] as string;
    const body = (await snapshot(t)).json as unknown as Snap;
    // a card «المعنيين بس» of the owner is not counted for the bot, whoever made the token
    const total = body.data.tasks.open_by_role.reduce((n, r) => n + r.count, 0);
    expect(total).toBe(0);
  });
});

// ---------------------------------------------------------------------------------------------
// the order
// ---------------------------------------------------------------------------------------------

describe("POST /api/v1/command/orders", () => {
  it("creates the task as the bot account, for the role, unassigned, and answers with the contract's shape", async () => {
    const w = await world();
    const t = await token(w);
    const body = newOrder();
    const r = await order(t, body);
    expect(r.status, r.text).toBe(201);
    const data = r.json!["data"] as Record<string, unknown>;
    expect(Object.keys(data).sort()).toEqual(["created_at", "idempotency_key", "number", "role", "task_id", "type"]);
    expect(data["type"]).toBe("workspace.create_task");
    expect(data["idempotency_key"]).toBe(body.idempotency_key);
    expect(data["role"]).toBe("الميديا باير");

    const task = await db.task.findUniqueOrThrow({ where: { id: data["task_id"] as string } });
    expect(task.creatorId).toBe(w.bot.id);
    expect(task.creatorId).not.toBe(w.owner.id);
    expect(task.assigneeId).toBeNull();
    expect(task.workspaceId).toBe(w.space.id);
    expect(task.visibility).toBe("SPACE");
    expect(task.title).toBe("راجع حملة الأسبوع");
    expect(task.description).toBe("الدور: الميديا باير\n\nالقرار وافق عليه المالك");
    expect(task.apiTokenId).toBe((await db.apiToken.findFirstOrThrow({ where: { organizationId: w.orgId } })).id);
    expect(task.dueDate?.toISOString().slice(0, 10)).toBe("2026-12-20");
    // the first activity line is the bot's, never the owner's
    const act = await db.taskActivity.findFirstOrThrow({ where: { taskId: task.id, event: "task.created" } });
    expect(act.actorId).toBe(w.bot.id);
    // the audit row names the role and the type, never the title or the details
    const audit = await db.auditLog.findFirstOrThrow({ where: { action: "door.command.order", target: task.id } });
    expect(audit.actorId).toBe(w.bot.id);
    expect(JSON.stringify(audit.meta)).not.toContain("راجع حملة");
    expect(JSON.stringify(audit.meta)).not.toContain("وافق عليه");
    expect(await db.auditLog.count({ where: { action: "door.command.order", actorId: w.owner.id } })).toBe(0);
  });

  it("lands in the role's own project of the space when the bot sees one", async () => {
    const w = await world();
    const proj = await makeProject(w.space.id, "مشروع الميديا");
    await db.project.update({ where: { id: proj.project.id }, data: { departmentId: w.media.id } });
    const r = await order(await token(w), newOrder());
    expect(r.status, r.text).toBe(201);
    const task = await db.task.findUniqueOrThrow({ where: { id: (r.json!["data"] as { task_id: string }).task_id } });
    expect(task.projectId).toBe(proj.project.id);
    expect(task.boardId).toBe(proj.board.id);
  });

  it("a repeated idempotency_key returns the first result and writes nothing again", async () => {
    const w = await world();
    const t = await token(w);
    const body = newOrder();
    const first = await order(t, body);
    expect(first.status).toBe(201);
    expect(first.headers.get("idempotent-replayed")).toBeNull();
    const again = await order(t, body);
    expect(again.status).toBe(201);
    expect(again.headers.get("idempotent-replayed")).toBe("true");
    expect(again.json).toEqual(first.json);
    expect(await db.task.count({ where: { apiTokenId: { not: null }, orgId: w.orgId } })).toBe(1);
    expect(await db.auditLog.count({ where: { action: "door.command.order", orgId: w.orgId } })).toBe(1);
    // the same key with a DIFFERENT order is a conflict, never a second task and never the first one's answer
    const changed = await order(t, { ...body, title_ar: "عنوان تاني" });
    expect(changed.status).toBe(409);
    expect(errorOf(changed)?.code).toBe("door.idempotency_conflict");
    expect(await db.task.count({ where: { apiTokenId: { not: null }, orgId: w.orgId } })).toBe(1);
  });

  it("two identical orders at the same moment make one task", async () => {
    const w = await world();
    const t = await token(w);
    const body = newOrder();
    const [a, b] = await Promise.all([order(t, body), order(t, body)]);
    expect([a.status, b.status].sort()).toEqual([201, 201]);
    expect(a.json).toEqual(b.json);
    expect(await db.task.count({ where: { apiTokenId: { not: null }, orgId: w.orgId } })).toBe(1);
  });

  it("another company's (or another token's) identical key is its own order", async () => {
    const w = await world();
    const t1 = await token(w);
    const t2 = await token(w);
    const body = newOrder();
    expect((await order(t1, body)).status).toBe(201);
    expect((await order(t2, body)).status).toBe(201);
    expect(await db.task.count({ where: { apiTokenId: { not: null }, orgId: w.orgId } })).toBe(2);
  });

  it("accepts that single type and rejects any other with a typed error, writing nothing", async () => {
    const w = await world();
    const t = await token(w);
    for (const type of ["workspace.delete_task", "workspace.create_project", "oms.refund", "", 5, null, undefined]) {
      const r = await order(t, { ...newOrder(), type });
      expect(r.status, String(type)).toBe(422);
      expect(errorOf(r)?.code, String(type)).toBe("door.command.unsupported_type");
      expect(errorOf(r)?.details).toEqual({ supported: ["workspace.create_task"] });
    }
    // another type with other fields is the same typed error, not a "unknown field"
    const odd = await order(t, { type: "workspace.close_task", task_id: "x", idempotency_key: "abcdefgh12" });
    expect(errorOf(odd)?.code).toBe("door.command.unsupported_type");
    expect(await db.task.count({ where: { orgId: w.orgId, apiTokenId: { not: null } } })).toBe(0);
  });

  it("refuses an unknown role, a bad body, an extra field and customer data, writing nothing", async () => {
    const w = await world();
    const t = await token(w);
    const unknown = await order(t, newOrder({ role: "مدير المبيعات" }));
    expect(unknown.status).toBe(422);
    expect(errorOf(unknown)?.code).toBe("door.command.unknown_role");

    const other = await makeTeam();
    await db.department.create({ data: { orgId: other.org.id, name: "قسم شركة تانية" } });
    expect(errorOf(await order(t, newOrder({ role: "قسم شركة تانية" })))?.code).toBe("door.command.unknown_role");

    for (const bad of [
      newOrder({ title_ar: "" }),
      newOrder({ title_ar: "x".repeat(281) }),
      newOrder({ idempotency_key: "short" }),
      newOrder({ idempotency_key: "has spaces in it" }),
      newOrder({ due_at: "20-12-2026" }),
      newOrder({ due_at: "1999-01-01" }),
      newOrder({ priority: "URGENT" }),
      newOrder({ assignee_id: w.person.id }),
      newOrder({ title_ar: "a\u0000b" }),
    ]) {
      const r = await order(t, bad);
      expect(r.status, JSON.stringify(bad)).toBe(422);
      expect(["door.validation_failed", "door.customer_data_rejected"]).toContain(errorOf(r)?.code);
    }
    const noKey = newOrder() as Record<string, unknown>;
    delete noKey["idempotency_key"];
    expect(errorOf(await order(t, noKey))?.code).toBe("door.validation_failed");

    // a field NAMED like customer data, and a phone number in a text
    const named = await order(t, newOrder({ customer_phone: "x" }));
    expect(errorOf(named)?.code).toBe("door.customer_data_rejected");
    const phone = await order(t, newOrder({ details_ar: "كلّم الزبون على 0791234567" }));
    expect(errorOf(phone)?.code).toBe("door.customer_data_rejected");
    expect(errorOf(phone)?.details).toEqual({ keys: ["details_ar"] });
    expect(phone.text).not.toContain("0791234567");

    expect(await db.task.count({ where: { orgId: w.orgId, apiTokenId: { not: null } } })).toBe(0);
  });

  it("is rate-limited per token", async () => {
    const w = await world();
    const t = await token(w);
    const statuses: number[] = [];
    for (let i = 0; i < 11; i++) statuses.push((await order(t, newOrder())).status);
    expect(statuses.slice(0, 10).every((s) => s === 201)).toBe(true);
    expect(statuses[10]).toBe(429);
    const limited = await order(t, newOrder());
    expect(limited.status).toBe(429);
    expect(errorOf(limited)?.code).toBe("door.rate_limited");
    expect(Number(limited.headers.get("retry-after"))).toBeGreaterThan(0);
    // the read door is not held up by the write door's limit
    expect((await snapshot(t)).status).toBe(200);
  });

  it("a bot that may not add work to the space is refused, writing nothing", async () => {
    const w = await world();
    const t = await token(w);
    // the bot of an external partner kind (GUEST rank) cannot be the token's account at all
    await db.organizationMember.updateMany({ where: { userId: w.bot.id, organizationId: w.orgId }, data: { role: "GUEST" } });
    expect((await order(t, newOrder())).status).toBe(401);
    expect(await db.task.count({ where: { orgId: w.orgId, apiTokenId: { not: null } } })).toBe(0);
  });

  it("a task made through the order is on the board for the role's people to see, and the snapshot counts it for that role only when the role's project holds it", async () => {
    const w = await world();
    const proj = await makeProject(w.space.id, "مشروع الميديا");
    await db.project.update({ where: { id: proj.project.id }, data: { departmentId: w.media.id } });
    const t = await token(w);
    expect((await order(t, newOrder())).status).toBe(201);
    const body = (await snapshot(t)).json as unknown as Snap;
    expect(countOf(body.data.tasks.open_by_role, "الميديا باير")).toBe(1);
  });
});
