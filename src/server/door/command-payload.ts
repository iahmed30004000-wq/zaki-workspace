import { z } from "zod";
import { findCustomerDataKeys, hasNul, IDEMPOTENCY_KEY, dueDateInRange, type FieldIssue } from "@/server/door/payload";
import { hasPhoneNumber } from "@/server/door/message-payload";

/**
 * «مركز القيادة» (docs/contracts/command-door.v1.md): what Zaki Command may send to `POST /api/v1/command/orders`. This file IS the validation. Pure (no database).
 *
 *  - ONE order type, `workspace.create_task`. Any other `type` (or none) is the typed error `door.command.unsupported_type`, answered before the rest of the body is looked at.
 *  - STRICT: a field nobody declared is refused (422), never ignored.
 *  - The key-name check of v1 runs first (a field NAMED like customer data is `door.customer_data_rejected`), and the two free texts are checked with the phone pattern
 *    of the chat filter, as the card of `/api/v2/messages` is: a long number is refused, with its path and never its value.
 *  - `idempotency_key` is in the body (the contract of Command says so) and has the door's shape: 8 to 128 of letters, digits and `. _ : -`.
 */

export const COMMAND_ORDER_TYPES = ["workspace.create_task"] as const;
export type CommandOrderType = (typeof COMMAND_ORDER_TYPES)[number];

const text = (max: number, min = 1) =>
  z
    .string()
    .refine((v) => !hasNul(v), "door.field.nul")
    .pipe(z.string().trim().min(min).max(max));

export const commandOrderSchema = z
  .object({
    type: z.literal("workspace.create_task"),
    idempotency_key: z.string().regex(IDEMPOTENCY_KEY, "door.field.idempotency_key"),
    /** The role the task is for: the name of a department of the company, exactly as `open_by_role` of the snapshot names it. */
    role: text(80),
    title_ar: text(280),
    details_ar: z
      .string()
      .refine((v) => !hasNul(v), "door.field.nul")
      .pipe(z.string().max(10_000))
      .nullable()
      .optional(),
    /** `YYYY-MM-DD` (the whole day, in the company's zone) or a full ISO instant with an offset; the year is 2000 to 2100. Absent: the company's default; null: no due date. */
    due_at: z.string().datetime({ offset: true }).or(z.string().date()).refine(dueDateInRange, "door.field.due_date_range").nullable().optional(),
  })
  .strict();
export type CommandOrder = z.infer<typeof commandOrderSchema>;

export type ParsedOrder =
  | { ok: true; data: CommandOrder }
  | { ok: false; code: "door.customer_data_rejected"; keys: string[] }
  | { ok: false; code: "door.command.unsupported_type"; supported: readonly string[] }
  | { ok: false; code: "door.validation_failed"; issues: FieldIssue[] };

export function parseCommandOrder(body: unknown): ParsedOrder {
  if (body === null || typeof body !== "object" || Array.isArray(body)) {
    return { ok: false, code: "door.validation_failed", issues: [{ path: "", message: "the body must be a JSON object" }] };
  }
  const keys = findCustomerDataKeys(body);
  if (keys.length) return { ok: false, code: "door.customer_data_rejected", keys };
  const type = (body as { type?: unknown }).type;
  if (typeof type !== "string" || !(COMMAND_ORDER_TYPES as readonly string[]).includes(type)) {
    return { ok: false, code: "door.command.unsupported_type", supported: COMMAND_ORDER_TYPES };
  }
  const parsed = commandOrderSchema.safeParse(body);
  if (!parsed.success) {
    return {
      ok: false,
      code: "door.validation_failed",
      issues: parsed.error.issues.map((i) => ({ path: i.path.join("."), message: i.code === "unrecognized_keys" ? `unknown field: ${i.keys.join(", ")}` : i.message })),
    };
  }
  const phones = (["title_ar", "details_ar"] as const).filter((k) => {
    const v = parsed.data[k];
    return typeof v === "string" && hasPhoneNumber(v);
  });
  if (phones.length) return { ok: false, code: "door.customer_data_rejected", keys: [...phones] };
  return { ok: true, data: parsed.data };
}
