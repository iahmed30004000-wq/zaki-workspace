import { describe, expect, it } from "vitest";
import React from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { Avatar } from "@/components/ui/avatar";
import { AVATAR_SLOTS, avatarGradient, avatarSlot } from "@/lib/themes/avatar-slots";
import { initials } from "@/lib/format";

/** Phase 2 of the Telegram parity (docs/telegram-parity/15-avatars.md, gap rows A-01…A-08). */
describe("avatars follow the Telegram spec", () => {
  it("has the seven slot gradients of the spec, top to bottom", () => {
    expect(AVATAR_SLOTS).toHaveLength(7);
    expect(AVATAR_SLOTS[0]).toEqual(["#FF845E", "#D45246"]);
    expect(AVATAR_SLOTS[6]).toEqual(["#FF8AAC", "#D95574"]);
  });

  it("a key always gets the same slot, and the colour follows the id, not the name", () => {
    expect(avatarSlot("cmx9yfj6u0016")).toBe(avatarSlot("cmx9yfj6u0016"));
    const a = renderToStaticMarkup(React.createElement(Avatar, { name: "سلمى عبيد", colorKey: "id-1" }));
    const renamed = renderToStaticMarkup(React.createElement(Avatar, { name: "سلمى الجديدة", colorKey: "id-1" }));
    expect(a).toContain(avatarGradient("id-1"));
    expect(renamed).toContain(avatarGradient("id-1"));
    const slots = new Set(Array.from({ length: 200 }, (_, i) => avatarSlot(`id-${i}`)));
    expect(slots.size).toBe(7);
  });

  it("draws the letters in the on-photo (white) token, never the page surface that is dark on a dark disc", () => {
    const html = renderToStaticMarkup(React.createElement(Avatar, { name: "سلمى عبيد" }));
    expect(html).toContain("text-on-photo");
    expect(html).not.toContain("text-surface");
    expect(html).toContain("linear-gradient(to bottom");
    expect(html).not.toContain("hsl(");
  });

  it("the letters are 37 % of the disc whatever its size", () => {
    const html = renderToStaticMarkup(React.createElement(Avatar, { name: "سلمى عبيد", className: "size-14" }));
    expect(html).toContain("font-size:37cqmin");
    expect(html).toContain("container-type:size");
  });

  it("initials are the first letter of the first and of the LAST word; one word gives one letter", () => {
    expect(initials("عمر أحمد خليل")).toBe("عخ");
    expect(initials("سلمى عبيد")).toBe("سع");
    expect(initials("زاكي")).toBe("ز");
    expect(initials("🤖")).toBe("?");
  });
});
