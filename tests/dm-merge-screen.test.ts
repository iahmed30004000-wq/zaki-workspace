import * as React from "react";
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

(globalThis as { React?: typeof React }).React = React;

import { DmMergeList } from "@/components/dm-merge/dm-merge-screen";
import type { ChatCounts, DoneMerge, MergeItem, MergeOverview } from "@/server/chat/dm-merge-admin";
import { AR } from "@/lib/i18n/dict";

/**
 * «دمج المحادثات المكررة» — the owner's screen without a database: what the list draws (numbers, the reason a pair is refused, a confirmation behind every
 * write), and the pins that keep the four calls the OWNER rank's alone. The real proof (merge → one chat in order → undo → 403 for staff) is `tests/db/dm-merge-screen.test.ts`.
 */
const ROOT = path.resolve(__dirname, "..");
const read = (file: string) => readFileSync(path.join(ROOT, file), "utf8");
const t = (key: string, vars: Record<string, string | number> = {}) => (AR[key] ?? key).replace(/\{(\w+)\}/g, (_m, k: string) => String(vars[k] ?? ""));

const chat = (id: string, n: number, extra: Partial<ChatCounts> = {}): ChatCounts => ({ id, space: "الشركة", createdAt: "2026-11-01T10:00:00.000Z", messages: n, liveMessages: n, pinnedMessages: 0, attachments: 0, calls: 0, scheduled: 0, vectors: 0, hasBoard: false, ...extra });
const item = (over: Partial<MergeItem> = {}): MergeItem => ({
  keeper: chat("K1", 64),
  twin: chat("T1", 46, { attachments: 3 }),
  people: [
    { name: "أبو مصعب", unreadKeeper: 1, unreadTwin: 2, unreadAfter: 3, notes: ["dm_merge.n.pinned"] },
    { name: "أحمد", unreadKeeper: 0, unreadTwin: 0, unreadAfter: 0, notes: [] },
  ],
  rewrites: { orders: 1, prefs: 0, notifications: 2 },
  blockers: [],
  ...over,
});
const done = (over: Partial<DoneMerge> = {}): DoneMerge => ({ auditId: "A1", at: "2026-12-06T09:00:00.000Z", people: ["أبو مصعب", "أحمد"], keeperId: "K1", twinId: "T1", by: "المالك", moved: { messages: 46, calls: 0, scheduled: 0, vectors: 0 }, undone: false, ...over });
const data = (over: Partial<MergeOverview> = {}): MergeOverview => ({ items: [item()], done: [], backup: { lastSuccessAt: "2026-12-05T03:00:00.000Z", freshness: "fresh" }, ...over });
const draw = (d: MergeOverview, busy: string | null = null, tried: Record<string, true> = {}) =>
  renderToStaticMarkup(createElement(DmMergeList, { t, data: d, busy, tried, onTry: () => undefined, onMerge: () => undefined, onUndo: () => undefined }));

describe("the list", () => {
  it("one row per twin with the counts before and after, a try button and a merge button", () => {
    const out = draw(data());
    expect(out).toContain('data-dm-pair="K1:T1"');
    expect(out).toContain("أبو مصعب و" + "أحمد");
    expect(out).toContain("data-dm-try");
    expect(out).toContain("data-dm-merge");
    expect(out).toContain(t("dmmerge.after", { n: "110" }));
    expect(out).toContain(t("dm_merge.n.pinned"));
    expect(out).not.toContain('disabled=""');
  });

  it("a refused pair says why and its merge button is off; try stays", () => {
    const out = draw(data({ items: [item({ blockers: ["dm_merge.b.live_call", "dm_merge.b.not_two"] })] }));
    expect(out).toContain("data-dm-blocked");
    expect(out).toContain(t("dm_merge.b.live_call"));
    expect(out).toContain(t("dm_merge.b.not_two"));
    expect(out).toMatch(/<button[^>]*disabled=""[^>]*data-dm-merge/);
    expect(out).not.toMatch(/<button[^>]*disabled=""[^>]*data-dm-try/);
  });

  it("a tried pair says nothing was written; nothing is pressable while a call runs", () => {
    expect(draw(data(), null, { "K1:T1": true })).toContain(t("dmmerge.tried"));
    const busy = draw(data(), "K1:T1");
    expect(busy).toMatch(/<button[^>]*disabled=""[^>]*data-dm-try/);
    expect(busy).toMatch(/<button[^>]*disabled=""[^>]*data-dm-merge/);
  });

  it("no pairs: the empty sentence; the done list offers «رجّع» only for a merge not undone yet", () => {
    expect(draw(data({ items: [] }))).toContain(t("dmmerge.empty"));
    const out = draw(data({ items: [], done: [done(), done({ auditId: "A2", undone: true })] }));
    expect(out).toContain('data-dm-done-row="A1"');
    expect(out).toContain(t("dmmerge.done_undone"));
    expect(out.match(/data-dm-undo/g)).toHaveLength(1);
  });

  it("the backup line warns with its fix when the last full copy is old or missing; the record's own note is always there", () => {
    expect(draw(data())).not.toContain(t("dmmerge.backup.fix"));
    const stale = draw(data({ backup: { lastSuccessAt: "2026-11-01T03:00:00.000Z", freshness: "stale" } }));
    expect(stale).toContain("⚠️");
    expect(stale).toContain(t("dmmerge.backup.fix"));
    const never = draw(data({ backup: { lastSuccessAt: null, freshness: "never" } }));
    expect(never).toContain(t("dmmerge.backup.never"));
    expect(never).toContain(t("dmmerge.record_note"));
  });
});

describe("the pins", () => {
  it("every write is behind a confirmation in the container, and nothing in the list calls the server", () => {
    const src = read("src/components/dm-merge/dm-merge-screen.tsx");
    expect(src).toContain("data-dm-merge-yes");
    expect(src).toContain("data-dm-undo-yes");
    // the buttons of the list only ask for a confirmation; the calls are made after it
    expect(src).toMatch(/onMerge=\{setConfirmMerge\}/);
    expect(src).toMatch(/onUndo=\{setConfirmUndo\}/);
    // server code never enters the client file (types only)
    expect(src).not.toMatch(/import \{[^}]*\} from "@\/server/);
  });

  it("the four routes are thin: withApi, the owner's context, a service of dm-merge-admin", () => {
    for (const f of ["route.ts", "try/route.ts", "apply/route.ts", "undo/route.ts"]) {
      const src = read(`src/app/api/chat/dm-merge/${f}`);
      expect(src).toContain("withApi");
      expect(src).toContain("activeOrgCtx()");
      expect(src).toContain('from "@/server/chat/dm-merge-admin"');
    }
  });

  it("the service refuses a non-owner before it reads or writes anything, and passes the actor to the audit row", () => {
    const src = read("src/server/chat/dm-merge-admin.ts");
    expect((src.match(/assertOwner\(ctx\)/g) ?? []).length).toBe(4);
    expect(src).toContain('new ForbiddenError("dm_merge.owner_only")');
    expect(src).toContain("applyDmMerge(await planOfTwin(ctx, keeperId, twinId), ctx.userId)");
    expect(src).toContain("undoDmMerge(auditId, ctx.userId, ctx.orgId)");
    // never a message text
    expect(src).not.toMatch(/\.body\b/);
  });

  it("the page is the owner's alone: not found for anybody else", () => {
    const src = read("src/app/(app)/owner/dm-merge/page.tsx");
    expect(src).toContain("pageActor()");
    expect(src).toMatch(/if \(!actor\.isOwner\) notFound\(\)/);
  });

  it("every key of the screen has its Arabic sentence", () => {
    for (const k of ["dm_merge.owner_only", "dm_merge.no_such_pair", "dm_merge.no_such_merge", "dm_merge.already_undone", "dm_merge.b.live_call", "dm_merge.b.not_two", "dm_merge.b.other_company", "dm_merge.b.archived", "dm_merge.b.gone", "dm_merge.n.muted_keeper", "dm_merge.n.muted_twin", "dm_merge.n.pinned", "dm_merge.n.archived"]) {
      expect(AR[k], k).toBeTruthy();
    }
  });
});
