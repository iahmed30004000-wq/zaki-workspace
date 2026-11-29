import React from "react";
import { readFileSync } from "node:fs";
import path from "node:path";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { FoldPart } from "@/components/chat/v2/list/tg-list-motion";
import { foldShift } from "@/lib/chat/v2/phone/list-fold";

const read = (file: string) => readFileSync(path.resolve(__dirname, "..", file), "utf8").replace(/\r\n/g, "\n");

/** The phone's list like the owner's video (2026-11-29): its top moves with the chats, the buttons stand at the right, the chats run under the bar at the foot. */
describe("the list's top moves with the chats", () => {
  it("rises with the finger and stops: the pill and stories with the folders, what is under them a little further", () => {
    expect(foldShift(0, 150, 100)).toEqual({ a: 0, b: 0, fade: 1, pillGone: false });
    expect(foldShift(30, 150, 100)).toEqual({ a: 30, b: 30, fade: 0.8, pillGone: false });
    expect(foldShift(200, 150, 100)).toEqual({ a: 150, b: 200, fade: 0, pillGone: true });
    expect(foldShift(900, 150, 100)).toEqual({ a: 150, b: 250, fade: 0, pillGone: true });
    expect(foldShift(-20, 150, 100).a).toBe(0);
  });

  it("says the search is away only once the pill is", () => {
    expect(foldShift(39, 52, 0).pillGone).toBe(false);
    expect(foldShift(40, 52, 0).pillGone).toBe(true);
    expect(foldShift(500, 0, 0)).toEqual({ a: 0, b: 0, fade: 1, pillGone: false });
  });

  it("is no box at all without Telegram's look on a phone", () => {
    const html = (on: boolean) => renderToStaticMarkup(React.createElement(FoldPart, { on, part: "before", children: React.createElement("div", { "data-stories-row": "" }) }));
    expect(html(false)).toBe('<div data-stories-row=""></div>');
    expect(html(true)).toContain('data-tg-fold="before"');
  });

  it("holds the video's places in the phone's stylesheet", () => {
    const css = read("src/app/tg-phone.css");
    expect(css).toContain("[data-tg-phone] [data-chat-list] :is([data-chat-fab], [data-forum-fab]) {\n    right: 1rem;");
    expect(css).toContain('#zk-main:has([data-chat-screen="list"]):not(:has([data-chat-forum-screen])) {\n    padding-bottom: 0;');
    expect(css).toContain("transform: translateY(calc(-1 * var(--fold-b, 0px)));");
    expect(css).toContain("[data-chat-theme] > button > span,");
    expect(css).toContain("scale: 0.82;");
  });
});
