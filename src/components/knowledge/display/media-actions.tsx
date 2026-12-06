"use client";

import { useState, type ReactNode } from "react";
import { Copy, Download, MessageSquareShare, Share2 } from "lucide-react";
import { useI18n } from "@/lib/i18n";
import { useToast } from "@/components/ui/toast";
import { ConversationPickerDialog } from "@/components/chat/v2/feedback/conversation-picker";
import { sendInOrder } from "@/lib/chat/v2/feedback/feedback-model";
import { copyImage, downloadBlob, pngBlobOf, safeFileName, shareFiles } from "@/lib/cards/media-client";
import type { MediaItemDTO } from "@/server/services/knowledge-media";

export interface MediaActions {
  copy: (item: MediaItemDTO) => Promise<void>;
  download: (item: MediaItemDTO, i: number) => Promise<void>;
  /** one file per picture, one after the other (the browser asks once for several downloads) */
  downloadAll: (items: MediaItemDTO[]) => Promise<void>;
  share: (items: MediaItemDTO[], names: string[]) => Promise<void>;
  /** opens the chat picker for these attachments (stored ones: the sheet's own door copies them into the chat) */
  send: (ids: string[]) => void;
  /** the chat picker, drawn only while a choice is wanted */
  picker: ReactNode;
}

/**
 * What can be done with a picture of a sheet — copy, download, share, send into a chat — as ONE set of handlers for the whole sheet, used by the full-screen
 * viewer (for the current picture) and by the select bar (for the ticked ones). Nothing is drawn under any picture: the buttons live in those two places only.
 */
export function useMediaActions(cardId: string, productName: string): MediaActions {
  const { t } = useI18n();
  const { toast } = useToast();
  const [sending, setSending] = useState<string[] | null>(null);
  const [busy, setBusy] = useState(false);

  const fail = () => toast(t("common.error"), "error");

  async function copy(item: MediaItemDTO) {
    try {
      const r = await copyImage(await pngBlobOf(item.url), safeFileName(productName, "png"));
      toast(t(r === "copied" ? "media.copied" : "media.copy_downloaded"), "success");
    } catch {
      fail();
    }
  }
  async function download(item: MediaItemDTO, i: number) {
    try {
      downloadBlob(await pngBlobOf(item.url), safeFileName(`${productName} ${i + 1}`, "png"));
    } catch {
      fail();
    }
  }
  async function downloadAll(items: MediaItemDTO[]) {
    try {
      for (const [i, item] of items.entries()) {
        downloadBlob(await pngBlobOf(item.url), safeFileName(`${productName} ${i + 1}`, "png"));
        // a short gap, or the browser keeps only the first
        await new Promise((r) => setTimeout(r, 250));
      }
    } catch {
      fail();
    }
  }
  async function share(items: MediaItemDTO[], names: string[]) {
    try {
      const files = await Promise.all(items.map(async (it, i) => new File([await pngBlobOf(it.url)], names[i]!, { type: "image/png" })));
      if (!(await shareFiles(files, productName))) {
        files.forEach((f) => downloadBlob(f, f.name));
        toast(t("media.share_downloaded"), "success");
      }
    } catch {
      fail();
    }
  }

  async function sendToChat(conversationId: string) {
    if (!sending || busy) return;
    setBusy(true);
    const { sent, failed } = await sendInOrder(sending, async (attId) => {
      const r = await fetch(`/api/knowledge/${encodeURIComponent(cardId)}/media/${encodeURIComponent(attId)}/chat`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ conversationId }) });
      if (!r.ok) throw new Error(String(r.status));
      return attId;
    });
    setBusy(false);
    if (failed) {
      toast(t("chatui.pick.failed"), "error");
      // what went is not sent twice: the picker stays open on what is left
      if (sent.length > 0) setSending(sending.slice(sent.length));
      return;
    }
    toast(t("chatui.pick.sent"), "success");
    setSending(null);
  }

  return {
    copy,
    download,
    downloadAll,
    share,
    send: (ids) => setSending(ids),
    // drawn only while a choice is wanted: the chat list is asked for when the picker opens, never for every sheet that is read
    picker: sending !== null ? <ConversationPickerDialog open onClose={() => setSending(null)} onPick={(id) => void sendToChat(id)} busy={busy} /> : null,
  };
}

const row = "inline-flex min-h-11 items-center gap-1.5 rounded-lg bg-scrim/60 px-3.5 text-[13px] font-semibold text-on-photo transition-colors hover:bg-scrim/80 focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent";

/** THE one row of buttons, for the CURRENT picture only (it sits in the full-screen viewer's footer). */
export function CurrentPictureActions({ item, index, productName, actions, canSend }: { item: MediaItemDTO; index: number; productName: string; actions: MediaActions; canSend: boolean }) {
  const { t } = useI18n();
  return (
    <>
      <button type="button" className={row} onClick={() => void actions.copy(item)} data-act="copy">
        <Copy className="size-4" aria-hidden />
        {t("media.copy")}
      </button>
      <button type="button" className={row} onClick={() => void actions.download(item, index)} data-act="download">
        <Download className="size-4" aria-hidden />
        {t("media.download")}
      </button>
      <button type="button" className={row} onClick={() => void actions.share([item], [safeFileName(`${productName} ${index + 1}`, "png")])} data-act="share">
        <Share2 className="size-4" aria-hidden />
        {t("media.share")}
      </button>
      {canSend ? (
        <button type="button" className={row} onClick={() => actions.send([item.id])} data-act="send" data-send-chat={item.id}>
          <MessageSquareShare className="size-4" aria-hidden />
          {t("chatui.pick.send_chat")}
        </button>
      ) : null}
    </>
  );
}
