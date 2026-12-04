import { z } from "zod";
import { DoorError, doorJson, doorRoute } from "@/server/door/http";
import { authenticateDoor } from "@/server/services/api-door";
import { doorCommandSnapshot } from "@/server/services/command-door";

/**
 * «مركز القيادة» — `GET /api/v1/command/snapshot?from=YYYY-MM-DD&to=YYYY-MM-DD` (docs/contracts/command-door.v1.md): the task load of the token's space per role. Counts only: no person,
 * no title, no private card. Permission `command.read`, held only by the system «مركز القيادة» of «توكنات الأنظمة».
 */
export const dynamic = "force-dynamic";

const DAY = /^\d{4}-\d{2}-\d{2}$/;
const query = z
  .object({ from: z.string().regex(DAY).optional(), to: z.string().regex(DAY).optional() })
  .strict()
  .refine((v) => Boolean(v.from) === Boolean(v.to), { path: ["from"], message: "send from and to together (YYYY-MM-DD), or neither for the last 14 days" });

export async function GET(req: Request) {
  return doorRoute(async (requestId) => {
    const who = await authenticateDoor(req, requestId, "command.read");
    const q = query.safeParse(Object.fromEntries(new URL(req.url).searchParams));
    if (!q.success) throw new DoorError(422, "door.validation_failed", "The query is not valid.", q.error.issues.map((i) => ({ path: i.path.join("."), message: i.message })));
    return doorJson(await doorCommandSnapshot(who, { ...(q.data.from ? { from: q.data.from } : {}), ...(q.data.to ? { to: q.data.to } : {}) }), { requestId });
  });
}
