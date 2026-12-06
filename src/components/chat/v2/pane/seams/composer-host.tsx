"use client";

import React from "react";
import { useQueryClient } from "@tanstack/react-query";
import type { ConversationHeaderDto } from "@/server/chat/dto";
import { ChatComposerV2 } from "@/components/chat/v2/composer/chat-composer-v2";
import { OutboxStatusLine } from "@/components/chat/composer/outbox-status";
import { SelectionBottomBarHost } from "@/components/chat/v2/menu/tg-selection-bar";
import { useTgPhone } from "@/components/shell/tg-phone";
import { SelectionBarHost } from "@/components/chat/v2/menu/selection-bar";
import { useIsDesktop } from "@/lib/chat/v2/use-media";
import { useSelection } from "@/lib/chat/selection";
import { usePaneActions, usePaneCommands } from "@/components/chat/v2/pane/pane-actions";
import { Button } from "@/components/ui/button";
import { chatKeys } from "@/lib/chat/cache/keys";
import { appendMessage, replaceMessage } from "@/lib/chat/cache/writer";
import { ct } from "@/lib/chat/text";
import { composerBarOf } from "@/lib/chat/v2/pane/composer-bar";
import { lastEditableOf } from "@/lib/chat/v2/composer/edit-last";
import { newestMessagesOf } from "@/lib/chat/v2/composer/newest-messages";
import { composerDetailOf, type PaneMembers } from "@/lib/chat/v2/pane/composer-detail";
import { doors } from "@/lib/chat/v2/pane/message-actions";
import { useOnline, useOutbox } from "@/lib/chat/outbox/use-outbox";
import { useStreamEvicted } from "@/lib/realtime/use-realtime";

/**
 * C2.8: the footer owns the home-indicator inset on a phone (the frame's bottom padding is gone inside a conversation); while the keyboard covers that corner
 * (the phone screen box says so with `data-keyboard="open"`) the inset is dropped. From `md` there is no inset.
 */
const FOOTER_CLASS = "border-t border-border p-3 pb-[calc(0.75rem+env(safe-area-inset-bottom))] group-data-[keyboard=open]/phone:pb-3 [html[data-keyboard=open]_&]:pb-3 md:pb-3";

/**
 * SEAM 2: what sits under the messages. C2.4 made it and rendered today's `ChatComposer` here; C2.5 owns it now and renders THE NEW COMPOSER
 * (`ChatComposerV2`: emoji, the attach menu, paste and drop, the microphone ⇄ send button, the reply / edit bar, «↑» to edit my last message). The old
 * `ChatComposer` is untouched, for the old screen and the quick chat. It still works end to end: the optimistic bubble (`optimistic={{ qc }}` with the person's
 * outbox: C1.8), the reply / edit state from the pane's actions, the failed message put back by «عدّل», the offline status line, and — when the person cannot
 * post — the one line that says why, or the owner's «شارك بالمحادثة» (`composerBarOf`, unchanged).
 *
 * The footer is the DIRECT child of the pane root (`data-chat-pane-root`, `relative`); the drop zones of a drag of files are drawn into that same root by
 * the composer (`drop-overlay.tsx`), so no file of the pane is touched. A message that the composer sends the old way (files, a voice note, a poll) lands in
 * the cache through the writer; one that is edited replaces itself in place.
 */
export function ComposerHost({ header, people, onSent }: { header: ConversationHeaderDto; people: PaneMembers | null; onSent?: () => void }) {
  const qc = useQueryClient();
  const a = usePaneActions();
  const commands = usePaneCommands();
  const conversationId = header.id;
  const detail = React.useMemo(() => composerDetailOf(header, people), [header, people]);
  // «الرسائل بدون نت»: a send that could not leave stays in the person's outbox; never for the owner's silent reading (he posts nothing there)
  const outboxOn = header.chatOutbox !== false && header.me.canPost && !header.me.oversight;
  const { outbox, items } = useOutbox(header.me.id, outboxOn);
  const online = useOnline();
  const liveElsewhere = useStreamEvicted();
  const mine = React.useMemo(() => items.filter((i) => i.conversationId === conversationId), [items, conversationId]);
  const waiting = mine.filter((i) => !i.failed).length;
  const failed = mine.length - waiting;
  const [joining, setJoining] = React.useState(false);
  // «تيليجرام على التلفون»: while messages are picked, «رد» · «تحويل» stand where the box stood
  const tg = useTgPhone();
  const selection = useSelection();
  const computer = useIsDesktop() === true;
  const picking = (tg || computer) && selection.active && selection.conversationId === conversationId;
  // a computer: the whole bar of the picked messages is a pill where the box stood
  const pickBar = computer ? (
    <div data-dk-selection="">
      <SelectionBarHost header={header} />
    </div>
  ) : (
    <SelectionBottomBarHost header={header} />
  );

  // «↑» in an empty box: my last text message (the registry's edit rule), read from the cache when the key is pressed
  const canPost = header.me.canPost;
  const editLast = React.useCallback(() => {
    const message = lastEditableOf(newestMessagesOf(qc, conversationId) ?? [], canPost);
    if (message) commands.startEdit(message);
  }, [qc, conversationId, canPost, commands]);

  const bar = composerBarOf(header.me, header);
  if (bar !== "composer") {
    return (
      <footer data-composer-host={bar} className={FOOTER_CLASS + " text-center text-sm"}>
        {picking ? (
          pickBar
        ) : bar === "join" ? (
          <div className="flex flex-col items-center gap-1">
            <Button
              type="button"
              disabled={joining}
              className="min-h-11 font-bold"
              onClick={() => {
                setJoining(true);
                void a.call(doors.join(conversationId)).finally(() => {
                  setJoining(false);
                  void qc.invalidateQueries({ queryKey: chatKeys.header(conversationId), exact: true });
                });
              }}
            >
              {joining ? ct("chatc.joining") : ct("chatc.join")}
            </Button>
            <p className="text-xs text-fg-muted">{ct("chatc.join_hint")}</p>
          </div>
        ) : (
          ct(`chatc.bar.${bar}`)
        )}
      </footer>
    );
  }

  return (
    <footer data-composer-host="composer" className={FOOTER_CLASS}>
      {picking ? pickBar : null}
      {/* hidden, never unmounted, while messages are picked: the words, the files and a recording are still there afterwards */}
      <div data-composer-body="" className={picking ? "hidden" : "contents"}>
      {liveElsewhere && (
        <p role="status" className="px-3 pb-1 text-xs text-fg-muted">
          {ct("chatc.live_elsewhere")}
        </p>
      )}
      <OutboxStatusLine pending={waiting} failed={failed} offline={!online} />
      <ChatComposerV2
        conversationId={conversationId}
        detail={detail}
        reply={a.reply}
        onCancelReply={a.cancelReply}
        outbox={outbox}
        restore={a.restore}
        onRestored={a.endRestore}
        optimistic={{ qc }}
        onMessage={(message) => {
          appendMessage(qc, conversationId, message);
          a.cancelReply();
          onSent?.();
        }}
        editing={a.editing}
        onCancelEdit={a.cancelEdit}
        editLast={editLast}
        onEdited={(updated) => {
          a.cancelEdit();
          replaceMessage(qc, conversationId, updated);
        }}
      />
      </div>
    </footer>
  );
}
