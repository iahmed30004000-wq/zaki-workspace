import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import type { Prisma } from "@prisma/client";
import * as mediaRoute from "@/app/api/knowledge/[id]/media/route";
import * as oneRoute from "@/app/api/knowledge/[id]/media/[attId]/route";
import * as orderRoute from "@/app/api/knowledge/[id]/media/order/route";
import * as listRoute from "@/app/api/knowledge/route";
import * as settingsRoute from "@/app/api/knowledge/settings/route";
import * as thumbRoute from "@/app/api/files/[id]/thumb/route";
import { withFeature } from "@/lib/features";
import { call, db, loginAs, makeTeam, makeUser, makeWorkspace } from "./helpers";

/**
 * Q1.4: the cover of a product sheet and the owner's display defaults. Against a real PostgreSQL.
 *
 * Pins: the first GALLERY photo becomes the cover by itself (a card that has none), a second photo does not take it, the editor can pick another («خليها غلاف»), deleting the
 * cover moves it to the next photo (none left → none), a feedback picture is never the cover, the photos are reordered by an exact list of ids, the list serves the cover to
 * readers, the backfill sets the cover of old sheets and never touches one that is set, the owner's default look is stored per place and only for modes of that place, and a
 * resized copy is served by the same door as the original.
 */
// a real 8x8 PNG (the thumbnail door decodes it)
const PNG = Uint8Array.from(await (await import("sharp")).default({ create: { width: 8, height: 8, channels: 3, background: "#cc3333" } }).png().toBuffer());

async function world() {
  const team = await makeTeam();
  const agent = await makeUser({ orgId: team.org.id, role: "MEMBER", name: "Agent" });
  const space = await makeWorkspace(team.org.id, [{ userId: team.admin.id }, { userId: agent.id }], "المعرفة");
  const org = await db.organization.findUniqueOrThrow({ where: { id: team.org.id }, select: { settings: true } });
  const settings = { ...((org.settings as Record<string, unknown>) ?? {}), knowledgeSpaceId: space.id, knowledgeEditorIds: [], knowledgeApproverIds: [] };
  await db.organization.update({ where: { id: team.org.id }, data: { settings: withFeature(settings, "knowledgeCards", true) as Prisma.InputJsonValue } });
  const sheet = await db.card.create({ data: { orgId: team.org.id, workspaceId: space.id, createdById: team.owner.id, kind: "PRODUCT", title: "حراك", status: "APPROVED", approvedVersion: 1, data: { tagline: "زيت", badges: [], sections: [], faq: [] } as Prisma.InputJsonValue } });
  return { ...team, agent, space, sheet };
}
type World = Awaited<ReturnType<typeof world>>;

async function post(w: World, fields: Record<string, string>, name = "p.png") {
  const form = new FormData();
  for (const [k, v] of Object.entries(fields)) form.set(k, v);
  form.set("file", new File([PNG as BlobPart], name, { type: "image/png" }));
  const res = await (mediaRoute.POST as unknown as (r: Request, c: { params: { id: string } }) => Promise<Response>)(new Request(`http://localhost/api/knowledge/${w.sheet.id}/media`, { method: "POST", body: form }), { params: { id: w.sheet.id } });
  const json = (await res.json().catch(() => null)) as { item?: { id: string; fileId: string; isCover?: boolean } } | null;
  return { status: res.status, item: json?.item };
}
const photo = async (w: World) => {
  const r = await post(w, { role: "GALLERY" });
  expect(r.status).toBe(201);
  return r.item!;
};
const coverOf = async (w: World) => (await db.card.findUniqueOrThrow({ where: { id: w.sheet.id }, select: { coverFileId: true } })).coverFileId;
const del = (w: World, attId: string) => call(oneRoute.DELETE, { method: "DELETE", params: { id: w.sheet.id, attId } });
const patch = (w: World, attId: string, body: unknown) => call(oneRoute.PATCH, { method: "PATCH", params: { id: w.sheet.id, attId }, body });
const media = (w: World) => call(mediaRoute.GET, { url: `http://localhost/api/knowledge/${w.sheet.id}/media`, params: { id: w.sheet.id } });

describe("the cover is set by the first photo", () => {
  it("the first GALLERY photo becomes the cover; the second does not take it", async () => {
    const w = await world();
    await loginAs(w.admin.id);
    expect(await coverOf(w)).toBeNull();
    const first = await photo(w);
    expect(first.isCover).toBe(true);
    expect(await coverOf(w)).toBe(first.fileId);
    const second = await photo(w);
    expect(second.isCover).toBe(false);
    expect(await coverOf(w)).toBe(first.fileId);
  });

  it("a feedback picture is never the cover", async () => {
    const w = await world();
    await loginAs(w.admin.id);
    const fb = await post(w, { role: "FEEDBACK", covered: "1" });
    expect(fb.status).toBe(201);
    expect(await coverOf(w)).toBeNull();
    // and it cannot be chosen as one afterwards
    expect((await patch(w, fb.item!.id, { cover: true })).status).toBe(404);
    expect(await coverOf(w)).toBeNull();
  });

  it("the list tells which photo is the cover, and readers get the cover id", async () => {
    const w = await world();
    await loginAs(w.admin.id);
    const a = await photo(w);
    await photo(w);
    const listed = (await media(w)).json as { coverAttachmentId: string; gallery: Array<{ id: string; isCover: boolean }> };
    expect(listed.coverAttachmentId).toBe(a.id);
    expect(listed.gallery.filter((g) => g.isCover).map((g) => g.id)).toEqual([a.id]);
    await loginAs(w.agent.id);
    const sheets = await call(listRoute.GET, { url: "http://localhost/api/knowledge" });
    expect(sheets.status).toBe(200);
    const row = (sheets.json as { sheets: Array<{ id: string; coverFileId: string | null }> }).sheets.find((s) => s.id === w.sheet.id);
    expect(row?.coverFileId).toBe(a.fileId);
  });
});

describe("«خليها غلاف», deleting the cover, reordering", () => {
  it("an editor picks another photo as the cover; a plain agent cannot", async () => {
    const w = await world();
    await loginAs(w.admin.id);
    const a = await photo(w);
    const b = await photo(w);
    expect((await patch(w, b.id, { cover: true })).status).toBe(200);
    expect(await coverOf(w)).toBe(b.fileId);
    await loginAs(w.agent.id);
    expect((await patch(w, a.id, { cover: true })).status).toBe(403);
    expect(await coverOf(w)).toBe(b.fileId);
  });

  it("deleting the cover moves it to the next photo; deleting another photo leaves it; deleting the last leaves none", async () => {
    const w = await world();
    await loginAs(w.admin.id);
    const a = await photo(w);
    const b = await photo(w);
    const c = await photo(w);
    expect((await del(w, b.id)).status).toBe(200);
    expect(await coverOf(w)).toBe(a.fileId);
    expect((await del(w, a.id)).status).toBe(200);
    expect(await coverOf(w)).toBe(c.fileId);
    expect((await del(w, c.id)).status).toBe(200);
    expect(await coverOf(w)).toBeNull();
  });

  it("reordering takes exactly the photos, each once; the cover does not follow the order", async () => {
    const w = await world();
    await loginAs(w.admin.id);
    const a = await photo(w);
    const b = await photo(w);
    const c = await photo(w);
    const put = (ids: string[]) => call(orderRoute.PUT, { method: "PUT", params: { id: w.sheet.id }, body: { ids } });
    expect((await put([c.id, a.id])).status).toBe(422);
    expect((await put([c.id, a.id, a.id])).status).toBe(422);
    expect((await put([c.id, b.id, a.id])).status).toBe(200);
    const listed = (await media(w)).json as { gallery: Array<{ id: string }> };
    expect(listed.gallery.map((g) => g.id)).toEqual([c.id, b.id, a.id]);
    expect(await coverOf(w)).toBe(a.fileId);
    await loginAs(w.agent.id);
    expect((await put([a.id, b.id, c.id])).status).toBe(403);
  });
});

describe("the backfill", () => {
  const sql = readFileSync(new URL("../../prisma/migrations/20261206100000_product_cover_backfill/migration.sql", import.meta.url), "utf8");
  const run = () => db.$executeRawUnsafe(sql);

  it("gives an old sheet with photos and no cover its first photo, once, and never changes a cover that is set", async () => {
    const w = await world();
    const file = (n: number) => db.storedFile.create({ data: { orgId: w.org.id, uploaderId: w.admin.id, familyId: `bf${n}${w.sheet.id}`, name: `p${n}.png`, path: `p/${w.sheet.id}/${n}`, mimeType: "image/png", size: 10, purpose: "KNOWLEDGE" } });
    const f0 = await file(0);
    const f1 = await file(1);
    const fb = await file(2);
    await db.cardAttachment.create({ data: { cardId: w.sheet.id, fileId: fb.id, position: 0, addedById: w.admin.id, role: "FEEDBACK" } });
    await db.cardAttachment.create({ data: { cardId: w.sheet.id, fileId: f1.id, position: 1, addedById: w.admin.id, role: "GALLERY" } });
    await db.cardAttachment.create({ data: { cardId: w.sheet.id, fileId: f0.id, position: 0, addedById: w.admin.id, role: "GALLERY" } });
    // another sheet that already has its cover, and one with only feedback
    const kept = await db.card.create({ data: { orgId: w.org.id, workspaceId: w.space.id, createdById: w.owner.id, kind: "PRODUCT", title: "كرت", coverFileId: f1.id, data: {} as Prisma.InputJsonValue } });
    await db.cardAttachment.create({ data: { cardId: kept.id, fileId: f0.id, position: 0, addedById: w.admin.id, role: "GALLERY" } }).catch(() => undefined);
    const onlyFb = await db.card.create({ data: { orgId: w.org.id, workspaceId: w.space.id, createdById: w.owner.id, kind: "PRODUCT", title: "رأي بس", data: {} as Prisma.InputJsonValue } });
    const fb2 = await file(3);
    await db.cardAttachment.create({ data: { cardId: onlyFb.id, fileId: fb2.id, position: 0, addedById: w.admin.id, role: "FEEDBACK" } });

    await run();
    expect(await coverOf(w)).toBe(f0.id);
    expect((await db.card.findUniqueOrThrow({ where: { id: kept.id } })).coverFileId).toBe(f1.id);
    expect((await db.card.findUniqueOrThrow({ where: { id: onlyFb.id } })).coverFileId).toBeNull();
    // idempotent
    await run();
    expect(await coverOf(w)).toBe(f0.id);
  });
});

describe("the owner's default look", () => {
  const put = (body: unknown) => call(settingsRoute.PUT, { method: "PUT", body });

  it("is stored per place, only for a mode of that place; null goes back to the built-in one; the readers get it with the list", async () => {
    const w = await world();
    await loginAs(w.owner.id);
    expect((await put({ display: { products: "list", photos: "grid", feedback: "masonry" } })).status).toBe(200);
    const got = await call(settingsRoute.GET, { url: "http://localhost/api/knowledge/settings" });
    expect((got.json as { display: unknown }).display).toEqual({ products: "list", photos: "grid", feedback: "masonry" });
    // a mode of another place is refused
    expect((await put({ display: { products: "story" } })).status).toBe(422);
    expect((await put({ display: { photos: "flow", feedback: null } })).status).toBe(200);
    expect(((await call(settingsRoute.GET, { url: "http://localhost/api/knowledge/settings" })).json as { display: unknown }).display).toEqual({ products: "list", photos: "flow" });
    await loginAs(w.agent.id);
    const sheets = await call(listRoute.GET, { url: "http://localhost/api/knowledge" });
    expect((sheets.json as { display: unknown }).display).toEqual({ products: "list", photos: "flow" });
    // a person who is not the owner cannot change it
    expect((await put({ display: { products: "grid" } })).status).toBe(403);
  });
});

describe("the resized copy", () => {
  it("is served by the same door as the original: a reader gets a WebP, an outsider gets nothing", async () => {
    const w = await world();
    const outsider = await makeUser({ orgId: w.org.id, role: "MEMBER", name: "Outsider" });
    await loginAs(w.admin.id);
    const item = await photo(w);
    const get = (id: string, q = "") => call(thumbRoute.GET, { method: "GET", url: `http://localhost/api/files/${id}/thumb${q}`, params: { id } });
    await loginAs(w.agent.id);
    const ok = await get(item.fileId, "?w=160");
    expect(ok.status).toBe(200);
    expect(ok.headers.get("content-type")).toBe("image/webp");
    await loginAs(outsider.id);
    expect((await get(item.fileId, "?w=160")).status).toBe(404);
  });
});
