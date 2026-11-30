import { z } from "zod";
import { DoorError, doorJson, doorRoute } from "@/server/door/http";
import { authenticateDoor } from "@/server/services/api-door";
import { doorPeopleStats } from "@/server/services/api-door-work";

/**
 * «الباب» — `GET /api/v1/people/stats?from=YYYY-MM-DD&to=YYYY-MM-DD` (docs/contracts/workspace-door.v1.md, section 12): per person, what
 * «لوحة المالك» shows for the same window (finished, open, overdue, finished on time %) and the link to the person's page. Computed by the
 * board's own route as the person who made the token. Counts only. Permission `people.stats.read`.
 */
export const dynamic = "force-dynamic";

const DAY = /^\d{4}-\d{2}-\d{2}$/;
const query = z
  .object({ from: z.string().regex(DAY).optional(), to: z.string().regex(DAY).optional() })
  .refine((v) => Boolean(v.from) === Boolean(v.to), { path: ["from"], message: "send from and to together (YYYY-MM-DD), or neither for the last 14 days" });

export async function GET(req: Request) {
  return doorRoute(async (requestId) => {
    const who = await authenticateDoor(req, requestId, "people.stats.read");
    const q = query.safeParse(Object.fromEntries(new URL(req.url).searchParams));
    if (!q.success) throw new DoorError(422, "door.validation_failed", "The query is not valid.", q.error.issues.map((i) => ({ path: i.path.join("."), message: i.message })));
    return doorJson({ data: await doorPeopleStats(who, { ...(q.data.from ? { from: q.data.from } : {}), ...(q.data.to ? { to: q.data.to } : {}) }) }, { requestId });
  });
}
