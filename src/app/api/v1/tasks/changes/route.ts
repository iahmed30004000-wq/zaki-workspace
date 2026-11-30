import { z } from "zod";
import { DoorError, doorJson, doorRoute } from "@/server/door/http";
import { dueDateInRange } from "@/server/door/payload";
import { authenticateDoor } from "@/server/services/api-door";
import { doorTaskChanges, parseChangesCursor } from "@/server/services/api-door-work";

/**
 * «الباب» — `GET /api/v1/tasks/changes?since=<ISO instant>&limit=` (then `?cursor=` for the next page) (docs/contracts/workspace-door.v1.md,
 * section 12): what was written to «سجل النشاط» of the cards the token may read, OLDEST first, each with the card as it is now. This is how a
 * move made inside Workspace reaches the sender: it asks every minute or so with the `at` of the last change it holds. Permission `tasks.read`.
 */
export const dynamic = "force-dynamic";

const query = z
  .object({
    // the years 2000 to 2100, as for a due date: an instant outside them is a 422 here, never a database error
    since: z.string().datetime({ offset: true }).refine(dueDateInRange, "door.field.since_range").optional(),
    cursor: z.string().min(1).max(80).optional(),
    limit: z.coerce.number().int().min(1).max(100).default(50),
  })
  .refine((v) => Boolean(v.since) !== Boolean(v.cursor), { path: ["since"], message: "send since (an ISO instant with an offset) or cursor, exactly one" });

export async function GET(req: Request) {
  return doorRoute(async (requestId) => {
    const who = await authenticateDoor(req, requestId, "tasks.read");
    const q = query.safeParse(Object.fromEntries(new URL(req.url).searchParams));
    if (!q.success) throw new DoorError(422, "door.validation_failed", "The query is not valid.", q.error.issues.map((i) => ({ path: i.path.join("."), message: i.message })));
    const cursor = q.data.cursor ? parseChangesCursor(q.data.cursor) : undefined;
    if (cursor === null) throw new DoorError(422, "door.validation_failed", "The query is not valid.", [{ path: "cursor", message: "not a cursor this route returned" }]);
    return doorJson(await doorTaskChanges(who, { limit: q.data.limit, ...(cursor ? { cursor } : {}), ...(q.data.since ? { since: new Date(q.data.since) } : {}) }), { requestId });
  });
}
