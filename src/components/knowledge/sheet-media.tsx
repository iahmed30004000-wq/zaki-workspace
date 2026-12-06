"use client";

import { useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { CheckSquare, ChevronDown } from "lucide-react";
import { apiGet } from "@/lib/api-client";
import { useI18n } from "@/lib/i18n";
import { useToast } from "@/components/ui/toast";
import { Button } from "@/components/ui/button";
import { sendableFeedbackIds } from "@/lib/chat/v2/feedback/feedback-model";
import { layoutCollage, MAX_PICTURES, MIN_PICTURES } from "@/lib/cards/collage-layout";
import { copyImage, downloadBlob, loadImage, renderCollagePage, safeFileName, shareFiles } from "@/lib/cards/media-client";
import type { DisplayDefaults } from "@/lib/knowledge/display";
import { chosenInOrder, selectActions, toggleSelected } from "@/lib/knowledge/select-mode";
import type { MediaListDTO } from "@/server/services/knowledge-media";
import { FeedbackDisplay } from "./display/feedback-display";
import { Lightbox } from "./display/lightbox";
import { CurrentPictureActions, useMediaActions } from "./display/media-actions";
import { ModeSwitcher } from "./display/mode-switcher";
import { PhotosDisplay } from "./display/photos-display";
import { useDisplayMode } from "./display/use-display-mode";

const btn = "inline-flex min-h-9 items-center rounded-lg border border-border px-3 text-xs hover:bg-surface-2 disabled:opacity-60";

/** The pictures of one sheet, asked for once and shared by the photos on top and the feedback at the bottom (the same query key as the editor's). */
export function useSheetMedia(cardId: string) {
  return useQuery({ queryKey: ["sheet-media", cardId], queryFn: () => apiGet<MediaListDTO>(`/api/knowledge/${encodeURIComponent(cardId)}/media`), retry: false });
}

/**
 * The product photos at the TOP of a sheet's reading view (Q1.4): «كبيرة + شريط» unless the person or the owner chose another look; a tap opens the
 * full-screen viewer. Only reading: adding, ordering, the cover and removing are the editor's («تعديل»).
 */
export function SheetPhotos({ cardId, productName, userId, display }: { cardId: string; productName: string; userId: string; display: DisplayDefaults }) {
  const { t } = useI18n();
  const q = useSheetMedia(cardId);
  const { mode, setMode } = useDisplayMode("photos", userId, display);
  const actions = useMediaActions(cardId, productName);
  const [open, setOpen] = useState<number | null>(null);
  const items = q.data?.gallery ?? [];
  if (items.length === 0) return null;

  return (
    <section aria-label={t("media.photos")} className="space-y-2" data-sheet-photos>
      {items.length > 1 ? (
        <div className="flex justify-end">
          <ModeSwitcher place="photos" mode={mode} onChange={setMode} />
        </div>
      ) : null}
      <PhotosDisplay items={items} mode={items.length > 1 ? mode : "big"} productName={productName} onOpen={setOpen} />
      {open !== null ? (
        <Lightbox
          label={t("knowledge.lb.label")}
          items={items.map((p, i) => ({ id: p.id, url: p.url, alt: p.caption || t("media.photo_of", { n: String(i + 1), name: productName }) }))}
          index={open}
          onIndex={setOpen}
          onClose={() => setOpen(null)}
          actions={(i) => <CurrentPictureActions item={items[i]!} index={i} productName={productName} actions={actions} canSend />}
        />
      ) : null}
      {actions.picker}
    </section>
  );
}

/**
 * «آراء الزباين (N)» at the very END of a sheet's reading view (Q1.4), folded like the template's sections. Inside: the look switcher, «نقّي» (select mode: tick
 * several, then download them one by one or make ONE picture of them), and the chosen display. Only what a reader may see is shown here — the approved items
 * (with the customer's consent); the review tools (consent, approve, remove, add) are in the sheet's edit mode, never in this view.
 */
export function SheetFeedback({ cardId, productName, userId, display }: { cardId: string; productName: string; userId: string; display: DisplayDefaults }) {
  const { t } = useI18n();
  const { toast } = useToast();
  const q = useSheetMedia(cardId);
  const { mode, setMode } = useDisplayMode("feedback", userId, display);
  const actions = useMediaActions(cardId, productName);
  const [folded, setFolded] = useState(true);
  const [selecting, setSelecting] = useState(false);
  const [selected, setSelected] = useState<string[]>([]);
  const [view, setView] = useState<number | null>(null);
  const [busy, setBusy] = useState(false);
  const [merged, setMerged] = useState<{ blobs: Blob[]; urls: string[] } | null>(null);

  const all = q.data?.feedback ?? [];
  // the reading view shows only what a reader sees: an editor's list also holds the ones still waiting (they are in «تعديل»)
  const items = all.filter((f) => !f.state || f.state.approved);
  const pending = all.length - items.length;
  if (items.length === 0 && pending === 0) return null;

  const chosen = chosenInOrder(items, selected);
  const bar = selectActions(chosen.length);

  async function makeCollage() {
    if (!bar.collage) return;
    setBusy(true);
    try {
      const images = await Promise.all(chosen.map((c) => loadImage(c.url)));
      const out = layoutCollage(images.map((i) => ({ width: i.naturalWidth, height: i.naturalHeight })), { caption: productName });
      const blobs = await Promise.all(out.pages.map((p) => renderCollagePage(p, images)));
      setMerged((old) => {
        old?.urls.forEach((u) => URL.revokeObjectURL(u));
        return { blobs, urls: blobs.map((b) => URL.createObjectURL(b)) };
      });
    } catch {
      toast(t("common.error"), "error");
    } finally {
      setBusy(false);
    }
  }
  const stopSelecting = () => {
    setSelecting(false);
    setSelected([]);
  };

  return (
    <section className="rounded-[14px] bg-surface-1" aria-label={t("media.feedback")} data-sheet-feedback>
      <button type="button" className="flex w-full items-center justify-between p-3 text-sm font-semibold" onClick={() => setFolded((v) => !v)} aria-expanded={!folded} data-feedback-toggle>
        {t("knowledge.feedback_title", { n: String(items.length) })}
        <ChevronDown className={`size-4 transition-transform ${folded ? "" : "rotate-180"}`} aria-hidden />
      </button>
      {!folded ? (
        <div className="space-y-3 border-t border-border p-3">
          {pending > 0 ? <p className="text-xs text-warn">{t("media.pending_note", { n: String(pending) })}</p> : null}
          {items.length > 0 ? (
            <>
              <div className="flex flex-wrap items-center justify-between gap-2">
                <ModeSwitcher place="feedback" mode={mode} onChange={setMode} />
                <Button type="button" size="sm" variant={selecting ? "tonal" : "secondary"} aria-pressed={selecting} onClick={() => (selecting ? stopSelecting() : setSelecting(true))} data-select-toggle>
                  <CheckSquare className="me-1 size-4" aria-hidden />
                  {t(selecting ? "knowledge.select.stop" : "knowledge.select.start")}
                </Button>
              </div>
              {selecting ? (
                <div className="flex flex-wrap items-center gap-2" data-feedback-actions>
                  <span className="text-xs text-muted">{t("media.selected").replace("{n}", String(chosen.length))}</span>
                  <button type="button" className={btn} disabled={!bar.oneByOne} onClick={() => void actions.downloadAll(chosen)} data-act-download-all>{t("media.one_by_one")}</button>
                  <button type="button" className={btn} disabled={busy || !bar.collage} onClick={() => void makeCollage()} data-act-collage>{t("media.merge")}</button>
                  {sendableFeedbackIds(chosen).length > 0 ? <button type="button" className={btn} onClick={() => actions.send(sendableFeedbackIds(chosen))} data-send-chat-chosen>{t("chatui.pick.send_chosen")}</button> : null}
                  {bar.collageHint === "min" ? <span className="text-xs text-muted">{t("media.merge_min")}</span> : null}
                  {bar.collageHint === "max" ? <span className="text-xs text-warn">{`${MIN_PICTURES}–${MAX_PICTURES}`}</span> : null}
                </div>
              ) : null}
              <FeedbackDisplay items={items} mode={mode} selecting={selecting} selected={selected} onToggle={(id) => setSelected((s) => toggleSelected(s, id))} onOpen={setView} />
            </>
          ) : null}

          {merged ? (
            <div className="space-y-2 rounded-lg border border-border p-2" data-collage-preview>
              <p className="text-xs font-semibold">{t("media.preview")}</p>
              {merged.urls.map((u, i) => (
                <div key={u} className="space-y-1">
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img src={u} alt={t("media.preview")} className="max-h-72 rounded border border-border" />
                  <div className="flex flex-wrap gap-1">
                    <button type="button" className={btn} onClick={() => downloadBlob(merged.blobs[i]!, safeFileName(`آراء-${productName}${merged.blobs.length > 1 ? ` ${i + 1}` : ""}`, "jpg"))}>{t("media.download")}</button>
                    <button type="button" className={btn} onClick={() => void copyImage(merged.blobs[i]!, safeFileName(`آراء-${productName}`, "jpg")).then((r) => toast(t(r === "copied" ? "media.copied" : "media.copy_downloaded"), "success"))}>{t("media.copy")}</button>
                    <button type="button" className={btn} onClick={() => void shareFiles([new File([merged.blobs[i]!], safeFileName(`آراء-${productName}`, "jpg"), { type: "image/jpeg" })], productName).then((ok) => { if (!ok) downloadBlob(merged.blobs[i]!, safeFileName(`آراء-${productName}`, "jpg")); })}>{t("media.share")}</button>
                  </div>
                </div>
              ))}
              <button type="button" className={btn} onClick={() => { merged.urls.forEach((u) => URL.revokeObjectURL(u)); setMerged(null); }}>{t("media.close")}</button>
            </div>
          ) : null}
        </div>
      ) : null}
      {view !== null ? (
        <Lightbox
          label={t("knowledge.lb.label")}
          items={items.map((f, i) => ({ id: f.id, url: f.url, alt: f.caption || t("media.feedback_n", { n: String(i + 1) }) }))}
          index={view}
          onIndex={setView}
          onClose={() => setView(null)}
          actions={(i) => <CurrentPictureActions item={items[i]!} index={i} productName={productName} actions={actions} canSend={sendableFeedbackIds([items[i]!]).length > 0} />}
        />
      ) : null}
      {actions.picker}
    </section>
  );
}
