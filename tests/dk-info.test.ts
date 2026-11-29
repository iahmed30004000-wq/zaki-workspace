import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { STICK_AT_PX, THUMB_MIN_PX, deskScrollOf, isProfilePhoto, thumbOf } from "@/lib/chat/v2/desktop/info-scroll";

/** Areas 2 and 3: the computer's info panel and what scrolling it does. */
const read = (p: string) => readFileSync(path.resolve(__dirname, "..", p), "utf8").replace(/\r\n/g, "\n");
const css = read("src/app/desktop.css");

describe("the tabs sticking", () => {
  it("count as stuck once they stand 16 px under the head, and never before the panel moved", () => {
    expect(STICK_AT_PX).toBe(16);
    expect(deskScrollOf(16, 300).stuck).toBe(true);
    expect(deskScrollOf(16.4, 300).stuck).toBe(true);
    expect(deskScrollOf(17, 300).stuck).toBe(false);
    expect(deskScrollOf(10, 0).stuck).toBe(false);
    expect(deskScrollOf(null, 300).stuck).toBe(false);
  });
});

describe("the thin thumb", () => {
  it("is as long as the share on screen, never under its least length, and travels from end to end", () => {
    expect(thumbOf(700, 700, 0)).toEqual({ height: 0, top: 0 });
    expect(thumbOf(700, 1400, 0)).toEqual({ height: 350, top: 0 });
    expect(thumbOf(700, 1400, 700)).toEqual({ height: 350, top: 350 });
    expect(thumbOf(700, 1400, 9999)).toEqual({ height: 350, top: 350 });
    expect(thumbOf(700, 100_000, 0).height).toBe(THUMB_MIN_PX);
  });
});

describe("which pictures open to a photo", () => {
  it("only a person's own picture at our avatars address", () => {
    expect(isProfilePhoto("/api/avatars/cmx0abc_12-3")).toBe(true);
    for (const other of [null, undefined, "", "https://x.example/a.png", "//x.example/api/avatars/a", "/api/avatars/a/../b", "/api/avatars/a?x=1", "/api/chat/attachments/a"]) expect(isProfilePhoto(other)).toBe(false);
  });
});

describe("the panel on the computer", () => {
  it("is drawn that way only by the shell's column: the sheet and the phone's page are what they were", () => {
    expect(read("src/components/chat/v2/pane/seams/info-host.tsx")).toContain("{...(docked ? { desk: true } : {})}");
    expect(read("src/components/chat/v2/phone/info-screen.tsx")).not.toMatch(/\bdesk\b/);
  });

  it("holds the reference's sizes", () => {
    for (const value of ["height: 64px;", "font-size: 20px;", "width: 120px;", "border-radius: 41px;", "min-height: 64px;", "border-radius: 27px;", "top: 16px;", "height: 48px;", "border-radius: 24px;", "top: -16px;", "backdrop-filter: blur(8px);", "mask-image: linear-gradient(#000 65%, transparent);"]) expect(css).toContain(value);
    expect(css).toMatch(/\[data-info-lead-icon\] line \{\n    transform-origin: 12px 12px;\n    transition:\n      transform var\(--dk-slide\),/);
    expect(css).toMatch(/\[data-info-titles\] > span \{[^}]*transition: opacity var\(--dk-fade\);/);
    expect(css).toMatch(/\[data-info-thumb\] \{[^}]*transition: opacity var\(--dk-load\);/);
    expect(css).toContain("animation-duration: 250ms;");
  });
});
