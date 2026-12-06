import { db } from "@/server/db";
import { ForbiddenError, NotFoundError, ValidationError, type OrgAccessContext } from "@/server/auth";
import type { Actor } from "@/server/policy/actor";
import { Prisma } from "@prisma/client";
import { ingest, openStored } from "@/server/services/files";
import { createChatUpload } from "@/server/chat/attachments";
import { sendMessage } from "@/server/chat/messages";
import type { MessageDto } from "@/server/chat/dto";
import { knowledgeAccess, readSheet } from "@/server/services/knowledge";
import { sniffMimeType } from "@/server/files/sniff";

/**
 * Product photos and feedback pictures (Q1.2). They are NOT library files: they are stored through the sheet's own door as `StoredFile.purpose =
 * "KNOWLEDGE"` (the library lists only `LIBRARY`), linked to the sheet by a `CardAttachment` whose `role` is GALLERY (the photos of the product, on top of
 * the sheet) or FEEDBACK («آراء الزباين»).
 *
 *  - WHO READS a photo: whoever may read its sheet. A FEEDBACK item is read by the others only once it has the customer's consent AND an approver's approval;
 *    the editors always (`mayReadKnowledgeFile` is called by `assertMayReadFile`).
 *  - WHO WRITES: the sheet's editors; the approvers approve. The caps: 30 photos, 60 feedback items.
 *  - A FEEDBACK picture is somebody's private chat: the browser covers the name, the number and the profile picture BEFORE anything is sent, and says so
 *    (`covered`); the server refuses an item that does not say it, and never offers one without consent and approval.
 *  - Only pictures (JPEG, PNG, WebP), at most 8 MB; the bytes are sniffed, the client's type is ignored.
 */
/** One at a time per key, inside this process (the app is one container). */
const chains = new Map<string, Promise<unknown>>();
async function serial<T>(key: string, fn: () => Promise<T>): Promise<T> {
  const before = chains.get(key) ?? Promise.resolve();
  const run = before.catch(() => undefined).then(fn);
  chains.set(key, run);
  try {
    return await run;
  } finally {
    if (chains.get(key) === run) chains.delete(key);
  }
}

export const MEDIA_ROLES = ["GALLERY", "FEEDBACK"] as const;
export type MediaRole = (typeof MEDIA_ROLES)[number];
export const GALLERY_CAP = 30;
export const FEEDBACK_CAP = 60;
export const MEDIA_MAX_BYTES = 8 * 1024 * 1024;
const IMAGE_TYPES = new Set(["image/jpeg", "image/png", "image/webp"]);

export interface FeedbackMeta {
  kind: "image";
  /** the customer agreed that it may be published */
  consent: boolean;
  /** the browser painted its rectangles over the private parts before this was sent */
  covered: boolean;
  approvedById?: string;
  approvedAt?: string;
  source?: string;
}

const asMeta = (v: unknown): Partial<FeedbackMeta> => (typeof v === "object" && v !== null && !Array.isArray(v) ? (v as Partial<FeedbackMeta>) : {});
const isApproved = (m: Partial<FeedbackMeta>): boolean => m.consent === true && typeof m.approvedAt === "string" && m.approvedAt.length > 0;

export interface MediaItemDTO {
  id: string;
  fileId: string;
  role: MediaRole;
  caption: string | null;
  position: number;
  /** FEEDBACK only, for editors: where the item stands */
  state?: { consent: boolean; approved: boolean };
  /** the address of its bytes (`/api/files/<id>/raw`) */
  url: string;
  /** GALLERY only: this photo is the cover of the sheet (the picture that stands for it in the list) */
  isCover?: boolean;
}

export interface MediaListDTO {
  gallery: MediaItemDTO[];
  feedback: MediaItemDTO[];
  /** the gallery photo that is the cover, or null (a sheet without photos) */
  coverAttachmentId: string | null;
  canEdit: boolean;
  canApprove: boolean;
}

function toDto(row: { id: string; fileId: string; role: string; caption: string | null; position: number; meta: unknown }, editor: boolean): MediaItemDTO {
  const role = row.role === "FEEDBACK" ? "FEEDBACK" : "GALLERY";
  const m = asMeta(row.meta);
  return {
    id: row.id,
    fileId: row.fileId,
    role,
    caption: row.caption,
    position: row.position,
    url: `/api/files/${row.fileId}/raw`,
    ...(role === "FEEDBACK" && editor ? { state: { consent: m.consent === true, approved: isApproved(m) } } : {}),
  };
}

/** The sheet's photos and feedback, as this person may see them. The sheet itself must be readable by them (`readSheet`). */
export async function listMedia(actor: Actor, cardId: string): Promise<MediaListDTO> {
  const sheet = await readSheet(actor, cardId);
  const access = await knowledgeAccess(actor);
  const [rows, card] = await Promise.all([
    db.cardAttachment.findMany({
      where: { cardId, file: { purpose: "KNOWLEDGE", deletedAt: null } },
      orderBy: [{ position: "asc" }, { createdAt: "asc" }, { id: "asc" }],
      select: { id: true, fileId: true, role: true, caption: true, position: true, meta: true },
    }),
    db.card.findUnique({ where: { id: cardId }, select: { coverFileId: true } }),
  ]);
  const gallery = rows.filter((r) => r.role !== "FEEDBACK").map((r) => ({ ...toDto(r, access.editor), isCover: r.fileId === card?.coverFileId }));
  const feedback = rows.filter((r) => r.role === "FEEDBACK" && (access.editor || isApproved(asMeta(r.meta)))).map((r) => toDto(r, access.editor));
  return { gallery, feedback, coverAttachmentId: gallery.find((g) => g.isCover)?.id ?? null, canEdit: sheet.canEdit, canApprove: sheet.canApprove };
}

/**
 * Which photo stands for a sheet. The first GALLERY picture becomes the cover by itself when the sheet has none (Q1.4); the editor can pick another, and when
 * the cover is taken away the next photo takes its place. Only a GALLERY photo of the sheet can be the cover — a feedback picture never is, because it is
 * somebody's private chat and is offered only with consent and approval.
 */
export function nextCoverFileId(gallery: ReadonlyArray<{ fileId: string }>, removedFileId: string, currentCover: string | null): string | null {
  if (currentCover !== removedFileId) return currentCover;
  return gallery.find((g) => g.fileId !== removedFileId)?.fileId ?? null;
}

async function sheetCard(actor: Actor, cardId: string, spaceId: string): Promise<{ id: string }> {
  const card = await db.card.findFirst({ where: { id: cardId, orgId: actor.orgId, workspaceId: spaceId, kind: "PRODUCT", archivedAt: null }, select: { id: true } });
  if (!card) throw new NotFoundError("cards.not_found");
  return card;
}

export async function addMedia(
  actor: Actor,
  ctx: OrgAccessContext,
  cardId: string,
  input: { role: MediaRole; file: { name: string; path: string; size: number; prefix: Uint8Array }; caption?: string | null; covered?: boolean; consent?: boolean },
): Promise<MediaItemDTO> {
  const access = await knowledgeAccess(actor);
  if (!access.editor) throw new ForbiddenError("knowledge.readonly");
  await sheetCard(actor, cardId, access.spaceId);
  if (!(MEDIA_ROLES as readonly string[]).includes(input.role)) throw new ValidationError([{ path: "role", message: "knowledge.media.e.role" }]);
  // only pictures: judged on the bytes before anything is stored
  const mime = sniffMimeType(input.file.prefix);
  if (!mime || !IMAGE_TYPES.has(mime)) throw new ValidationError([{ path: "file", message: "knowledge.media.e.image_only" }]);
  if (input.role === "FEEDBACK" && input.covered !== true) throw new ValidationError([{ path: "covered", message: "knowledge.media.e.cover_first" }]);
  const cap = input.role === "FEEDBACK" ? FEEDBACK_CAP : GALLERY_CAP;
  // one upload at a time per sheet and kind (this process): the cap and the next position are read and used without another upload between
  return serial(`${cardId}:${input.role}`, async () => {
    const have = await db.cardAttachment.count({ where: { cardId, role: input.role, file: { purpose: "KNOWLEDGE", deletedAt: null } } });
    if (have >= cap) throw new ValidationError([{ path: "role", message: "knowledge.media.e.cap" }]);
    const made = await ingest(ctx, { name: input.file.name, path: input.file.path, size: input.file.size, prefix: input.file.prefix }, undefined, "KNOWLEDGE", undefined, { maxBytes: MEDIA_MAX_BYTES });
    try {
      const position = (await db.cardAttachment.aggregate({ where: { cardId, role: input.role }, _max: { position: true } }))._max.position ?? -1;
      const meta: FeedbackMeta | null = input.role === "FEEDBACK" ? { kind: "image", consent: input.consent === true, covered: true, source: "upload" } : null;
      const row = await db.cardAttachment.create({
        data: { cardId, fileId: made.id, position: position + 1, caption: input.caption?.trim() ? input.caption.trim().slice(0, 200) : null, addedById: actor.userId, role: input.role, ...(meta ? { meta: meta as unknown as Prisma.InputJsonValue } : {}) },
        select: { id: true, fileId: true, role: true, caption: true, position: true, meta: true },
      });
      // the first photo of a sheet that has no cover becomes its cover (race-safe: only a card that still has none)
      let isCover = false;
      if (input.role === "GALLERY") isCover = (await db.card.updateMany({ where: { id: cardId, coverFileId: null }, data: { coverFileId: made.id } })).count === 1;
      return { ...toDto(row, true), ...(input.role === "GALLERY" ? { isCover } : {}) };
    } catch (err) {
      // the file was stored but its link was not made: it is nobody's, so it goes (never an orphan of a private screenshot)
      await db.storedFile.update({ where: { id: made.id }, data: { deletedAt: new Date() } }).catch(() => undefined);
      throw err;
    }
  });
}

/** Consent (an editor, with the customer's word) and approval (an approver, only with consent): the two things that make a feedback item offerable. */
export async function setFeedbackState(actor: Actor, cardId: string, attachmentId: string, input: { consent?: boolean; approve?: boolean }): Promise<MediaItemDTO> {
  const access = await knowledgeAccess(actor);
  if (!access.editor) throw new ForbiddenError("knowledge.readonly");
  await sheetCard(actor, cardId, access.spaceId);
  return serial(`state:${attachmentId}`, async () => {
  const row = await db.cardAttachment.findFirst({ where: { id: attachmentId, cardId, role: "FEEDBACK", file: { purpose: "KNOWLEDGE", deletedAt: null } }, select: { id: true, fileId: true, role: true, caption: true, position: true, meta: true } });
  if (!row) throw new NotFoundError("knowledge.media.not_found");
  const meta: Partial<FeedbackMeta> = { kind: "image", consent: false, covered: true, ...asMeta(row.meta) };
  if (input.consent !== undefined) {
    meta.consent = input.consent;
    // withdrawing the consent withdraws the approval with it
    if (!input.consent) {
      delete meta.approvedById;
      delete meta.approvedAt;
    }
  }
  if (input.approve !== undefined) {
    if (!access.approver) throw new ForbiddenError("knowledge.approver_only");
    if (input.approve) {
      if (meta.consent !== true) throw new ValidationError([{ path: "approve", message: "knowledge.media.e.consent_first" }]);
      meta.approvedById = actor.userId;
      meta.approvedAt = new Date().toISOString();
    } else {
      delete meta.approvedById;
      delete meta.approvedAt;
    }
  }
  const saved = await db.cardAttachment.update({ where: { id: row.id }, data: { meta: meta as unknown as Prisma.InputJsonValue }, select: { id: true, fileId: true, role: true, caption: true, position: true, meta: true } });
  return toDto(saved, true);
  });
}

export async function removeMedia(actor: Actor, cardId: string, attachmentId: string): Promise<void> {
  const access = await knowledgeAccess(actor);
  if (!access.editor) throw new ForbiddenError("knowledge.readonly");
  await sheetCard(actor, cardId, access.spaceId);
  const row = await db.cardAttachment.findFirst({ where: { id: attachmentId, cardId, file: { purpose: "KNOWLEDGE" } }, select: { id: true, fileId: true, role: true } });
  if (!row) throw new NotFoundError("knowledge.media.not_found");
  await serial(`${cardId}:${row.role}`, () =>
    db.$transaction(async (tx) => {
      await tx.cardAttachment.delete({ where: { id: row.id } });
      await tx.storedFile.update({ where: { id: row.fileId }, data: { deletedAt: new Date() } });
      // deleting the cover moves it to the next photo (or leaves none when it was the last one)
      const card = await tx.card.findUnique({ where: { id: cardId }, select: { coverFileId: true } });
      if (card?.coverFileId === row.fileId) {
        const rest = await tx.cardAttachment.findMany({
          where: { cardId, role: { not: "FEEDBACK" }, file: { purpose: "KNOWLEDGE", deletedAt: null } },
          orderBy: [{ position: "asc" }, { createdAt: "asc" }, { id: "asc" }],
          select: { fileId: true },
        });
        await tx.card.update({ where: { id: cardId }, data: { coverFileId: nextCoverFileId(rest, row.fileId, card.coverFileId) } });
      }
    }),
  );
}

/** «خليها غلاف»: an editor picks which GALLERY photo stands for the sheet. */
export async function setSheetCover(actor: Actor, cardId: string, attachmentId: string): Promise<{ coverAttachmentId: string }> {
  const access = await knowledgeAccess(actor);
  if (!access.editor) throw new ForbiddenError("knowledge.readonly");
  await sheetCard(actor, cardId, access.spaceId);
  const row = await db.cardAttachment.findFirst({ where: { id: attachmentId, cardId, role: { not: "FEEDBACK" }, file: { purpose: "KNOWLEDGE", deletedAt: null } }, select: { id: true, fileId: true } });
  if (!row) throw new NotFoundError("knowledge.media.not_found");
  await db.card.update({ where: { id: cardId }, data: { coverFileId: row.fileId } });
  return { coverAttachmentId: row.id };
}

/** The new order of the photos: exactly the sheet's GALLERY photos, each once (the same rule as the cards' gallery). */
export async function reorderGallery(actor: Actor, cardId: string, ids: string[]): Promise<void> {
  const access = await knowledgeAccess(actor);
  if (!access.editor) throw new ForbiddenError("knowledge.readonly");
  await sheetCard(actor, cardId, access.spaceId);
  await serial(`${cardId}:GALLERY`, async () => {
    const current = await db.cardAttachment.findMany({ where: { cardId, role: { not: "FEEDBACK" }, file: { purpose: "KNOWLEDGE", deletedAt: null } }, select: { id: true } });
    const same = ids.length === current.length && new Set(ids).size === ids.length && ids.every((id) => current.some((c) => c.id === id));
    if (!same) throw new ValidationError([{ path: "ids", message: "knowledge.media.e.order" }]);
    await db.$transaction(ids.map((id, position) => db.cardAttachment.update({ where: { id }, data: { position } })));
  });
}

/**
 * «ابعتيها بالمحادثة»: a picture of the sheet goes into a conversation as a COPY — a chat attachment of its own (a chat's files belong to their
 * conversation: a purge removes them, and the sheet's picture is untouched). Only a picture this person may read (an unapproved feedback item is not),
 * through the ordinary send path (may post there, the send limiter).
 */
export async function sendMediaToChat(actor: Actor, ctx: OrgAccessContext, cardId: string, attachmentId: string, conversationId: string): Promise<MessageDto> {
  const row = await db.cardAttachment.findFirst({ where: { id: attachmentId, cardId, file: { orgId: actor.orgId, purpose: "KNOWLEDGE", deletedAt: null } }, select: { fileId: true, file: { select: { name: true } } } });
  if (!row || !(await mayReadKnowledgeFile(actor, row.fileId))) throw new NotFoundError("knowledge.media.not_found");
  const opened = await openStored(actor.orgId, row.fileId);
  const chunks: Uint8Array[] = [];
  const reader = (await opened.stream(null)).getReader();
  let total = 0;
  for (;;) {
    const part = await reader.read();
    if (part.done) break;
    total += part.value.length;
    if (total > MEDIA_MAX_BYTES) throw new ValidationError([{ path: "file", message: "files.too_large" }]);
    chunks.push(part.value);
  }
  const bytes = new Uint8Array(total);
  let at = 0;
  for (const c of chunks) {
    bytes.set(c, at);
    at += c.length;
  }
  const copy = await createChatUpload({ actor, name: row.file.name, bytes, declaredKind: "IMAGE" });
  return sendMessage(ctx, conversationId, { body: "", attachmentIds: [copy.id] });
}

/**
 * The rule of `assertMayReadFile` for a KNOWLEDGE file: it is read by whoever may read the sheet it belongs to; a FEEDBACK item only once it is approved with
 * consent (the editors always). Anything else is «not found» — a file id says nothing.
 */
export async function mayReadKnowledgeFile(actor: Actor, fileId: string): Promise<boolean> {
  const link = await db.cardAttachment.findFirst({ where: { fileId, file: { orgId: actor.orgId, purpose: "KNOWLEDGE", deletedAt: null } }, select: { cardId: true, role: true, meta: true } });
  if (!link) return false;
  try {
    await readSheet(actor, link.cardId);
    const access = await knowledgeAccess(actor);
    return link.role !== "FEEDBACK" || access.editor || isApproved(asMeta(link.meta));
  } catch {
    return false;
  }
}
