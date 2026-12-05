/**
 * «محادثات خاصة مكرّرة» — a REPORT (dry run, the only mode): which pairs of people have more than one private chat (and whether two of them are in the SAME place).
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
    const ids = [...new Set(report.pairs.flatMap((t) => t.pair))];
    for (const u of await db.user.findMany({ where: { id: { in: ids } }, select: { id: true, name: true } })) people.set(u.id, u.name);
  }
  const who = (id: string) => (names ? `${people.get(id) ?? "?"} (${id})` : id);
  console.log(`pairs with more than one private chat: ${report.pairs.length}   |   with a twin in the SAME place: ${report.twins.length}   |   only in different spaces: ${report.byDesign.length}`);
  for (const t of report.pairs) {
    console.log(`\n[${t.samePlace ? "TWIN IN ONE PLACE" : "different spaces"}] org ${t.orgId}  ${who(t.pair[0])}  ↔  ${who(t.pair[1])}`);
    t.rows.forEach((r, i) => {
      console.log(`   ${i === 0 ? "keep ←" : "other "} ${r.id}  space=${r.spaceName ?? "-"}  key=${r.dmKey ?? "NULL"}  created ${r.createdAt.toISOString()}  messages ${r.messages}  last ${r.lastMessageAt?.toISOString() ?? "-"}`);
    });
  }
  console.log("\nnothing was changed.");
}

main()
  .catch((err) => {
    console.error(err instanceof Error ? err.message : err);
    process.exitCode = 1;
  })
  .finally(() => db.$disconnect());
