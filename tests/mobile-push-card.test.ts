import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { AR } from "../src/lib/i18n/dict";

/**
 * The owner's card «تنبيهات الجوال»: every sentence it prints is in the dictionary (Arabic only), the key is write-only (the status type has no key field, the box is
 * cleared after a save), the steps are written on the card, and the card is drawn only for whoever may manage integrations.
 */
const CARD = readFileSync(new URL("../src/components/mobile-push-card.tsx", import.meta.url), "utf8");
const BODIES = readFileSync(new URL("../src/components/control-panel/sections/integrations-bodies.tsx", import.meta.url), "utf8");
const dict = AR as Record<string, string>;

describe("the push card's sentences", () => {
  it("every key the card prints is in the dictionary", () => {
    const keys = [...CARD.matchAll(/\bt\("([A-Za-z_.]+)"/g)].map((m) => m[1]!);
    expect(keys.length).toBeGreaterThan(15);
    expect(keys.filter((k) => !dict[k])).toEqual([]);
  });
  it("the four steps the owner does once are written on the card, and the names he types are not translated", () => {
    for (const k of ["mobilepush.step1", "mobilepush.step2", "mobilepush.step3", "mobilepush.step4"]) expect(CARD).toContain(`t("${k}")`);
    expect(CARD).toContain("io.zakiai.workspace.next");
    expect(CARD).toContain("FIREBASE_GOOGLE_SERVICES_JSON");
  });
});

describe("the key", () => {
  it("is never part of what the screen reads, and the box is cleared after a save", () => {
    const answer = CARD.slice(CARD.indexOf("interface Status"), CARD.indexOf("/**\n * «تنبيهات الجوال»"));
    expect(answer).not.toMatch(/serviceAccount|privateKey|private_key|secret/i);
    expect(CARD).toMatch(/setText\(""\)/);
  });
  it("the card sits behind the same switch as the integrations' other doors", () => {
    expect(BODIES).toMatch(/pushCard=\{\s*showDoor \? \(\s*<>\s*<MobilePushCard \/>/);
  });
});
