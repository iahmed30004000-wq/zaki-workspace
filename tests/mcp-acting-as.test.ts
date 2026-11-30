import { readdirSync, readFileSync, statSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

/**
 * «يشتغل باسم» (src/server/acting-as.ts) lends a person's identity to the routes for ONE call. It is dangerous in the wrong hands, so exactly these files may touch it:
 * the module itself, `currentUser` (which reads it), and the route of /mcp (which sets it, after the token passed the door).
 */
const ROOT = path.resolve(__dirname, "..");
const ALLOWED = new Set(["src/server/acting-as.ts", "src/server/auth.ts", "src/app/mcp/route.ts", "src/server/door/structure-auth.ts", "src/server/door/work-acting.ts"]);

function walk(dir: string, out: string[] = []): string[] {
  for (const name of readdirSync(dir)) {
    const full = path.join(dir, name);
    if (statSync(full).isDirectory()) walk(full, out);
    else if (/\.(ts|tsx)$/.test(name)) out.push(full);
  }
  return out;
}

describe("nobody borrows an identity but the MCP route", () => {
  it("only the allowed files mention acting-as", () => {
    const users = walk(path.join(ROOT, "src"))
      .filter((f) => /acting-as/.test(readFileSync(f, "utf8")))
      .map((f) => path.relative(ROOT, f).replace(/\\/g, "/"))
      .filter((f) => !ALLOWED.has(f));
    expect(users).toEqual([]);
  });

  it("the route sets it only AFTER the door, and only for the token's person", () => {
    const route = readFileSync(path.join(ROOT, "src/app/mcp/route.ts"), "utf8");
    expect(route.indexOf("authenticateDoor")).toBeGreaterThan(-1);
    expect(route.indexOf("runAsUser(")).toBeGreaterThan(route.indexOf("authenticateDoor"));
    expect(route).toContain("runAsUser(who.issuerId");
  });

  it("an ordinary request never sees it: with nobody acting, currentUser reads the cookie", () => {
    const auth = readFileSync(path.join(ROOT, "src/server/auth.ts"), "utf8");
    expect(auth).toContain("const acting = actingUserId();");
    expect(auth).toContain(": await getSessionUser()");
  });
});

describe("the chat-structure gate lends an identity only after the door", () => {
  it("structure-auth.ts runs the route as the token's person only after authenticateDoor, and a browser request never reaches runAsUser", () => {
    const gate = readFileSync(path.join(ROOT, "src/server/door/structure-auth.ts"), "utf8");
    expect(gate.indexOf("authenticateDoor(")).toBeGreaterThan(-1);
    expect(gate.indexOf("runAsUser(")).toBeGreaterThan(gate.indexOf("authenticateDoor("));
    expect(gate).toContain("runAsUser(who.issuerId");
    // a bad token is refused: there is no fallback to the cookie after it
    expect(gate).toMatch(/header === null/);
  });
});

describe("the v1 work extension lends an identity for three app routes only, to a person the door chose", () => {
  const acting = readFileSync(path.join(ROOT, "src/server/door/work-acting.ts"), "utf8");
  const work = readFileSync(path.join(ROOT, "src/server/services/api-door-work.ts"), "utf8");

  it("work-acting.ts runs exactly the app's move route, its comment route and the owner-board route, and reads no token and no database itself", () => {
    expect(acting.match(/runAsUser\(/g)).toHaveLength(3);
    expect(acting).toContain("runAsUser(personId, async () => answerOf(await (commentsRoute.POST");
    expect(acting).toContain("runAsUser(personId, async () => answerOf(await (moveRoute.POST");
    expect(acting).toContain("runAsUser(makerId, async () => answerOf(await (ownerBoardRoute.GET");
    expect(acting).not.toMatch(/from "@\/server\/db"/);
    expect(acting).not.toContain("authorization");
  });

  it("only the door's work service calls it: a move after the card was read and the mover resolved, the numbers as the token's MAKER", () => {
    const callers = walk(path.join(ROOT, "src"))
      .filter((f) => /from "@\/server\/door\/work-acting"/.test(readFileSync(f, "utf8")))
      .map((f) => path.relative(ROOT, f).replace(/\\/g, "/"));
    expect(callers).toEqual(["src/server/services/api-door-work.ts"]);
    const moveAt = work.indexOf("await moveCardAs(moverId,");
    expect(moveAt).toBeGreaterThan(-1);
    expect(work.indexOf("await readableWhere(who)] }, select: { id: true, boardId: true, columnId: true } })")).toBeLessThan(moveAt);
    expect(work.indexOf("const moverId = await resolveMover(who, input.actorUserId);")).toBeGreaterThan(-1);
    expect(work.indexOf("const moverId = await resolveMover(who, input.actorUserId);")).toBeLessThan(moveAt);
    expect(work.match(/moveCardAs\(/g)).toHaveLength(1);
    // a comment: after the card was read through the door's rule and the writer resolved, exactly like a move
    const commentAt = work.indexOf("await commentCardAs(writerId,");
    expect(commentAt).toBeGreaterThan(-1);
    expect(work.indexOf("const writerId = await resolveMover(who, input.actorUserId);")).toBeGreaterThan(-1);
    expect(work.indexOf("const writerId = await resolveMover(who, input.actorUserId);")).toBeLessThan(commentAt);
    expect(work.match(/commentCardAs\(/g)).toHaveLength(1);
    expect(work).toContain("await ownerBoardAs(who.makerId, window)");
    expect(work.match(/ownerBoardAs\(/g)).toHaveLength(1);
  });

  it("every route of the extension passes the door (with its scope) before it touches the service", () => {
    const routes: [string, string, string][] = [
      ["src/app/api/v1/boards/[id]/tasks/route.ts", '"tasks.read.all"', "doorBoardTasks("],
      ["src/app/api/v1/tasks/[id]/move/route.ts", '"tasks.move"', "doorMoveTask("],
      ["src/app/api/v1/tasks/[id]/comments/route.ts", '"tasks.comment"', "doorCommentTask("],
      ["src/app/api/v1/tasks/[id]/activity/route.ts", '"tasks.read"', "doorTaskActivity("],
      ["src/app/api/v1/tasks/changes/route.ts", '"tasks.read"', "doorTaskChanges("],
      ["src/app/api/v1/people/stats/route.ts", '"people.stats.read"', "doorPeopleStats("],
      ["src/app/api/v1/tasks/[id]/route.ts", '"tasks.read"', "doorReadTask("],
    ];
    for (const [file, scope, service] of routes) {
      const text = readFileSync(path.join(ROOT, file), "utf8");
      const gate = text.indexOf(`authenticateDoor(req, requestId, ${scope})`);
      expect(gate, file).toBeGreaterThan(-1);
      expect(text.lastIndexOf(service), file).toBeGreaterThan(gate);
      expect(text, file).not.toContain("acting-as");
    }
  });
});
