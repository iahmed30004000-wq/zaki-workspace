import { describe, expect, it, vi } from "vitest";
import type { Actor } from "@/server/policy/actor";

/**
 * GET /api/me/places hands the phone the site's own map as data: the places the person is offered, in the site's order, and nothing else.
 * A guest, a company switch (a feature off) and a space of «لوحات» each change it exactly as they change the site's bottom bar, because it
 * is the same `buildNav` over the same `navSubjectOf`.
 */
let settings: unknown = {};
let layout: string | undefined;
vi.mock("@/server/services/features", () => ({ orgSummaryOf: async () => ({ name: "x", settings }) }));
vi.mock("@/server/services/current-space", () => ({ currentSpace: async () => ({ manager: false, ...(layout ? { layout } : {}) }) }));
vi.mock("@/server/services/nav-order", async () => {
  const actual = await vi.importActual<typeof import("@/server/services/nav-order")>("@/server/services/nav-order");
  return { ...actual, hasActiveReports: async () => false, oneDoorPanelFor: async () => false };
});

import { placesForApp } from "@/server/services/places-app";
import { buildNav, type NavRole } from "@/lib/nav/places";
import { navSubjectOf } from "@/server/services/nav-order";

const actor = (role: NavRole, caps: string[], extra: Partial<Actor> = {}) => ({ orgId: "o", userId: "u", role, caps: new Set(caps), isExternal: role === "GUEST", ...extra }) as unknown as Actor;
const keys = async (a: Actor) => (await placesForApp(a)).places.map((p) => p.key);

describe("placesForApp", () => {
  it("is the site's map for the person: keys and addresses, in the site's order", async () => {
    settings = {};
    layout = undefined;
    const a = actor("OWNER", ["tasks.view", "projects.view", "files.view"]);
    const expected = buildNav(navSubjectOf(a, settings, { manager: false }, false, false)).places.map((p) => ({ key: p.key, href: p.href }));
    expect((await placesForApp(a)).places).toEqual(expected);
    expect(expected.length).toBeGreaterThan(3);
    expect(expected.every((p) => typeof p.key === "string" && p.href.startsWith("/"))).toBe(true);
  });

  it("drops a place whose feature the company switched off", async () => {
    const a = actor("MEMBER", ["tasks.view", "watch.view"]);
    settings = {};
    const before = await keys(a);
    expect(before).toContain("watch");
    settings = { features: { watch: false } };
    const after = await keys(a);
    expect(after).not.toContain("watch");
    expect(after).toContain("chat");
  });

  it("gives an external partner fewer places than a member (no admin, no company)", async () => {
    settings = {};
    const guest = await keys(actor("GUEST", []));
    const owner = await keys(actor("OWNER", ["tasks.view"]));
    expect(guest.length).toBeLessThan(owner.length);
    expect(guest).not.toContain("admin");
  });
});
