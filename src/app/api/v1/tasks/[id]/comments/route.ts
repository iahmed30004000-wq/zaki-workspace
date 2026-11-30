import { DoorError, doorJson, doorRoute, readDoorJson } from "@/server/door/http";
import { commentBodySchema, hasNul, parseDoorBody } from "@/server/door/payload";
import { authenticateDoor, idempotencyKeyOf } from "@/server/services/api-door";
import { doorCommentTask } from "@/server/services/api-door-work";

/**
 * «الباب» — `POST /api/v1/tasks/{id}/comments` (docs/contracts/workspace-door.v1.md, section 12): a short comment on a card the token may
 * read, written as the person who wrote it (`actorUserId`), or as the token's own identity when nobody is named. The app's own comment
 * route decides whether that person may; the answer carries no text. Permission `tasks.comment`, header `Idempotency-Key` required.
 */
export const dynamic = "force-dynamic";

export async function POST(req: Request, ctx: { params: { id: string } }) {
  return doorRoute(async (requestId) => {
    const who = await authenticateDoor(req, requestId, "tasks.comment");
    const key = idempotencyKeyOf(req);
    if (hasNul(ctx.params.id)) throw new DoorError(404, "door.not_found", "Not found.");
    const parsed = parseDoorBody(commentBodySchema, await readDoorJson(req));
    if (!parsed.ok) {
      if (parsed.code === "door.customer_data_rejected") {
        throw new DoorError(422, parsed.code, "The payload names customer data. The door takes opaque identifiers only.", { keys: parsed.keys });
      }
      throw new DoorError(422, parsed.code, "The request body is not valid.", parsed.issues);
    }
    const out = await doorCommentTask(who, key, ctx.params.id, parsed.data);
    return doorJson(out.body, { status: out.status, requestId, headers: out.replayed ? { "idempotent-replayed": "true" } : {} });
  });
}
