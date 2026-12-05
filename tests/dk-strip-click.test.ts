import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { stripRowLink } from "@/lib/chat/v2/strip-click";

/** a tiny stand-in for the DOM: every node knows its parent, its tag, and what `closest` / `querySelector` may answer */
function node(tag: string, opts: { parent?: ReturnType<typeof node>; row?: boolean; link?: unknown } = {}) {
  const self: any = {
    tag,
    parent: opts.parent ?? null,
    link: opts.link ?? null,
    closest(selector: string): any {
      const wants = selector.split(",").map((part) => part.trim());
      for (let at: any = self; at; at = at.parent) {
        if (wants.some((w) => w === at.tag || (w === "[data-chat-row]" && at.isRow))) return at;
      }
      return null;
    },
    isRow: opts.row === true,
    querySelector: (selector: string) => (selector === "a[data-row-link]" ? self.link : null),
  };
  return self;
}

describe("a press on a picture of the strip (desktop, topics open beside the list)", () => {
  const link = { href: "/chat/abc" };
  const row = node("div", { row: true, link });

  it("follows the row's own link", () => {
    expect(stripRowLink(node("span", { parent: row }))).toBe(link);
  });

  it("leaves a link, a button (the row's menu) and a press outside any row alone", () => {
    const button = node("button", { parent: row });
    expect(stripRowLink(node("svg", { parent: button }))).toBeNull();
    expect(stripRowLink(node("a", { parent: row }))).toBeNull();
    expect(stripRowLink(node("span"))).toBeNull();
    expect(stripRowLink(null)).toBeNull();
  });

  it("a row with no link has nothing to follow", () => {
    expect(stripRowLink(node("span", { parent: node("div", { row: true }) }))).toBeNull();
  });
});

describe("the column wires it to the strip only", () => {
  const src = readFileSync("src/components/chat/v2/list/chat-list-column.tsx", "utf8");
  it("the list under the topics follows a strip press, and only while it is a strip", () => {
    expect(src).toContain('import { stripRowLink } from "@/lib/chat/v2/strip-click";');
    expect(src).toContain("topics ? openAtOnce : dkStrip ? openFromStrip : undefined");
    expect(src).toMatch(/const openFromStrip[\s\S]{0,200}if \(!dkStrip \|\|/);
  });
});
