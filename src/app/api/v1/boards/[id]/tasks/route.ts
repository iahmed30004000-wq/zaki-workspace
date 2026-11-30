import { z } from "zod";
import { DoorError, doorJson, doorRoute } from "@/server/door/http";
import { hasNul } from "@/server/door/payload";
import { authenticateDoor } from "@/server/services/api-door";
import { doorBoardTasks } from "@/server/services/api-door-work";

/**
 * «الباب» — `GET /api/v1/boards/{id}/tasks?limit=&cursor=` (docs/contracts/workspace-door.v1.md, section 12): the open cards of one board of
 * the token's space, newest first, each with the ids of the people who hold it. Never a private card. Permission `tasks.read.all`.
 */
export const dynamic = "force-dynamic";

const listQuery = z.object({
  limit: z.coerce.number().int().min(1).max(100).default(50),
  cursor: z.string().min(1).max(64).refine((v) => !hasNul(v), "door.field.nul").optional(),
});

export async function GET(req: Request, ctx: { params: { id: string } }) {
  return doorRoute(async (requestId) => {
    const who = await authenticateDoor(req, requestId, "tasks.read.all");
    if (hasNul(ctx.params.id)) throw new DoorError(404, "door.board_not_found", "That board does not exist in the space this token reads.");
    const q = listQuery.safeParse(Object.fromEntries(new URL(req.url).searchParams));
    if (!q.success) throw new DoorError(422, "door.validation_failed", "The query is not valid.", q.error.issues.map((i) => ({ path: i.path.join("."), message: i.message })));
    return doorJson(await doorBoardTasks(who, ctx.params.id, q.data), { requestId });
  });
}
