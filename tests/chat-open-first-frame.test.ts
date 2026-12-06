import React from "react";
import { renderToString } from "react-dom/server";
import { QueryClientProvider } from "@tanstack/react-query";
import { describe, expect, it } from "vitest";
import { chatKeys } from "@/lib/chat/cache/keys";
import type { ChatListDto, ChatRowDto } from "@/lib/chat/cache/types";
import { LATEST, type MessagesData } from "@/lib/chat/cache/types";
import { useConversationHistory } from "@/lib/chat/history/use-conversation-history";
import { clientWithRuntime, makeConversation, serve } from "./chat-history-model.test";

/**
 * A1 — «the conversation opens at once, from what is on the device». The grey placeholder used to be drawn for a frame (or for as long as the server
 * took) because `ready` only became true after an asynchronous opening. A server render IS the first frame: whatever it prints is what the first
 * paint shows, so the proof is that a cached conversation is `ready` in it, with its messages, and an uncached one is not.
 */
const all = makeConversation(120, 1);
const row = (unread: number): ChatRowDto => ({ id: "c1", kind: "DM", title: "سلمى", emoji: null, space: null, lastMessage: null, unread, mentionsUnread: 0, muted: false, pinnedByMe: false, archivedByMe: false, markedUnread: false, restricted: false });
const withRow = (qc: ReturnType<typeof clientWithRuntime>, unread: number) => qc.setQueryData<ChatListDto>(chatKeys.list(), { scope: "all", spaceId: null, rows: [row(unread)], canOversee: false });

function Probe({ id }: { id: string }) {
  const h = useConversationHistory(id);
  return React.createElement("p", { "data-probe": `${h.ready}|${h.messages.length}|${h.landing?.kind ?? "none"}|${h.unreadSeparatorBeforeId ?? "-"}` });
}

function firstFrame(qc: ReturnType<typeof clientWithRuntime>, id = "c1") {
  const html = renderToString(React.createElement(QueryClientProvider, { client: qc }, React.createElement(Probe, { id })));
  return /data-probe="([^"]*)"/.exec(html)?.[1];
}

describe("the first frame of a conversation", () => {
  it("is ready, with its messages, when the window is already in the cache (no placeholder frame)", () => {
    const qc = clientWithRuntime();
    qc.setQueryData<MessagesData>(chatKeys.messages("c1"), { pages: [serve(all, LATEST)], pageParams: [LATEST] });
    withRow(qc, 0);
    expect(firstFrame(qc)).toBe("true|50|newest|-");
  });

  it("with unread messages it lands on the first unread one in that same frame, and the «رسائل غير مقروءة» line is already above it", () => {
    const qc = clientWithRuntime();
    qc.setQueryData<MessagesData>(chatKeys.messages("c1"), { pages: [serve(all, LATEST)], pageParams: [LATEST] });
    withRow(qc, 4);
    expect(firstFrame(qc)).toBe(`true|50|unread|${all[116]!.id}`);
  });

  it("the row is unknown (a link from outside): not ready, the server is asked", () => {
    const qc = clientWithRuntime();
    qc.setQueryData<MessagesData>(chatKeys.messages("c1"), { pages: [serve(all, LATEST)], pageParams: [LATEST] });
    expect(firstFrame(qc)).toBe("false|0|none|-");
  });

  it("is NOT ready when nothing is cached (the one case a placeholder is honest)", () => {
    expect(firstFrame(clientWithRuntime())).toMatch(/^false\|0\|none\|-$/);
  });
});
