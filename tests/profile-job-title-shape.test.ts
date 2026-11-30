import { describe, expect, it } from "vitest";
import { profileSchema, registerSchema } from "../src/server/validation";

/**
 * J1: what the profile's job title means, without a database (tests/db/profile-job-title.test.ts proves
 * the write). The two schemas must NOT agree on the empty string: on the profile it removes the title,
 * at registration it means «nothing given».
 */
const title = (body: Record<string, unknown>) => profileSchema.parse(body).jobTitle;

describe("profileSchema: the person's own job title", () => {
  it("absent is «unchanged»: the key is undefined, so the service leaves the column alone", () => {
    expect(title({})).toBeUndefined();
    expect(title({ name: "اسم" })).toBeUndefined();
  });

  it("empty, or spaces only, is «remove it»: null", () => {
    expect(title({ jobTitle: "" })).toBeNull();
    expect(title({ jobTitle: "   " })).toBeNull();
    expect(title({ jobTitle: "\n\t" })).toBeNull();
  });

  it("a real title is trimmed and kept", () => {
    expect(title({ jobTitle: "  مدير مشاريع " })).toBe("مدير مشاريع");
    expect(title({ jobTitle: "م".repeat(60) })).toHaveLength(60);
  });

  it("the length rule keeps its two keys", () => {
    const keys = (v: string) => {
      const r = profileSchema.safeParse({ jobTitle: v });
      return r.success ? [] : r.error.issues.map((i) => i.message);
    };
    expect(keys("م")).toEqual(["jobTitle.min2"]);
    expect(keys(" م ")).toEqual(["jobTitle.min2"]);
    expect(keys("م".repeat(61))).toEqual(["jobTitle.max60"]);
  });

  it("anything that is not text is refused, as before (null included: the clients send an empty string)", () => {
    expect(profileSchema.safeParse({ jobTitle: null }).success).toBe(false);
    expect(profileSchema.safeParse({ jobTitle: 5 }).success).toBe(false);
  });
});

describe("registerSchema is untouched: an empty job title there still means «nothing given»", () => {
  const base = { email: "a@b.co", name: "اسم", password: "Passw0rd-x", orgName: "شركة" };

  it("empty → undefined, never null", () => {
    const parsed = registerSchema.parse({ ...base, jobTitle: "" });
    expect(parsed.jobTitle).toBeUndefined();
  });

  it("a real title passes through", () => {
    expect(registerSchema.parse({ ...base, jobTitle: "مدير" }).jobTitle).toBe("مدير");
  });
});
