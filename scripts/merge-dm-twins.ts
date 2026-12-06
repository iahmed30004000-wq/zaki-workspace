/**
 * «دمج المحادثات الخاصة المكررة» — two people, one private chat (the owner's order of 2026-12-05).
 *
 *   npx tsx scripts/merge-dm-twins.ts                              DRY RUN (the default): prints, per twin, the counts before and after; writes NOTHING
 *   npx tsx scripts/merge-dm-twins.ts --names                      the same, with the people's display names (staff only)
 *   npx tsx scripts/merge-dm-twins.ts --apply --pair=<keeperId>[,<keeperId>…]   merge those pairs (the id printed as «keeper»); one transaction per twin
 *   npx tsx scripts/merge-dm-twins.ts --apply --all                merge every pair listed
 *   npx tsx scripts/merge-dm-twins.ts --apply --undo=<auditId>     put one merge back exactly (the id each merge prints)
 *   add --org=<id> to look at one company only. Needs DATABASE_URL.
 *
 * The OLDEST chat of a pair stays; the others are emptied into it. Nothing is deleted: messages keep their ids, authors, times, files, reactions and replies.
 * It never prints a message text. Take a backup of the conversation and message tables first (the owner's step) and read the dry run before `--apply`.
 * Safe to re-run: a merged twin is archived and no longer listed, so a second run finds nothing. Exit code: 0 ok, 1 refused or failed.
 */
import { db } from "@/server/db";
import { applyDmMerge, planDmMerges, undoDmMerge, type MergePlan } from "@/server/chat/dm-merge";

const BLOCKERS: Record<string, string> = {
  "dm_merge.b.live_call": "a call is going on in one of the chats",
  "dm_merge.b.not_two": "a chat does not hold exactly the two people",
  "dm_merge.b.other_company": "not a private chat of this company",
  "dm_merge.b.archived": "already archived",
  "dm_merge.b.gone": "a chat of the pair is gone",
};
const NOTES: Record<string, string> = {
  "dm_merge.n.muted_keeper": "muted in the keeper only: stays muted",
  "dm_merge.n.muted_twin": "muted in the twin only: stays muted",
  "dm_merge.n.pinned": "pinned in one chat: stays pinned",
  "dm_merge.n.archived": "archived in one chat only: stays visible",
};

const arg = (name: string) => process.argv.find((a) => a.startsWith(`--${name}=`))?.slice(name.length + 3);
const flag = (name: string) => process.argv.includes(`--${name}`);

function show(plan: MergePlan, who: (id: string) => string, at: number) {
  const { keeper: k, twin: t } = plan;
  console.log(`\n[${at}] org ${plan.orgId}`);
  console.log(`   keeper ${k.id}  space=${k.space}  created ${k.createdAt.toISOString()}`);
  console.log(`   twin   ${t.id}  space=${t.space}  created ${t.createdAt.toISOString()}`);
  const row = (label: string, a: number, b: number) => console.log(`   ${label.padEnd(18)} keeper ${String(a).padStart(4)} + twin ${String(b).padStart(4)}  →  ${String(a + b).padStart(4)}`);
  row("messages", k.messages, t.messages);
  row("not deleted", k.liveMessages, t.liveMessages);
  row("pinned messages", k.pinnedMessages, t.pinnedMessages);
  row("attachments", k.attachments, t.attachments);
  row("calls", k.calls, t.calls);
  row("scheduled", k.scheduled, t.scheduled);
  row("search vectors", k.vectors, t.vectors);
  console.log(`   whiteboard         keeper ${k.hasBoard ? "yes" : "no"}, twin ${t.hasBoard ? "yes" : "no"}${t.hasBoard && !k.hasBoard ? "  (moves)" : t.hasBoard ? "  (stays on the twin)" : ""}`);
  for (const p of plan.people) {
    console.log(`   ${who(p.userId)}: unread keeper ${p.unreadKeeper} + twin ${p.unreadTwin} → after ${p.unreadAfter}${p.notes.length ? "   · " + p.notes.map((k) => NOTES[k] ?? k).join("; ") : ""}`);
  }
  console.log(`   rewrites: ${plan.rewrites.orders} list order(s), ${plan.rewrites.prefs} folder setting(s), ${plan.rewrites.notifications} notification link(s)`);
  if (plan.blockers.length) console.log(`   ⛔ BLOCKED: ${plan.blockers.map((k) => BLOCKERS[k] ?? k).join("; ")}`);
}

async function main(): Promise<number> {
  const org = arg("org");
  const apply = flag("apply");
  const undo = arg("undo");
  if (undo) {
    if (!apply) {
      console.log(`dry run: --undo=${undo} would put that merge back. Add --apply to do it.`);
      return 0;
    }
    const r = await undoDmMerge(undo);
    console.log(`undone: ${r.moved} message(s) went back to the twin.`);
    return 0;
  }

  const pairs = arg("pair")?.split(",").filter(Boolean);
  if (apply && !pairs && !flag("all")) {
    console.error("refused: --apply needs --pair=<keeperId>[,…] or --all");
    return 1;
  }
  const plans = await planDmMerges({ ...(org ? { orgId: org } : {}), ...(pairs ? { keeperIds: pairs } : {}) });
  const people = new Map<string, string>();
  if (flag("names")) {
    const ids = [...new Set(plans.flatMap((p) => p.people.map((x) => x.userId)))];
    for (const u of await db.user.findMany({ where: { id: { in: ids } }, select: { id: true, name: true } })) people.set(u.id, u.name);
  }
  const who = (id: string) => (people.size ? `${people.get(id) ?? "?"} (${id})` : id);
  console.log(`${plans.length} twin(s) to merge${apply ? "" : "   — DRY RUN, nothing is written"}`);
  plans.forEach((p, i) => show(p, who, i + 1));
  const total = plans.reduce((n, p) => n + p.twin.messages, 0);
  console.log(`\n${total} message(s) would move.`);
  if (!apply) {
    console.log("nothing was changed. To merge: --apply --pair=<keeper id> (one first), then --apply --all.");
    return 0;
  }
  let failed = 0;
  for (const p of plans) {
    if (p.blockers.length) {
      console.log(`skipped ${p.twin.id}: blocked`);
      failed++;
      continue;
    }
    try {
      const done = await applyDmMerge(p);
      console.log(`merged ${p.twin.id} → ${p.keeper.id}: ${done.moved} message(s). To undo: --apply --undo=${done.auditId}`);
    } catch (err) {
      failed++;
      console.error(`FAILED ${p.twin.id}: ${err instanceof Error ? err.message : String(err)} — nothing of it was changed`);
    }
  }
  return failed ? 1 : 0;
}

main()
  .then((code) => {
    process.exitCode = code;
  })
  .catch((err) => {
    console.error(err instanceof Error ? err.message : err);
    process.exitCode = 1;
  })
  .finally(() => db.$disconnect());
