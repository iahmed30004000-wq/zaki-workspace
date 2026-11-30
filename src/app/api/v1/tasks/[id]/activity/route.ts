import { z } from "zod";
import { DoorError, doorJson, doorRoute } from "@/server/door/http";
import { hasNul } from "@/server/door/payload";
import { authenticateDoor } from "@/server/services/api-door";
import { doorTaskActivity } from "@/server/services/api-door-work";

/**
 * «الباب» — `GET /api/v1/tasks/{id}/activity?limit=&cursor=` (docs/contracts/workspace-door.v1.md, section 12): the card's «سجل النشاط»,
 * newest first: the event, its moment, the columns of a move, and (for a token holding `tasks.read.all`) who did it. Never a comment's
 * text. Permission `tasks.read`; the card must be one the token may read.
 */
export const dynamic = "force-dynamic";

const listQuery = z.object({
  limit: z.coerce.number().int().min(1).max(100).default(50),
  cursor: z.string().min(1).max(64).refine((v) => !hasNul(v), "door.field.nul").optional(),
});

export async function GET(req: Request, ctx: { params: { id: string } }) {
  return doorRoute(async (requestId) => {
    const who = await authenticateDoor(req, requestId, "tasks.read");
    if (hasNul(ctx.params.id)) throw new DoorError(404, "door.not_found", "Not found.");
    const q = listQuery.safeParse(Object.fromEntries(new URL(req.url).searchParams));
    if (!q.success) throw new DoorError(422, "door.validation_failed", "The query is not valid.", q.error.issues.map((i) => ({ path: i.path.join("."), message: i.message })));
    return doorJson(await doorTaskActivity(who, ctx.params.id, q.data), { requestId });
  });
}
