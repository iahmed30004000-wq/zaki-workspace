/**
 * «الموسيقى» and «الصور المتحركة» — `GET /api/chat/conversations/[id]/media?kind=GIF|MUSIC|VOICE` and the `parts` of `?counts=1`.
 *
 * They are filters of the rows the route already lists, by what the file IS: a GIF is a picture whose sniffed type is a GIF, a recorded voice note is a sound
 * uploaded as one (purpose VOICE), every other sound is music. So they must keep every rule of the route:
 *  - the same reading rule (404 for what is not mine, a guest has topics only);
 *  - NEVER the file of a deleted message (the owner too), a system line, an unclaimed upload, a file the library deleted, another conversation's;
 *  - the old answers are untouched: `counts` keeps its five numbers exactly, `AUDIO` and `IMAGE` still list everything.
 */
import { describe, expect, it } from "vitest";
import * as mediaRoute from "@/app/api/chat/conversations/[id]/media/route";
import { call, db, loginAs, makeTeam, makeUser, makeWorkspace, uid } from "./helpers";

const SECRET = "اغنيةسريةجدا";
let at = Date.parse("2026-11-30T10:00:00.000Z");
const nextAt = () => new Date((at += 60_000));

type Sort = "PNG" | "GIF" | "SONG" | "VOICE" | "VIDEO";
const SHAPE: Record<Sort, { kind: "IMAGE" | "AUDIO" | "VIDEO"; mime: string; purpose: string; message: "TEXT" | "VOICE" }> = {
  PNG: { kind: "IMAGE", mime: "image/png", purpose: "CHAT", message: "TEXT" },
  GIF: { kind: "IMAGE", mime: "image/gif", purpose: "CHAT", message: "TEXT" },
  SONG: { kind: "AUDIO", mime: "audio/mpeg", purpose: "CHAT", message: "TEXT" },
  VOICE: { kind: "AUDIO", mime: "audio/ogg", purpose: "VOICE", message: "VOICE" },
  VIDEO: { kind: "VIDEO", mime: "video/mp4", purpose: "CHAT", message: "TEXT" },
};

async function world() {
  const t = await makeTeam();
  const orgId = t.org.id;
  const bee = await makeUser({ orgId, role: "MEMBER", name: "Bee" });
  const outsider = await makeUser({ orgId, role: "MEMBER", name: "Outsider" });
  const space = await makeWorkspace(orgId, [{ userId: t.member.id }, { userId: bee.id }, { userId: t.guest.id }], "Sounds");
  const topic = (title: string, extra: Record<string, unknown> = {}) => db.conversation.create({ data: { orgId, kind: "TOPIC", spaceId: space.id, title, ...extra } });
  /** a message carrying one stored file of that sort */
  const send = async (conversationId: string, authorId: string, sort: Sort, name: string, extra: { messageExtra?: Record<string, unknown>; fileExtra?: Record<string, unknown>; claimed?: boolean } = {}) => {
    const shape = SHAPE[sort];
    const file = await db.storedFile.create({
      data: { orgId, uploaderId: authorId, familyId: `f_${uid()}`, name, mimeType: shape.mime, size: 4321, path: `p_${uid()}`, purpose: shape.purpose, ...(extra.fileExtra ?? {}) },
    });
    const message = extra.claimed === false ? null : await db.chatMessage.create({ data: { orgId, conversationId, authorId, body: "", createdAt: nextAt(), kind: shape.message, ...(extra.messageExtra ?? {}) } });
    const attachment = await db.messageAttachment.create({ data: { messageId: message?.id ?? null, fileId: file.id, kind: shape.kind, name } });
    return { message, attachment, file };
  };
  return { t, bee, outsider, space, topic, send, orgId };
}
type World = Awaited<ReturnType<typeof world>>;
let cached: Promise<World> | null = null;
const getWorld = () => (cached ??= world());

const get = async (userId: string, id: string, query: string) => {
  await loginAs(userId);
  const res = await call(mediaRoute.GET, { url: `http://localhost/api/chat/conversations/${id}/media${query}`, params: { id } });
  return {
    status: res.status,
    ids: ((res.json?.["items"] ?? []) as { attachment: { id: string } }[]).map((i) => i.attachment.id),
    next: (res.json?.["next"] ?? null) as string | null,
    counts: (res.json?.["counts"] ?? null) as Record<string, number> | null,
    parts: (res.json?.["parts"] ?? null) as Record<string, number> | null,
    text: res.text,
  };
};

describe("«الصور المتحركة» and «الموسيقى» of a conversation", () => {
  it("GIF is the pictures that are GIFs; MUSIC is every sound that is not a recorded voice note; VOICE is the voice notes — newest first", async () => {
    const w = await getWorld();
    const conv = await w.topic("Kinds");
    const png = await w.send(conv.id, w.bee.id, "PNG", "a.png");
    const gif1 = await w.send(conv.id, w.bee.id, "GIF", "one.gif");
    const song1 = await w.send(conv.id, w.bee.id, "SONG", "one.mp3");
    const voice = await w.send(conv.id, w.bee.id, "VOICE", "note.ogg");
    const video = await w.send(conv.id, w.bee.id, "VIDEO", "clip.mp4");
    const gif2 = await w.send(conv.id, w.t.member.id, "GIF", "two.gif");
    const song2 = await w.send(conv.id, w.t.member.id, "SONG", "two.mp3");
    const list = async (kind: string) => (await get(w.t.member.id, conv.id, `?kind=${kind}`)).ids;
    expect(await list("GIF")).toEqual([gif2.attachment.id, gif1.attachment.id]);
    expect(await list("MUSIC")).toEqual([song2.attachment.id, song1.attachment.id]);
    expect(await list("VOICE")).toEqual([voice.attachment.id]);
    // the old lists are untouched: every picture, every sound, and what the viewer steps through
    expect(await list("IMAGE")).toEqual([gif2.attachment.id, gif1.attachment.id, png.attachment.id]);
    expect(await list("AUDIO")).toEqual([song2.attachment.id, voice.attachment.id, song1.attachment.id]);
    expect(await list("MEDIA")).toEqual([gif2.attachment.id, video.attachment.id, gif1.attachment.id, png.attachment.id]);
  });

  it("counts: the five numbers exactly as before, and `parts` says how many of them are GIFs and music", async () => {
    const w = await getWorld();
    const conv = await w.topic("Counts");
    await w.send(conv.id, w.bee.id, "PNG", "a.png");
    await w.send(conv.id, w.bee.id, "GIF", "a.gif");
    await w.send(conv.id, w.bee.id, "GIF", "b.gif");
    await w.send(conv.id, w.bee.id, "SONG", "a.mp3");
    await w.send(conv.id, w.bee.id, "VOICE", "a.ogg");
    await w.send(conv.id, w.bee.id, "VOICE", "b.ogg");
    const r = await get(w.t.member.id, conv.id, "?counts=1");
    expect(r.status).toBe(200);
    expect(r.counts).toEqual({ IMAGE: 3, VIDEO: 0, FILE: 0, AUDIO: 3, LINK: 0 });
    expect(r.parts).toEqual({ GIF: 2, MUSIC: 1 });
    // a conversation with neither says zero, never leaves the key out
    const empty = await w.topic("Empty");
    expect((await get(w.t.member.id, empty.id, "?counts=1")).parts).toEqual({ GIF: 0, MUSIC: 0 });
  });

  it("NEVER the GIF or the song of a deleted message (the owner too), a system line, an unclaimed upload, a file the library deleted, or another conversation's", async () => {
    const w = await getWorld();
    const conv = await w.topic("Deleted");
    const elsewhere = await w.topic("Elsewhere");
    const keptGif = await w.send(conv.id, w.bee.id, "GIF", "kept.gif");
    const keptSong = await w.send(conv.id, w.bee.id, "SONG", "kept.mp3");
    for (const sort of ["GIF", "SONG"] as const) {
      const ext = sort === "GIF" ? "gif" : "mp3";
      await w.send(conv.id, w.bee.id, sort, `${SECRET}-gone.${ext}`, { messageExtra: { deletedAt: new Date(), deletedById: w.bee.id } });
      await w.send(conv.id, w.bee.id, sort, `${SECRET}-sys.${ext}`, { messageExtra: { kind: "SYSTEM" } });
      await w.send(conv.id, w.bee.id, sort, `${SECRET}-unclaimed.${ext}`, { claimed: false });
      await w.send(conv.id, w.bee.id, sort, `${SECRET}-binned.${ext}`, { fileExtra: { deletedAt: new Date() } });
      await w.send(elsewhere.id, w.bee.id, sort, `${SECRET}-elsewhere.${ext}`);
    }
    for (const who of [w.t.member.id, w.t.owner.id, w.bee.id]) {
      const gifs = await get(who, conv.id, "?kind=GIF");
      const music = await get(who, conv.id, "?kind=MUSIC");
      expect(gifs.ids).toEqual([keptGif.attachment.id]);
      expect(music.ids).toEqual([keptSong.attachment.id]);
      expect(gifs.text + music.text).not.toContain(SECRET);
      expect((await get(who, conv.id, "?counts=1")).parts).toEqual({ GIF: 1, MUSIC: 1 });
    }
  });

  it("pages: `before` is the last id of the page before, nothing twice, the end has no cursor", async () => {
    const w = await getWorld();
    const conv = await w.topic("Pages");
    const made: string[] = [];
    for (let i = 0; i < 5; i++) made.push((await w.send(conv.id, w.bee.id, "SONG", `s${i}.mp3`)).attachment.id);
    await w.send(conv.id, w.bee.id, "VOICE", "between.ogg");
    const first = await get(w.t.member.id, conv.id, "?kind=MUSIC&limit=2");
    expect(first.ids).toEqual([made[4], made[3]]);
    const second = await get(w.t.member.id, conv.id, `?kind=MUSIC&limit=2&before=${first.next}`);
    expect(second.ids).toEqual([made[2], made[1]]);
    const third = await get(w.t.member.id, conv.id, `?kind=MUSIC&limit=2&before=${second.next}`);
    expect(third.ids).toEqual([made[0]]);
    expect(third.next).toBeNull();
  });

  it("the reading rule is the route's own: a stranger and a restricted topic are 404, a guest reads the topics of his space, a silent reader leaves no trace", async () => {
    const w = await getWorld();
    const open = await w.topic("Open");
    const closed = await w.topic("Closed", { restricted: true, members: { create: [{ userId: w.bee.id }] } });
    const gif = await w.send(open.id, w.bee.id, "GIF", "open.gif");
    const hidden = await w.send(closed.id, w.bee.id, "SONG", `${SECRET}-closed.mp3`);
    // not in the space at all
    for (const query of ["?kind=GIF", "?kind=MUSIC", "?kind=VOICE", "?counts=1"]) expect((await get(w.outsider.id, open.id, query)).status).toBe(404);
    // in the space, not in the restricted topic
    const refused = await get(w.t.member.id, closed.id, "?kind=MUSIC");
    expect(refused.status).toBe(404);
    expect(refused.text).not.toContain(SECRET);
    // a guest of the space reads its open topic
    expect((await get(w.t.guest.id, open.id, "?kind=GIF")).ids).toEqual([gif.attachment.id]);
    // the owner's silent eye lists the restricted topic and writes nothing
    const readsBefore = await db.conversationMember.count({ where: { conversationId: closed.id } });
    const eye = await get(w.t.owner.id, closed.id, "?kind=MUSIC");
    expect(eye.ids).toEqual([hidden.attachment.id]);
    expect(await db.conversationMember.count({ where: { conversationId: closed.id } })).toBe(readsBefore);
  });

  it("a kind the route does not know is refused, as before", async () => {
    const w = await getWorld();
    const conv = await w.topic("Bad");
    expect((await get(w.t.member.id, conv.id, "?kind=SONGS")).status).toBe(422);
  });
});
