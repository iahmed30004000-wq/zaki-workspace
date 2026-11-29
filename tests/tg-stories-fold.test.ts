import React from "react";
import { readFileSync } from "node:fs";
import path from "node:path";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { StoriesFold } from "@/components/chat/v2/list/tg-list-motion";
import { FOLD_ROOM_PX, roomToFold } from "@/lib/chat/v2/list-scroll";

const read = (file: string) => readFileSync(path.resolve(__dirname, "..", file), "utf8").replace(/\r\n/g, "\n");

/** «القصص» go away with the search pill as the chats are scrolled, and the switch on the list's bar sits a little smaller (the owner, 2026-11-29). */
describe("the stories fold with the scroll", () => {
  const html = (on: boolean, away: boolean) => renderToStaticMarkup(React.createElement(StoriesFold, { on, away, children: React.createElement("div", { "data-stories-row": "" }) }));

  it("is open at the top and shut, out of reach, once the chats go down", () => {
    expect(html(true, false)).toContain("grid-rows-[1fr]");
    expect(html(true, false)).not.toContain("inert");
    expect(html(true, true)).toContain("grid-rows-[0fr]");
    expect(html(true, true)).toContain('inert=""');
  });

  it("is no box at all without Telegram's look on a phone", () => {
    expect(html(false, true)).toBe('<div data-stories-row=""></div>');
  });

  it("stays put on a list too short to take the height back", () => {
    expect(roomToFold(1000, 1000 - FOLD_ROOM_PX)).toBe(true);
    expect(roomToFold(700, 600)).toBe(false);
  });

  it("moves with the search pill, and the bar's switch is scaled evenly", () => {
    const css = read("src/app/tg-phone.css");
    expect(css).toContain("[data-tg-phone] [data-tg-search-pill-row],\n    [data-tg-phone] [data-stories-fold] {");
    expect(css).toContain("[data-chat-theme] > button > span,");
    expect(css).toContain("scale: 0.82;");
  });
});
