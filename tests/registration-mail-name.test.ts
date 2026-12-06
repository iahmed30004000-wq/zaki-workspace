import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { AR } from "@/lib/i18n/dict";
import { confirmMail, knownAddressMail } from "@/server/services/registration-mail";

describe("the e-mails of «افتح شركة جديدة» carry the product's name from the dictionary", () => {
  const name = AR["app.name"] as string;

  it("the name is «Zaki Team» and the old name is nowhere in either mail", () => {
    expect(name).toBe("Zaki Team");
    for (const mail of [knownAddressMail("https://example.test"), confirmMail("https://example.test", "tok")]) {
      expect(mail.subject).toContain(name);
      expect(mail.text).toContain(name);
      expect(mail.subject + mail.text).not.toContain("Zaki Workspace");
    }
  });

  it("the link and the token are untouched", () => {
    expect(confirmMail("https://example.test", "abc123").text).toContain("https://example.test/register/confirm?token=abc123");
    expect(knownAddressMail("https://example.test").text).toContain("https://example.test/login");
  });

  it("registration-mail.ts holds no name of its own either: no fallback, the dictionary is the only source", () => {
    const source = readFileSync(path.resolve(__dirname, "../src/server/services/registration-mail.ts"), "utf8").replace(/\/\*[\s\S]*?\*\/|\/\/.*$/gm, "");
    expect(source).not.toContain("Zaki Team");
    expect(source).not.toContain("Zaki Workspace");
    expect(source).toContain('AR["app.name"]');
  });

  it("registration.ts writes no name of its own: it asks the two builders", () => {
    const source = readFileSync(path.resolve(__dirname, "../src/server/services/registration.ts"), "utf8");
    expect(source).not.toContain("Zaki Workspace");
    expect(source).not.toContain("Zaki Team");
    expect(source).toContain("confirmMail(");
    expect(source).toContain("knownAddressMail(");
  });
});
