import type { ChatListSearchDto } from "@/server/chat/search";
import type { ChatRowDto } from "@/lib/chat/cache/types";

/** The computer's search tabs (the reference 5.3), cut to what our one search answers: chats, people, messages — and all three together. Pure. */
export const DK_SEARCH_TABS = ["all", "chats", "people", "messages"] as const;
export type DkSearchTab = (typeof DK_SEARCH_TABS)[number];

/** One tab's share of the answer: the same shape, the other kinds emptied. */
export function dkTabData(data: ChatListSearchDto, tab: DkSearchTab): ChatListSearchDto {
  if (tab === "all") return data;
  return { chats: tab === "chats" ? data.chats : [], people: tab === "people" ? data.people : [], messages: tab === "messages" ? data.messages : [] };
}

export const DK_RECENT_PEOPLE = 10;

/** The people last written with: the list's own private chats, the newest first (nothing is asked of the server for them). My own «المحفوظة» is nobody. */
export function dkRecentPeople<T extends Pick<ChatRowDto, "kind" | "id" | "lastMessage" | "peerId">>(rows: readonly T[], userId: string): T[] {
  return rows
    .filter((row) => row.kind === "DM" && row.peerId !== userId && row.lastMessage !== null)
    .sort((a, b) => b.lastMessage!.at.localeCompare(a.lastMessage!.at))
    .slice(0, DK_RECENT_PEOPLE);
}
