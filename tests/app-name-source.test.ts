import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it, vi } from "vitest";
import { AR } from "@/lib/i18n/dict";
import { appName } from "@/lib/i18n/app-name";

const strip = (file: string) => readFileSync(path.resolve(__dirname, "..", file), "utf8").replace(/\/\*[\s\S]*?\*\/|\/\/.*$/gm, "");

describe("the product's name has ONE source: the dictionary's app.name", () => {
  it("appName() is the dictionary's value", () => {
    expect(appName()).toBe(AR["app.name"]);
  });

  it("a dictionary without it stops loudly instead of falling back to a name typed in code", async () => {
    vi.resetModules();
    vi.doMock("@/lib/i18n/dict", () => ({ AR: {} }));
    const { appName: broken } = await import("@/lib/i18n/app-name");
    expect(() => broken()).toThrow("app.name is missing");
    vi.doUnmock("@/lib/i18n/dict");
    vi.resetModules();
  });

  it("the root layout and the registration mails type no name of their own and ask appName()", () => {
    for (const file of ["src/app/layout.tsx", "src/server/services/registration-mail.ts"]) {
      const source = strip(file);
      expect(source, file).not.toMatch(/Zaki Team|Zaki Workspace/);
      expect(source, file).not.toMatch(/app\.name"\]\s*\?\?/);
      expect(source, file).toContain("appName");
    }
  });
});
