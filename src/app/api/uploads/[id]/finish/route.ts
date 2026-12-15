import { NextResponse } from "next/server";
import { withApi } from "@/server/api";
import { ForbiddenError, NotFoundError, ValidationError } from "@/server/auth";
import { requireActor } from "@/server/policy/actor";
import { assertNotGuest } from "@/server/services/guest-guard";
import { finishChunked, withChunkedLock } from "@/server/files/chunked";
import { chunkedRefusal } from "@/server/files/chunked-door";
import { acceptChatUpload } from "@/server/chat/upload-door";
import { acceptLibraryUpload } from "@/server/files/library-door";

/**
 * POST — the file is whole: it goes through the SAME function as the one-shot door of its target (`acceptChatUpload` / `acceptLibraryUpload`), so the
 * answer, the sniffing, the ceilings and the rank checks are exactly that door's. The partial is thrown away once it is accepted, and also when it
 * is refused for what it is (a wrong kind, a ceiling); a failure that is not the file's (the database) keeps it, so finishing again works.
 */
export async function POST(_req: Request, { params }: { params: { id: string } }) {
  return withApi(async () => {
    const actor = await requireActor();
    // one finish at a time, and no piece lands while it runs: a second press (or a retry) finds the upload gone, not a second file
    return withChunkedLock(params.id, async () => {
      let finished;
      try {
        finished = await finishChunked(params.id, actor.userId);
      } catch (err) {
        return chunkedRefusal(err);
      }
      const { received, meta } = finished;
      // an upload opened in another company is not this one's to finish
      if (meta.orgId !== actor.orgId) {
        await received.cleanup();
        throw new NotFoundError("upload.not_found");
      }
      let discard = true;
      try {
        if (meta.target === "chat") return NextResponse.json(await acceptChatUpload(actor, received, meta.fields), { status: 201 });
        const ctx = { orgId: actor.orgId, orgRole: actor.role, userId: actor.userId };
        assertNotGuest(ctx);
        return NextResponse.json(await acceptLibraryUpload(ctx, received), { status: 201 });
      } catch (err) {
        discard = err instanceof ValidationError || err instanceof ForbiddenError || err instanceof NotFoundError;
        throw err;
      } finally {
        if (discard) await received.cleanup();
      }
    });
  });
}
