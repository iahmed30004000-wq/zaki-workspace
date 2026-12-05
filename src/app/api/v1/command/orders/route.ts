import { DoorError, doorJson, doorRoute, readDoorJson } from "@/server/door/http";
import { parseCommandOrder } from "@/server/door/command-payload";
import { authenticateDoor } from "@/server/services/api-door";
import { doorCommandOrder } from "@/server/services/command-door";

/**
 * «مركز القيادة» — `POST /api/v1/command/orders` (docs/contracts/command-door.v1.md): ONE order type, `workspace.create_task`, made as the system's own 🤖 account. The idempotency key is
 * in the body (`idempotency_key`); a repeat of it answers with the first result and writes nothing (`Idempotent-Replayed: true`). Permission `command.write`. Any other type is
 * `422 door.command.unsupported_type`.
 */
export const dynamic = "force-dynamic";

export async function POST(req: Request) {
  return doorRoute(async (requestId) => {
    const who = await authenticateDoor(req, requestId, "command.write");
    const parsed = parseCommandOrder(await readDoorJson(req));
    if (!parsed.ok) {
      if (parsed.code === "door.customer_data_rejected") throw new DoorError(422, parsed.code, "The payload holds customer data. The door takes opaque identifiers and no phone numbers.", { keys: parsed.keys });
      if (parsed.code === "door.command.unsupported_type") throw new DoorError(422, parsed.code, "This door accepts one order type only: workspace.create_task.", { supported: parsed.supported });
      throw new DoorError(422, parsed.code, "The request body is not valid.", parsed.issues);
    }
    const out = await doorCommandOrder(who, parsed.data);
    return doorJson(out.body, { status: out.status, requestId, headers: out.replayed ? { "idempotent-replayed": "true" } : {} });
  });
}
