import { afterAll, describe, expect, it } from "vitest";
import * as meRoute from "@/app/api/me/route";
import { call, db, loginAs, makeTeam } from "./helpers";

/**
 * J1: `PATCH /api/me` can REMOVE a job title.
 *
 * Before, an empty title was read as «unchanged», so a person could never take their own title off:
 * only somebody above them could, from People. The site and the phone already send an empty string
 * when the field is emptied, so the rule is decided here, on the server:
 *   absent        → the title stays as it is
 *   "" or spaces  → the title is removed (NULL in the database)
 *   a real title  → saved, trimmed, 2 to 60 characters
 */
const patch = (body: Record<string, unknown>) => call(meRoute.PATCH, { method: "PATCH", body });
const titleOf = async (id: string) => (await db.user.findUniqueOrThrow({ where: { id }, select: { jobTitle: true } })).jobTitle;

describe("PATCH /api/me — my own job title", () => {
  afterAll(async () => {
    await db.$disconnect();
  });

  it("an empty title removes it, and GET /api/me then says null", async () => {
    const t = await makeTeam();
    await db.user.update({ where: { id: t.member.id }, data: { jobTitle: "مدير مشاريع" } });
    await loginAs(t.member.id);

    const res = await patch({ name: "Member", jobTitle: "", bio: null });
    expect(res.status).toBe(200);
    expect(await titleOf(t.member.id)).toBeNull();

    const me = (await call(meRoute.GET)).json as { user: { jobTitle: string | null } };
    expect(me.user.jobTitle).toBeNull();
  });

  it("a title of spaces only removes it too (never stored as spaces)", async () => {
    const t = await makeTeam();
    await db.user.update({ where: { id: t.member.id }, data: { jobTitle: "محاسب" } });
    await loginAs(t.member.id);

    expect((await patch({ jobTitle: "   " })).status).toBe(200);
    expect(await titleOf(t.member.id)).toBeNull();
  });

  it("an absent title stays as it is (a save that carries only a name, only a bio, or nothing)", async () => {
    const t = await makeTeam();
    await db.user.update({ where: { id: t.member.id }, data: { jobTitle: "مصمّم" } });
    await loginAs(t.member.id);

    expect((await patch({ name: "اسم جديد" })).status).toBe(200);
    expect((await patch({ bio: "نبذة" })).status).toBe(200);
    expect((await patch({})).status).toBe(200);
    expect(await titleOf(t.member.id)).toBe("مصمّم");
  });

  it("a real title is still saved, trimmed, and can be removed afterwards", async () => {
    const t = await makeTeam();
    await loginAs(t.member.id);

    expect((await patch({ jobTitle: "  مدير مبيعات  " })).status).toBe(200);
    expect(await titleOf(t.member.id)).toBe("مدير مبيعات");

    expect((await patch({ jobTitle: "" })).status).toBe(200);
    expect(await titleOf(t.member.id)).toBeNull();
  });

  it("the length rule is unchanged: one character or 61 is refused with its key, and nothing is written", async () => {
    const t = await makeTeam();
    await db.user.update({ where: { id: t.member.id }, data: { jobTitle: "مهندس" } });
    await loginAs(t.member.id);

    const short = await patch({ jobTitle: "م" });
    expect(short.status).toBe(422);
    expect(JSON.stringify(short.json)).toContain("jobTitle.min2");

    const long = await patch({ jobTitle: "م".repeat(61) });
    expect(long.status).toBe(422);
    expect(JSON.stringify(long.json)).toContain("jobTitle.max60");

    expect(await titleOf(t.member.id)).toBe("مهندس");
  });

  it("removing my title touches nobody else's", async () => {
    const t = await makeTeam();
    await db.user.update({ where: { id: t.admin.id }, data: { jobTitle: "مدير" } });
    await db.user.update({ where: { id: t.member.id }, data: { jobTitle: "موظف" } });
    await loginAs(t.member.id);

    expect((await patch({ jobTitle: "" })).status).toBe(200);
    expect(await titleOf(t.member.id)).toBeNull();
    expect(await titleOf(t.admin.id)).toBe("مدير");
  });
});
