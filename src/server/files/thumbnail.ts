/**
 * A picture sized for its slot (Q1.4). The product sheets show many pictures in small places (a row of thumbnails, a card of the cover-flow); sending every one
 * at its full size is what makes such a screen heavy on a phone. The widths are a short fixed list, so the cache holds a few variants, never one per request.
 */
export const THUMB_WIDTHS = [160, 360, 720] as const;
export type ThumbWidth = (typeof THUMB_WIDTHS)[number];
/** the largest source it will decode (the sheets' pictures are at most 8 MB) */
export const THUMB_MAX_SOURCE_BYTES = 12 * 1024 * 1024;

/** The smallest allowed width that is at least as wide as asked (a width that is not a number or not in the list gets the middle one). */
export function thumbWidthOf(raw: string | null): ThumbWidth {
  const n = Number(raw);
  if (!Number.isFinite(n) || n <= 0) return 360;
  return THUMB_WIDTHS.find((w) => w >= n) ?? THUMB_WIDTHS[THUMB_WIDTHS.length - 1]!;
}

export async function makeThumbnail(bytes: Uint8Array, width: ThumbWidth): Promise<{ bytes: Buffer; mimeType: "image/webp" }> {
  const sharp = (await import("sharp")).default;
  // `rotate()` applies the camera's orientation; the picture is never enlarged
  const out = await sharp(Buffer.from(bytes)).rotate().resize({ width, withoutEnlargement: true }).webp({ quality: 78 }).toBuffer();
  return { bytes: out, mimeType: "image/webp" };
}
