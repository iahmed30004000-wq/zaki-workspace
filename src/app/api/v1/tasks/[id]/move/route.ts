import { DoorError, doorJson, doorRoute, readDoorJson } from "@/server/door/http";
import { hasNul, moveBodySchema, parseDoorBody } from "@/server/door/payload";
import { authenticateDoor, idempotencyKeyOf } from "@/server/services/api-door";
import { doorMoveTask } from "@/server/services/api-door-work";

/**
 * «الباب» — `POST /api/v1/tasks/{id}/move` (docs/contracts/workspace-door.v1.md, section 12): move a card the token may read to another
 * column of its board, as the person who moved it (`actorUserId`), or as the token's own identity when nobody is named. The app's own
 * move route decides whether that person may; the move is one line of «سجل النشاط» under their name. Permission `tasks.move`,
 * header `Idempotency-Key` required.
 */
export const dynamic = "force-dynamic";

export async function POST(req: Request, ctx: { params: { id: string } }) {
  return doorRoute(async (requestId) => {
    const who = await authenticateDoor(req, requestId, "tasks.move");
    const key = idempotencyKeyOf(req);
    if (hasNul(ctx.params.id)) throw new DoorError(404, "door.not_found", "Not found.");
    const parsed = parseDoorBody(moveBodySchema, await readDoorJson(req));
    if (!parsed.ok) {
      if (parsed.code === "door.customer_data_rejected") {
        throw new DoorError(422, parsed.code, "The payload names customer data. The door takes opaque identifiers only.", { keys: parsed.keys });
      }
      throw new DoorError(422, parsed.code, "The request body is not valid.", parsed.issues);
    }
    const out = await doorMoveTask(who, key, ctx.params.id, parsed.data);
    return doorJson(out.body, { status: out.status, requestId, headers: out.replayed ? { "idempotent-replayed": "true" } : {} });
  });
}
