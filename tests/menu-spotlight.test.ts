import { readFileSync } from "node:fs";
import path from "node:path";
import React from "react";
import { describe, expect, it } from "vitest";
import { render } from "./ui-render";
import { MessageOverlay } from "@/components/chat/v2/menu/message-overlay";
import { SPOT_PAD_PX, spotlightMaskImage, spotlightStyle, spotlightSvg } from "@/lib/chat/v2/menu/spotlight";

/**
 * A2 — the long-press menus. The page behind is dimmed and blurred a little, but what was pressed (a message, a chat row) and the menu stay lit and
 * stand out above. The dim is ONE layer; the pressed thing is a hole in it (an alpha mask), so nothing is drawn twice and no ancestor's z-index matters.
 */
const ROOT = path.resolve(__dirname, "..");
const read = (...p: string[]) => readFileSync(path.join(ROOT, ...p), "utf8");
const screen = { width: 412, height: 800 };
const rect = { top: 300, left: 40, width: 200, height: 60 };

describe("the hole in the dim", () => {
  it("is the pressed thing, a few pixels wider, cut out of a full-screen layer by the even-odd rule", () => {
    const svg = spotlightSvg(screen, rect)!;
    expect(svg).toContain("viewBox='0 0 412 800'");
    expect(svg).toContain("fill-rule='evenodd'");
    expect(svg).toContain("M0 0H412V800H0Z");
    expect(svg).toContain(`M${40 - SPOT_PAD_PX + 18} ${300 - SPOT_PAD_PX}`); // the rounded hole starts at the padded top-left corner
  });

  it("is clamped to the screen and rounded no more than half its own size", () => {
    const svg = spotlightSvg(screen, { top: -20, left: -10, width: 600, height: 10 })!;
    expect(svg).toMatch(/M[0-9.]+ 0H/);
    expect(svg).not.toMatch(/-\d/);
  });

  it("there is no hole (the dim covers everything) when nothing is known or the box is empty", () => {
    expect(spotlightMaskImage(screen, null)).toBe("none");
    expect(spotlightMaskImage(screen, { top: 1, left: 1, width: 0, height: 10 })).toBe("none");
    expect(spotlightStyle(screen, null)).toEqual({});
  });

  it("is a data URL both the standard and the -webkit- property can read", () => {
    const style = spotlightStyle(screen, rect);
    expect(style.maskImage).toMatch(/^url\("data:image\/svg\+xml,/);
    expect(style.WebkitMaskImage).toBe(style.maskImage);
    expect(style.maskSize).toBe("100% 100%");
  });
});

describe("the message menu", () => {
  const base = {
    open: true,
    onClose: () => undefined,
    context: { mine: false, pinned: false } as never,
    actions: [] as never,
    quick: ["👍", "❤️", "😂", "🎉", "🔥", "👀"],
    chosen: new Set<string>(),
    anchor: () => rect,
    openedBy: () => null,
    onPick: () => undefined,
    onReact: () => undefined,
    portal: false,
  };
  it("cuts the pressed message out of its dim layer (before this change the dim covered the pressed message too)", () => {
    const html = render(React.createElement(MessageOverlay, { ...base, screen }));
    expect(html).toContain("data-tg-spotlight");
    expect(html).toMatch(/mask-image:url\(&quot;data:image\/svg\+xml/);
  });

  it("covers everything (no hole) when the bubble's place is not known", () => {
    const html = render(React.createElement(MessageOverlay, { ...base, screen, anchor: () => null }));
    expect(html).not.toContain("data-tg-spotlight");
  });
});

describe("the stylesheets and the provider", () => {
  const phone = read("src/app/tg-phone.css");
  const messages = read("src/components/chat/v2/phone/tg-messages.css");
  it("the dim of a page menu reads the mask the provider writes, and does not blur (the owner's decision)", () => {
    expect(phone).toMatch(/::after \{[^}]*mask-image: var\(--zk-spot-mask, none\)/s);
    expect(phone.match(/::after \{[^}]*\}/s)![0]).not.toContain("backdrop-filter");
  });
  it("the message dim does not blur either", () => {
    expect(messages).not.toMatch(/\.zk-tg-dim[^{]*\{[^}]*backdrop-filter/s);
  });
  it("the menu itself is a lit surface with an edge and a shadow, in every theme (tokens only)", () => {
    expect(phone).toMatch(/\[role="menu"\] \{[^}]*background-color: rgb\(var\(--surface-1\)\)[^}]*border: 1px solid rgb\(var\(--border\)\)[^}]*box-shadow/s);
  });
  it("a page menu is drawn above the dim layer (z 60 over the dim's 55), whatever z-index its own wrapper got", () => {
    expect(phone).toMatch(/\[data-radix-popper-content-wrapper\]:has\(> \[role="menu"\]\) \{\s*z-index: 60 !important;/);
    expect(phone).toMatch(/::after \{[^}]*z-index: 55;/s);
  });
  it("the provider watches the menu coming and going on <body> and clears its mask on the way out", () => {
    const src = read("src/components/shell/tg-phone.tsx");
    expect(src).toContain("observer.observe(document.body, { childList: true })");
    expect(src).toContain("root.style.removeProperty(SPOT_VAR)");
  });
});
