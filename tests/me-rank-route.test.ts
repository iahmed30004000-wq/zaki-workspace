import { beforeEach, describe, expect, it, vi } from "vitest";

/**
 * GET /api/me says the person's rank (the capsule of the phone's «المزيد», as the site's menu draws it).
 * The rank is the one of the person's oldest ACTIVE membership — read from the database, never from the cookie —
 * and a person with none gets `rank: null`. The profile fields are unchanged.
 */
const { members, features } = vi.hoisted(() => ({ members: [] as Array<{ userId: string; role: string; status: string; createdAt: Date; organizationId?: string }>, features: new Set<string>() }));

vi.mock("@/server/db", () => ({
  db: {
    user: { findUnique: async () => ({ id: "u1", name: "سارة", email: null, username: "sara", jobTitle: null, bio: null, locale: "ar", theme: "night", avatarUrl: null, createdAt: new Date(0) }) },
    organizationMember: {
      findFirst: async ({ where }: { where: { userId: string; status: string } }) => {
        const rows = members.filter((m) => m.userId === where.userId && m.status === where.status).sort((a, b) => a.createdAt.getTime() - b.createdAt.getTime());
        return rows[0] ? { role: rows[0].role, organizationId: rows[0].organizationId ?? "o1" } : null;
      },
    },
  },
}));
vi.mock("@/server/services/features", () => ({ isFeatureOn: async (orgId: string, key: string) => features.has(`${orgId}:${key}`) }));
vi.mock("@/server/auth", async () => {
  const actual = await vi.importActual<typeof import("@/server/auth")>("@/server/auth");
  return { ...actual, requireUser: async () => ({ id: "u1", mustChangePassword: false, transparencyPending: false }) };
});

import { GET } from "@/app/api/me/route";

beforeEach(() => {
  members.length = 0;
  features.clear();
});

describe("GET /api/me — the rank", () => {
  it("carries the rank of the oldest ACTIVE membership", async () => {
    members.push({ userId: "u1", role: "MEMBER", status: "SUSPENDED", createdAt: new Date(1) });
    members.push({ userId: "u1", role: "LEAD", status: "ACTIVE", createdAt: new Date(3) });
    members.push({ userId: "u1", role: "ADMIN", status: "ACTIVE", createdAt: new Date(2) });
    const body = await (await GET()).json();
    expect(body.user.rank).toBe("ADMIN");
    expect(body.user.username).toBe("sara");
  });

  it("is null for a person with no active membership (never a guess)", async () => {
    members.push({ userId: "u1", role: "MEMBER", status: "OFFBOARDED", createdAt: new Date(1) });
    const body = await (await GET()).json();
    expect(body.user.rank).toBeNull();
  });
});

describe("GET /api/me — the company's message tones", () => {
  it("says whether the company's switch `chatSounds` is on for the organization of the person's oldest ACTIVE membership", async () => {
    members.push({ userId: "u1", role: "MEMBER", status: "ACTIVE", createdAt: new Date(1), organizationId: "o7" });
    features.add("o7:chatSounds");
    expect((await (await GET()).json()).user.chatSounds).toBe(true);
    features.clear();
    expect((await (await GET()).json()).user.chatSounds).toBe(false);
  });

  it("is false for a person with no active membership (no company, no tones)", async () => {
    members.push({ userId: "u1", role: "MEMBER", status: "OFFBOARDED", createdAt: new Date(1), organizationId: "o7" });
    features.add("o7:chatSounds");
    expect((await (await GET()).json()).user.chatSounds).toBe(false);
  });
});
