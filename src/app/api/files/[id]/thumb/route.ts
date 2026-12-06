import { NextResponse } from "next/server";
import { withApi } from "@/server/api";
import { activeOrgCtx } from "@/server/services/integrations";
import { assertNotGuest } from "@/server/services/guest-guard";
import { assertMayReadFile, openStored } from "@/server/services/files";
import { makeThumbnail, thumbWidthOf, THUMB_MAX_SOURCE_BYTES } from "@/server/files/thumbnail";

/**
 * `?w=160|360|720` → the picture of a file sized for a small slot (WebP). The same door as `/raw`: the same permission check, the same guest refusal; a file
 * that is not a picture, or is too large to decode, is answered 415 and the screen falls back to the original.
 */
export const dynamic = "force-dynamic";

export async function GET(req: Request, { params }: { params: { id: string } }) {
  return withApi(async () => {
    const ctx = await activeOrgCtx();
    assertNotGuest(ctx);
    await assertMayReadFile(ctx, params.id);
    const file = await openStored(ctx.orgId, params.id);
    if (!/^image\/(jpeg|png|webp)$/.test(file.mimeType) || file.size > THUMB_MAX_SOURCE_BYTES) return NextResponse.json({ error: "unsupported", message: "files.not_image" }, { status: 415 });
    const reader = (await file.stream(null)).getReader();
    const chunks: Uint8Array[] = [];
    for (;;) {
      const part = await reader.read();
      if (part.done) break;
      chunks.push(part.value);
    }
    const bytes = new Uint8Array(chunks.reduce((n, c) => n + c.length, 0));
    let at = 0;
    for (const c of chunks) {
      bytes.set(c, at);
      at += c.length;
    }
    // a picture that cannot be decoded is not a server error: the screen falls back to the original
    const thumb = await makeThumbnail(bytes, thumbWidthOf(new URL(req.url).searchParams.get("w"))).catch(() => null);
    if (!thumb) return NextResponse.json({ error: "unsupported", message: "files.not_image" }, { status: 415 });
    return new NextResponse(new Uint8Array(thumb.bytes), {
      status: 200,
      headers: { "content-type": thumb.mimeType, "content-length": String(thumb.bytes.length), "x-content-type-options": "nosniff", "cache-control": "private, max-age=300" },
    });
  });
}
