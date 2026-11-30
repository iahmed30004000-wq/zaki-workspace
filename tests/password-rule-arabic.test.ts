import { describe, expect, it } from "vitest";
import { ApiError } from "../src/lib/api-client";
import { AR } from "../src/lib/i18n/dict";
import { passwordErrorText } from "../src/components/profile-form";
import { passwordChangeSchema } from "../src/server/validation";

const t = (key: string) => AR[key] ?? key;

/**
 * K1: the password rule answers with the keys `password.min8` / `password.letter` / `password.digit`
 * (`passwordShape` in src/server/validation.ts). «إعداداتي» → «حسابي» shows `t(key)` for the first key it
 * knows, so a key with no Arabic sentence fell through to the general error and the person never learned
 * which rule the new password broke.
 *
 * The keys are taken from the schema itself, never retyped: a rule added to the schema without its
 * sentence fails here.
 */
function refusal(newPassword: string): ApiError {
  const parsed = passwordChangeSchema.safeParse({ currentPassword: "Old-passw0rd", newPassword });
  if (parsed.success) throw new Error(`the rule accepted "${newPassword}"`);
  // exactly what `parseJson` + `withApi` send: 422 `validation.failed` with { path, message } per issue
  const details = parsed.error.issues.map((i) => ({ path: i.path.join("."), message: i.message }));
  return new ApiError("validation.failed", 422, details, "validation.failed");
}

describe("the password rule says, in Arabic, which rule was broken", () => {
  const cases: [why: string, password: string, key: string][] = [
    ["shorter than 8", "ab1", "password.min8"],
    ["no Latin letter", "12345678", "password.letter"],
    ["no digit", "abcdefgh", "password.digit"],
  ];

  for (const [why, password, key] of cases) {
    it(`${why}: «${key}» is an Arabic sentence, and the profile form shows it`, () => {
      const err = refusal(password);
      expect((err.details as { message: string }[]).map((d) => d.message)).toEqual([key]);

      const sentence = AR[key];
      expect(sentence, `${key} has no Arabic sentence`).toBeTypeOf("string");
      expect(sentence).toMatch(/[؀-ۿ]/);
      expect(sentence).not.toMatch(/[A-Za-z]/);

      expect(passwordErrorText(err, t)).toBe(sentence);
      expect(passwordErrorText(err, t)).not.toBe(AR["common.error"]);
    });
  }

  it("the three sentences are three different rules, and say the same as the onboarding's", () => {
    const three = ["password.min8", "password.letter", "password.digit"].map((k) => AR[k]);
    expect(new Set(three).size).toBe(3);
    expect(three).toEqual([AR["onboarding.err_min8"], AR["onboarding.err_letter"], AR["onboarding.err_digit"]]);
  });

  it("a password that breaks every rule shows the first one, never a raw key", () => {
    const err = refusal("!");
    expect(passwordErrorText(err, t)).toBe(AR["password.min8"]);
  });
});
