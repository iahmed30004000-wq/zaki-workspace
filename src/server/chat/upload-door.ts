import { z } from "zod";
import { ValidationError } from "@/server/auth";
import { createChatUpload } from "@/server/chat/attachments";
import type { requireActor } from "@/server/policy/actor";
import type { ReceivedUpload } from "@/server/files/upload-stream";

const formKind = z.enum(["IMAGE", "VIDEO", "AUDIO", "FILE", "VOICE", "VIDEO_NOTE"]);

/**
 * What a chat attachment's door does once the bytes are on disk — shared by the one-shot door below and the piece-by-piece one
 * (`/api/uploads`), so the two can never differ: the form's fields are checked, the bytes decide the kind, the ceiling is the sniffed kind's.
 */
export async function acceptChatUpload(actor: Awaited<ReturnType<typeof requireActor>>, received: ReceivedUpload, fields: Record<string, string>) {
  const parsed = formKind.safeParse(fields.kind);
  if (!parsed.success) throw new ValidationError([{ path: "kind", message: "chat.f.kind_required" }]);
  const durationRaw = fields.durationMs;
  const peaksRaw = fields.peaks;
  let peaks: unknown;
  if (typeof peaksRaw === "string" && peaksRaw.trim() !== "") {
    try {
      peaks = JSON.parse(peaksRaw);
    } catch {
      throw new ValidationError([{ path: "peaks", message: "chat.f.bad_peaks" }]);
    }
  }
  return createChatUpload({
    actor,
    name: received.name,
    upload: received,
    declaredKind: parsed.data,
    durationMs: typeof durationRaw === "string" ? Number(durationRaw) : undefined,
    peaks,
  });
}
