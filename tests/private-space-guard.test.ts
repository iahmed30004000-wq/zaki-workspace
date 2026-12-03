import { readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative, sep } from "node:path";
import ts from "typescript";
import { describe, expect, it } from "vitest";

/**
 * «مساحة خاصة» guard (the owner's order of 2026-12-03): a private space is its members' and the primary owner's alone, and
 * ONE module decides it (src/server/policy/private-space.ts). A query that LISTS spaces or conversations is where the OWNER
 * rank used to walk in, so each one must say how it is closed:
 *
 *  - it asks the helper inside the query (`openSpaceWhere` and its family, or the list of `sealed` ids), or
 *  - it lists only the rows the person is in (`members: { some: { userId` ), or
 *  - it carries `// private-space: <reason>` on the statement (or the three lines above it).
 *
 * The same for a raw query over "Workspace" / "Conversation", and for every task read that passes the task guard as an
 * «owner-level aggregate»: the task rule (`taskVisibleWhere`) already closes a private space; an aggregate that skips that
 * rule must close it itself.
 */
const ROOT = join(__dirname, "..");
const HELPER = /\b(?:openSpaceWhere|openInSpaceWhere|openConversationWhere|openSpaceSql|sealedSpaceIds|maySeeSpace|notOfSpaces|sealed|sealedConversations|taskScope|conversationScope)\b/;
const MEMBER_BOUND = /\b(?:members|workspaceLinks)\s*:\s*\{\s*some\s*:\s*\{\s*(?:userId\b|userId:)/;
const MARK = /private-space:\s*\S/;

const LISTING = new Map<string, ReadonlySet<string>>([
  ["workspace", new Set(["findMany", "count", "groupBy", "aggregate"])],
  ["conversation", new Set(["findMany", "count", "groupBy", "aggregate"])],
]);

function walk(dir: string, out: string[] = []): string[] {
  for (const name of readdirSync(dir)) {
    const full = join(dir, name);
    if (statSync(full).isDirectory()) walk(full, out);
    else if (/\.tsx?$/.test(name)) out.push(full);
  }
  return out;
}

const nameOf = (file: string) => relative(ROOT, file).split(sep).join("/");

interface Found {
  at: string;
  text: string;
}

/** The statement a node belongs to: where its explanation is written. */
function statementOf(node: ts.Node): ts.Node {
  let at = node;
  while (at.parent && !ts.isStatement(at) && !ts.isPropertyAssignment(at)) at = at.parent;
  return at;
}

function offendersIn(file: string, source: string): Found[] {
  const tree = ts.createSourceFile(file, source, ts.ScriptTarget.Latest, true, file.endsWith("x") ? ts.ScriptKind.TSX : ts.ScriptKind.TS);
  const lines = source.split(/\r?\n/);
  const out: Found[] = [];
  const lineOf = (pos: number) => tree.getLineAndCharacterOfPosition(pos).line;
  const marked = (node: ts.Node) => {
    const from = Math.max(0, lineOf(statementOf(node).getStart(tree)) - 3);
    const to = lineOf(node.getEnd());
    return lines.slice(from, to + 1).some((l) => MARK.test(l));
  };
  const flag = (node: ts.Node, what: string) => out.push({ at: `${nameOf(file)}:${lineOf(node.getStart(tree)) + 1}`, text: what });

  const visit = (node: ts.Node) => {
    if (ts.isCallExpression(node) && ts.isPropertyAccessExpression(node.expression) && ts.isPropertyAccessExpression(node.expression.expression)) {
      const method = node.expression.name.text;
      const model = node.expression.expression.name.text;
      if (LISTING.get(model)?.has(method)) {
        const args = node.arguments.map((a) => a.getText(tree)).join(" ");
        if (!HELPER.test(args) && !MEMBER_BOUND.test(args) && !marked(node)) flag(node, `${model}.${method}`);
      }
    }
    if (ts.isTaggedTemplateExpression(node) || (ts.isCallExpression(node) && /\$queryRaw/.test(node.expression.getText(tree)))) {
      const text = node.getText(tree);
      if (/\b(?:FROM|JOIN)\s+"(?:Workspace|Conversation)"/.test(text) && !HELPER.test(text) && !marked(node)) flag(node, "raw SQL over Workspace / Conversation");
    }
    ts.forEachChild(node, visit);
  };
  visit(tree);
  return out;
}

describe("no list of spaces or conversations is open to the OWNER rank by itself", () => {
  const files = walk(join(ROOT, "src")).filter((f) => !nameOf(f).endsWith("src/server/policy/private-space.ts"));

  it("every listing asks the private-space helper, lists only the person's own rows, or says why", () => {
    const offenders = files.flatMap((f) => offendersIn(f, readFileSync(f, "utf8"))).map((o) => `${o.at}: ${o.text}`);
    expect(offenders, "AND openSpaceWhere(userId) / openConversationWhere(userId) into the query (src/server/policy/private-space.ts), or write `// private-space: <reason>`").toEqual([]);
  });

  it("every task read that skips the task rule as an owner-level aggregate closes private spaces itself", () => {
    const offenders: string[] = [];
    for (const file of files) {
      const lines = readFileSync(file, "utf8").split(/\r?\n/);
      lines.forEach((line, i) => {
        if (!/task-visibility:\s*(?:an owner-level aggregate|oversight-only aggregate)/.test(line)) return;
        const around = lines.slice(i, i + 14).join("\n");
        if (!HELPER.test(around) && !MARK.test(lines.slice(Math.max(0, i - 3), i + 3).join("\n"))) offenders.push(`${nameOf(file)}:${i + 1}`);
      });
    }
    expect(offenders, "an owner-level aggregate over tasks leaves the viewer's sealed spaces out, or writes `// private-space: <reason>`").toEqual([]);
  });

  it("the guard sees what it must: an owner's unfiltered list, a raw query, and nothing it should not", () => {
    const bad = `async function f(db: any, orgId: string) { return db.workspace.findMany({ where: { organizationId: orgId } }); }`;
    const raw = `async function f(db: any) { return db.$queryRaw\`SELECT * FROM "Conversation"\`; }`;
    const good = `async function f(db: any, userId: string) { return db.workspace.findMany({ where: { AND: [openSpaceWhere(userId)] } }); }`;
    const explained = `async function f(db: any) {\n  // private-space: a migration helper, it shows nothing\n  return db.conversation.count({ where: {} });\n}`;
    expect(offendersIn("src/x.ts", bad)).toHaveLength(1);
    expect(offendersIn("src/x.ts", raw)).toHaveLength(1);
    expect(offendersIn("src/x.ts", good)).toEqual([]);
    expect(offendersIn("src/x.ts", explained)).toEqual([]);
  });

  it("the two guards that every door goes through ask it", () => {
    const read = (p: string) => readFileSync(join(ROOT, p), "utf8");
    expect(read("src/server/auth.ts")).toMatch(/spaceOpenTo\(workspace,/);
    expect(read("src/server/services/access.ts")).toMatch(/openSpaceWhere\(userId\)/);
    expect(read("src/server/services/team-scope.ts")).toMatch(/openSpaceWhere\(userId\)/);
    expect(read("src/server/services/current-space.ts")).toMatch(/openSpaceWhere\(who\.userId\)/);
    expect(read("src/server/policy/conversation.ts")).toMatch(/if \(sealedFrom\(facts, org\)\) return false/);
    expect(read("src/server/notify.ts")).toMatch(/audienceOfSpace\(/);
  });
});
