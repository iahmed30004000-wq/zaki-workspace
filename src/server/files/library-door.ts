import { ingest } from "@/server/services/files";
import { currentSpace } from "@/server/services/current-space";
import type { OrgAccessContext } from "@/server/auth";
import type { ReceivedUpload } from "@/server/files/upload-stream";

/**
 * What the library's door does once the bytes are on disk — shared by the one-shot door (`POST /api/files`) and the piece-by-piece one
 * (`/api/uploads`), so the two can never differ: the file goes to the library of the space the person is in, through `ingest` (the bytes are
 * sniffed, the rank and the ceiling are checked there, Drive first).
 */
export async function acceptLibraryUpload(ctx: OrgAccessContext, received: ReceivedUpload) {
  const space = await currentSpace({ userId: ctx.userId, orgId: ctx.orgId, role: ctx.orgRole });
  return ingest(ctx, { name: received.name, path: received.path, size: received.size, prefix: received.prefix }, undefined, "LIBRARY", undefined, { workspaceId: space?.id ?? null });
}
