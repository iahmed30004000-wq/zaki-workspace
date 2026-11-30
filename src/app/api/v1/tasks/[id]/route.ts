import { DoorError, doorJson, doorRoute } from "@/server/door/http";
import { hasNul } from "@/server/door/payload";
import { authenticateDoor } from "@/server/services/api-door";
import { doorReadTask } from "@/server/services/api-door-work";

/**
 * «الباب» — `GET /api/v1/tasks/{id}`: a task THIS token created; with `tasks.read.all` (section 12 of the contract) also any card of the token's space that is
 * open to the whole space. Anything else is 404. Permission `tasks.read` (or `tasks.write`, or `tasks.read.all`).
 */
export const dynamic = "force-dynamic";

export async function GET(req: Request, ctx: { params: { id: string } }) {
  return doorRoute(async (requestId) => {
    const who = await authenticateDoor(req, requestId, "tasks.read");
    // a NUL character in the id cannot name anything (and would be a database error): the same 404 as any other unknown id
    if (hasNul(ctx.params.id)) throw new DoorError(404, "door.not_found", "Not found.");
    return doorJson({ data: await doorReadTask(who, ctx.params.id) }, { requestId });
  });
}
