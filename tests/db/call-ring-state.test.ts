import { afterAll, beforeAll, beforeEach, describe, expect, it } from "vitest";
import * as convCallRoute from "@/app/api/chat/conversations/[id]/call/route";
import * as detailRoute from "@/app/api/calls/[id]/route";
import * as ringingRoute from "@/app/api/calls/[id]/ringing/route";
import * as declineRoute from "@/app/api/calls/[id]/decline/route";
import * as tokenRoute from "@/app/api/calls/[id]/token/route";
import * as deviceRingingRoute from "@/app/api/device/call-ringing/route";
import * as devicesRoute from "@/app/api/me/app-devices/route";
import * as timingsRoute from "@/app/api/integrations/call-timings/route";
import * as subscribeRoute from "@/app/api/push/subscribe/route";
import * as dmRoute from "@/app/api/chat/dm/route";
import { setCallsFetchForTests } from "@/server/calls/livekit";
import { setPushSenderForTests } from "@/server/calls/push";
import { call, db, loginAs, makeTeam, makeWorkspace } from "./helpers";

const saved: Record<string, string | undefined> = {};
beforeAll(() => {
  for (const k of ["LIVEKIT_URL", "LIVEKIT_API_KEY", "LIVEKIT_API_SECRET"]) saved[k] = process.env[k];
});
afterAll(() => {
  for (const [k, v] of Object.entries(saved)) {
    if (v === undefined) delete process.env[k];
    else process.env[k] = v;
  }
  setCallsFetchForTests(null);
  setPushSenderForTests(null);
});
beforeEach(() => {
  process.env["LIVEKIT_URL"] = "wss://calls.test.local";
  process.env["LIVEKIT_API_KEY"] = "test-key";
  process.env["LIVEKIT_API_SECRET"] = "test-calls-secret-0123456789abcdef0123456789";
  setCallsFetchForTests(async (input) => (String(input).endsWith("/ListParticipants") ? new Response("{}", { status: 404 }) : Response.json({})));
  setPushSenderForTests(async () => ({ statusCode: 201 }));
});

async function world() {
  const t = await makeTeam();
  const ws = await makeWorkspace(t.org.id, [{ userId: t.member.id }, { userId: t.admin.id, role: "ADMIN" }]);
  return { ...t, ws };
}

/** A person with a browser that agreed to be rung (so a ring can reach somebody). */
async function reachable(userId: string) {
  await loginAs(userId);
  await call(subscribeRoute.POST, { body: { endpoint: `https://push.test.local/${userId}`, keys: { p256dh: "BPkey", auth: "authkey" } } });
}

/** The member calls the admin; returns the call's id. */
async function ring(t: Awaited<ReturnType<typeof world>>) {
  await loginAs(t.member.id);
  const dm = (await call(dmRoute.POST, { body: { userId: t.admin.id } })).json?.["id"] as string;
  const id = (await call(convCallRoute.POST, { params: { id: dm }, body: {} })).json?.["id"] as string;
  return { dm, id };
}

async function ringOf(userId: string, id: string): Promise<string | null> {
  await loginAs(userId);
  const res = await call(detailRoute.GET, { params: { id } });
  expect(res.status).toBe(200);
  return (res.json?.["call"] ?? res.json)?.["ring" as never] ?? null;
}

describe("what the caller sees under the name", () => {
  it("«عم يتصل…» until a device of the other person says it rings, then «عم يرن…»; the other person is told nothing of it", async () => {
    const t = await world();
    await reachable(t.admin.id);
    const { id } = await ring(t);
    expect(await ringOf(t.member.id, id)).toBe("calling");
    await loginAs(t.admin.id);
    expect((await call(ringingRoute.POST, { params: { id } })).status).toBe(200);
    expect(await ringOf(t.member.id, id)).toBe("ringing");
    expect(await ringOf(t.admin.id, id)).toBeNull();
    // saying it twice changes nothing
    await loginAs(t.admin.id);
    expect((await call(ringingRoute.POST, { params: { id } })).status).toBe(200);
    expect(await ringOf(t.member.id, id)).toBe("ringing");
  });

  it("«مش متصل هلق» when no device of theirs could hear it, or none said it rang within the reach time", async () => {
    const t = await world();
    const none = await ring(t);
    expect(await ringOf(t.member.id, none.id)).toBe("offline");
    await db.call.update({ where: { id: none.id }, data: { endedAt: new Date() } });

    const t2 = await world();
    await reachable(t2.admin.id);
    const late = await ring(t2);
    expect(await ringOf(t2.member.id, late.id)).toBe("calling");
    await db.call.update({ where: { id: late.id }, data: { startedAt: new Date(Date.now() - 12_000) } });
    expect(await ringOf(t2.member.id, late.id)).toBe("offline");
    // a device that says it rings after all brings it back
    await loginAs(t2.admin.id);
    await call(ringingRoute.POST, { params: { id: late.id } });
    expect(await ringOf(t2.member.id, late.id)).toBe("ringing");
  });

  it("«مشغول» when they are in another call, and when they decline", async () => {
    const t = await world();
    await reachable(t.admin.id);
    const first = await ring(t);
    await loginAs(t.admin.id);
    await call(tokenRoute.POST, { method: "POST", params: { id: first.id } }); // the admin is in the first call
    // another person calls the admin
    const other = t.owner;
    await loginAs(other.id);
    const dm2 = (await call(dmRoute.POST, { body: { userId: t.admin.id } })).json?.["id"] as string;
    const second = (await call(convCallRoute.POST, { params: { id: dm2 }, body: {} })).json?.["id"] as string;
    expect(await ringOf(other.id, second)).toBe("busy");

    const t3 = await world();
    await reachable(t3.admin.id);
    const c = await ring(t3);
    await loginAs(t3.admin.id);
    await call(ringingRoute.POST, { params: { id: c.id } });
    await call(declineRoute.POST, { method: "POST", params: { id: c.id } });
    expect(await ringOf(t3.member.id, c.id)).toBe("busy");
  });

  it("«ما رد» when it rang and nobody answered in the company's own time; the ring time is the company's number", async () => {
    const t = await world();
    await reachable(t.admin.id);
    await loginAs(t.owner.id);
    expect((await call(timingsRoute.PUT, { method: "PUT", body: { ringSeconds: 15, reachSeconds: 8 } })).status).toBe(200);
    const { id } = await ring(t);
    await loginAs(t.admin.id);
    await call(ringingRoute.POST, { params: { id } });
    // 16 s: the default (35 s) would still ring, the company's 15 s (+5 s of slack) does not end it yet either
    await db.call.update({ where: { id }, data: { startedAt: new Date(Date.now() - 16_000) } });
    expect(await ringOf(t.member.id, id)).toBe("ringing");
    await db.call.update({ where: { id }, data: { startedAt: new Date(Date.now() - 21_000) } });
    expect(await ringOf(t.member.id, id)).toBe("noAnswer");
    const row = await db.call.findUniqueOrThrow({ where: { id }, select: { endedAt: true } });
    expect(row.endedAt).not.toBeNull();
  });

  it("the other person answering ends it: «answered», and the timer starts from there", async () => {
    const t = await world();
    await reachable(t.admin.id);
    const { id } = await ring(t);
    await loginAs(t.admin.id);
    await call(tokenRoute.POST, { method: "POST", params: { id } });
    expect(await ringOf(t.member.id, id)).toBe("answered");
  });
});

describe("the doors", () => {
  it("a paired phone says it rings with its own key, never a cookie; a wrong key is refused", async () => {
    const t = await world();
    await reachable(t.admin.id);
    const { id } = await ring(t);
    await loginAs(t.admin.id);
    const phone = (await call(devicesRoute.POST, { method: "POST", body: { name: "Pixel" } })).json as { id: string; token: string };
    expect((await call(deviceRingingRoute.POST, { body: { callId: id } })).status).toBe(401);
    expect((await call(deviceRingingRoute.POST, { body: { callId: id }, headers: { authorization: "Bearer zk_wrong" } })).status).toBe(401);
    expect((await call(deviceRingingRoute.POST, { body: { callId: id }, headers: { authorization: `Bearer ${phone.token}` } })).status).toBe(200);
    expect(await ringOf(t.member.id, id)).toBe("ringing");
  });

  it("a person who is not in the call cannot say it rings", async () => {
    const t = await world();
    const { id } = await ring(t);
    const stranger = await makeTeam();
    await loginAs(stranger.member.id);
    expect((await call(ringingRoute.POST, { params: { id } })).status).toBe(404);
  });

  it("the starter cannot say their own call rings, and an ended call takes nothing", async () => {
    const t = await world();
    await reachable(t.admin.id);
    const { id } = await ring(t);
    await loginAs(t.member.id);
    expect((await call(ringingRoute.POST, { params: { id } })).status).toBe(200);
    expect(await db.callPerson.count({ where: { callId: id, userId: t.member.id, ringingAt: { not: null } } })).toBe(0);
    await db.call.update({ where: { id }, data: { endedAt: new Date() } });
    await loginAs(t.admin.id);
    expect((await call(ringingRoute.POST, { params: { id } })).status).toBe(200);
    expect(await db.callPerson.count({ where: { callId: id, ringingAt: { not: null } } })).toBe(0);
  });

  it("a company with calls off, and a phone whose company has the app connection off, are refused", async () => {
    const t = await world();
    await reachable(t.admin.id);
    const { id } = await ring(t);
    await loginAs(t.admin.id);
    const phone = (await call(devicesRoute.POST, { method: "POST", body: { name: "Pixel" } })).json as { id: string; token: string };
    const off = (features: Record<string, boolean>) => db.organization.update({ where: { id: t.org.id }, data: { settings: { features } } });
    await off({ appConnection: false });
    const refused = await call(deviceRingingRoute.POST, { body: { callId: id }, headers: { authorization: `Bearer ${phone.token}` } });
    expect(refused.status).toBe(404);
    await off({ calls: false });
    expect((await call(ringingRoute.POST, { params: { id } })).status).toBe(404);
    expect(await db.callPerson.count({ where: { callId: id, ringingAt: { not: null } } })).toBe(0);
  });

  it("the timings: read and saved by whoever manages integrations, kept within bounds, audited; a member cannot", async () => {
    const t = await world();
    await loginAs(t.owner.id);
    const got = await call(timingsRoute.GET);
    expect(got.json).toMatchObject({ timings: { ringSeconds: 30, reachSeconds: 8 }, bounds: { ringSeconds: { min: 15, max: 120 } } });
    expect((await call(timingsRoute.PUT, { method: "PUT", body: { ringSeconds: 5, reachSeconds: 8 } })).status).toBe(422);
    expect((await call(timingsRoute.PUT, { method: "PUT", body: { ringSeconds: 45, reachSeconds: 10 } })).status).toBe(200);
    expect((await call(timingsRoute.GET)).json).toMatchObject({ timings: { ringSeconds: 45, reachSeconds: 10 } });
    expect(await db.auditLog.count({ where: { orgId: t.org.id, action: "calls.timings" } })).toBe(1);
    const row = await db.auditLog.findFirstOrThrow({ where: { orgId: t.org.id, action: "calls.timings" } });
    expect(row.meta).toEqual({ ringSeconds: 45, reachSeconds: 10 });
    // saving the same numbers again writes no second line, and the company's other settings are kept
    await db.organization.update({ where: { id: t.org.id }, data: { settings: { features: { calls: true }, calls: { ringSeconds: 45, reachSeconds: 10, other: 1 } } } });
    expect((await call(timingsRoute.PUT, { method: "PUT", body: { ringSeconds: 45, reachSeconds: 10 } })).status).toBe(200);
    expect(await db.auditLog.count({ where: { orgId: t.org.id, action: "calls.timings" } })).toBe(1);
    const kept = await db.organization.findUniqueOrThrow({ where: { id: t.org.id }, select: { settings: true } });
    expect(kept.settings).toMatchObject({ features: { calls: true }, calls: { ringSeconds: 45, reachSeconds: 10, other: 1 } });
    await loginAs(t.member.id);
    expect((await call(timingsRoute.PUT, { method: "PUT", body: { ringSeconds: 60, reachSeconds: 10 } })).status).toBe(403);
  });
});
