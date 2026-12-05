/**
 * «محادثات خاصة مكرّرة» — a REPORT (dry run, the only mode): which pairs of people have two private chats in the same place.
 *
 *   npx tsx scripts/report-dm-twins.ts                 all companies
 *   npx tsx scripts/report-dm-twins.ts --org=<id>      one company
 *   npx tsx scripts/report-dm-twins.ts --names         add the people's display names (staff only; the default prints ids)
 *
 * It READS and prints. It never writes, merges or deletes: a merge is the owner's decision, made from this report. Needs DATABASE_URL.
 * Two chats of one pair in DIFFERENT spaces are on purpose (each space is like a separate account) and are listed apart.
 */
import { db } from "@/server/db";
import { reportDmTwins } from "@/server/chat/dm-twins";

async function main() {
  const org = process.argv.find((a) => a.startsWith("--org="))?.slice(6);
  const names = process.argv.includes("--names");
  const report = await reportDmTwins(org);
  const people = new Map<string, string>();
  if (names) {
    const ids = [...new Set([...report.twins.flatMap((t) => t.pair), ...report.byDesign.flatMap((t) => t.pair)])];
    for (const u of await db.user.findMany({ where: { id: { in: ids } }, select: { id: true, name: true } })) people.set(u.id, u.name);
  }
  const who = (id: string) => (names ? `${people.get(id) ?? "?"} (${id})` : id);
  console.log(`twins in the same place: ${report.twins.length} pair(s)   |   one chat per space, on purpose: ${report.byDesign.length} pair(s)`);
  for (const t of report.twins) {
    console.log(`\n[TWIN] org ${t.orgId}  ${who(t.pair[0])}  ↔  ${who(t.pair[1])}   place ${t.place}`);
    t.rows.forEach((r, i) => {
      console.log(`   ${i === 0 ? "keep ←" : "twin  "} ${r.id}  key=${r.dmKey ?? "NULL"}  created ${r.createdAt.toISOString()}  messages ${r.messages}  last ${r.lastMessageAt?.toISOString() ?? "-"}`);
    });
  }
  for (const d of report.byDesign) console.log(`\n[by design] org ${d.orgId}  ${who(d.pair[0])}  ↔  ${who(d.pair[1])}   in ${d.places.length} places: ${d.places.join(", ")}`);
  console.log("\nnothing was changed.");
}

main()
  .catch((err) => {
    console.error(err instanceof Error ? err.message : err);
    process.exitCode = 1;
  })
  .finally(() => db.$disconnect());
