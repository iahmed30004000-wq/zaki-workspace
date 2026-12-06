"use client";

import { useEffect, useRef, useState } from "react";
import { useQueryClient } from "@tanstack/react-query";
import { ArrowDown, ArrowUp, GripVertical, Star } from "lucide-react";
import { apiDelete, apiPut } from "@/lib/api-client";
import { useI18n } from "@/lib/i18n";
import { useToast } from "@/components/ui/toast";
import { coverPicture, type CoverRect } from "@/lib/cards/media-client";
import { moveItem, slotAt } from "@/lib/knowledge/select-mode";
import type { MediaItemDTO } from "@/server/services/knowledge-media";
import { Pic } from "./display/pic";
import { useSheetMedia } from "./sheet-media";

const btn = "inline-flex min-h-9 items-center rounded-lg border border-border px-3 text-xs hover:bg-surface-2 disabled:opacity-60";

async function postForm(url: string, form: FormData): Promise<Response> {
  return fetch(url, { method: "POST", body: form });
}

/**
 * The picture tools of a sheet, in its «تعديل» mode ONLY (Q1.4): add a photo, pick the cover («خليها غلاف»), reorder the photos by dragging (or with the arrows),
 * remove one (the cover moves to the next); and the review of «آراء الزباين»: the customer's consent, the approval, removing, and adding a covered screenshot.
 * The reading view has none of these. Every change here is saved at once.
 */
export function MediaEditor({ cardId, productName }: { cardId: string; productName: string }) {
  const { t } = useI18n();
  const { toast } = useToast();
  const qc = useQueryClient();
  const q = useSheetMedia(cardId);
  const [cover, setCover] = useState<File | null>(null);
  const [order, setOrder] = useState<string[] | null>(null);
  const list = useRef<HTMLUListElement>(null);
  const dragging = useRef<{ id: string; order: string[] } | null>(null);

  const data = q.data;
  const refresh = () => qc.invalidateQueries({ queryKey: ["sheet-media", cardId] });
  useEffect(() => setOrder(null), [data?.gallery.length]);
  if (!data || !data.canEdit) return null;

  const base = `/api/knowledge/${encodeURIComponent(cardId)}`;
  const ids = data.gallery.map((g) => g.id);
  const shown: MediaItemDTO[] = (order ?? ids).map((id) => data.gallery.find((g) => g.id === id)).filter((g): g is MediaItemDTO => !!g);

  async function uploadGallery(file: File) {
    const form = new FormData();
    form.set("role", "GALLERY");
    form.set("file", file);
    const r = await postForm(`${base}/media`, form);
    toast(t(r.ok ? "media.added" : "common.error"), r.ok ? "success" : "error");
    if (r.ok) void refresh();
  }
  async function remove(item: MediaItemDTO) {
    if (!window.confirm(t("media.remove_confirm"))) return;
    try {
      await apiDelete(`${base}/media/${encodeURIComponent(item.id)}`);
      void refresh();
    } catch {
      toast(t("common.error"), "error");
    }
  }
  async function patch(item: MediaItemDTO, body: { consent?: boolean; approve?: boolean; cover?: true }) {
    const r = await fetch(`${base}/media/${encodeURIComponent(item.id)}`, { method: "PATCH", headers: { "content-type": "application/json" }, body: JSON.stringify(body) });
    if (!r.ok) toast(t("common.error"), "error");
    void refresh();
  }
  async function save(next: string[]) {
    try {
      await apiPut(`${base}/media/order`, { ids: next });
    } catch {
      toast(t("common.error"), "error");
    }
    setOrder(null);
    void refresh();
  }

  // ---- drag to reorder (pointer events: it works with a finger too) ----
  const onHandleDown = (e: React.PointerEvent, id: string) => {
    e.preventDefault();
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    dragging.current = { id, order: [...(order ?? ids)] };
  };
  const onHandleMove = (e: React.PointerEvent) => {
    const d = dragging.current;
    const root = list.current;
    if (!d || !root) return;
    const rows = Array.from(root.querySelectorAll<HTMLElement>("[data-row-id]"));
    const mids = rows.map((r) => {
      const b = r.getBoundingClientRect();
      return b.top + b.height / 2;
    });
    const from = d.order.indexOf(d.id);
    const to = slotAt(mids, e.clientY);
    if (to !== from) {
      d.order = moveItem(d.order, from, to);
      setOrder(d.order);
    }
  };
  const onHandleUp = () => {
    const d = dragging.current;
    dragging.current = null;
    if (d && d.order.join() !== ids.join()) void save(d.order);
    else setOrder(null);
  };
  const nudge = (id: string, by: -1 | 1) => {
    const from = ids.indexOf(id);
    const to = from + by;
    if (to < 0 || to >= ids.length) return;
    void save(moveItem(ids, from, to));
  };

  const pending = data.feedback;
  return (
    <section className="space-y-5 rounded-[14px] bg-surface-1 p-3" aria-label={t("media.edit_title")} data-media-editor>
      <p className="text-xs text-muted">{t("media.saved_at_once")}</p>

      <div className="space-y-2">
        <h2 className="text-sm font-semibold">{t("media.photos_title")}</h2>
        {shown.length > 0 ? <p className="text-xs text-muted">{t("media.reorder_hint")}</p> : <p className="text-xs text-muted">{t("media.none")}</p>}
        <ul ref={list} className="space-y-2" data-gallery-editor>
          {shown.map((p, i) => (
            <li key={p.id} data-row-id={p.id} className={`flex items-center gap-2 rounded-lg border p-2 ${dragging.current?.id === p.id ? "border-accent bg-surface-2" : "border-border"}`}>
              <span role="img" aria-label={t("media.drag")} title={t("media.drag")} className="inline-flex size-9 shrink-0 cursor-grab touch-none items-center justify-center rounded-md text-fg-muted hover:bg-surface-2" onPointerDown={(e) => onHandleDown(e, p.id)} onPointerMove={onHandleMove} onPointerUp={onHandleUp} onPointerCancel={onHandleUp} data-drag-handle>
                <GripVertical className="size-4" aria-hidden />
              </span>
              <Pic fileId={p.fileId} alt={p.caption || t("media.photo_of", { n: String(i + 1), name: productName })} width={160} className="size-14 shrink-0 rounded-md" />
              <div className="flex min-w-0 flex-1 flex-wrap items-center gap-1.5">
                {p.isCover ? (
                  <span className="inline-flex items-center gap-1 rounded-full bg-accent/15 px-2 py-0.5 text-xs font-semibold text-accent" data-cover-badge>
                    <Star className="size-3" aria-hidden />
                    {t("knowledge.cover_badge")}
                  </span>
                ) : (
                  <button type="button" className={btn} onClick={() => void patch(p, { cover: true })} data-make-cover>{t("media.make_cover")}</button>
                )}
                <button type="button" className={btn} onClick={() => void remove(p)}>{t("media.remove")}</button>
              </div>
              <div className="flex shrink-0 flex-col">
                <button type="button" className="inline-flex size-7 items-center justify-center rounded text-fg-muted hover:bg-surface-2 disabled:opacity-30" disabled={i === 0} onClick={() => nudge(p.id, -1)} aria-label={t("media.move_earlier")} title={t("media.move_earlier")}>
                  <ArrowUp className="size-4" aria-hidden />
                </button>
                <button type="button" className="inline-flex size-7 items-center justify-center rounded text-fg-muted hover:bg-surface-2 disabled:opacity-30" disabled={i === shown.length - 1} onClick={() => nudge(p.id, 1)} aria-label={t("media.move_later")} title={t("media.move_later")}>
                  <ArrowDown className="size-4" aria-hidden />
                </button>
              </div>
            </li>
          ))}
        </ul>
        <AddPhoto onFile={uploadGallery} label={t("media.add_photo")} />
      </div>

      <div className="space-y-2">
        <h2 className="text-sm font-semibold">{t("media.review_title")}</h2>
        {pending.length === 0 ? <p className="text-xs text-muted">{t("media.feedback_none")}</p> : null}
        <ul className="grid grid-cols-2 gap-3 sm:grid-cols-3" data-feedback-editor>
          {pending.map((f) => (
            <li key={f.id} className="space-y-1.5 rounded-lg border border-border p-2">
              <Pic fileId={f.fileId} alt={t("media.feedback_item")} width={360} fit="contain" className="h-40 w-full rounded-md" />
              {f.state ? (
                <div className="space-y-1 text-xs">
                  <label className="flex items-center gap-1">
                    <input type="checkbox" checked={f.state.consent} onChange={(e) => void patch(f, { consent: e.target.checked })} />
                    {t("media.consent")}
                  </label>
                  {data.canApprove && f.state.consent ? (
                    <button type="button" className={btn} onClick={() => void patch(f, { approve: !f.state!.approved })}>{t(f.state.approved ? "media.unapprove" : "media.approve")}</button>
                  ) : null}
                  {!f.state.approved ? <p className="text-warn">{t("media.not_offered")}</p> : null}
                  <button type="button" className={btn} onClick={() => void remove(f)}>{t("media.remove")}</button>
                </div>
              ) : null}
            </li>
          ))}
        </ul>
        {!cover ? <AddPhoto onFile={(f) => setCover(f)} label={t("media.add_feedback")} /> : null}
        {cover ? (
          <CoverTool
            key={`${cover.name}:${cover.size}:${cover.lastModified}`}
            file={cover}
            onCancel={() => setCover(null)}
            onDone={async (blob, consent) => {
              const form = new FormData();
              form.set("role", "FEEDBACK");
              form.set("covered", "1");
              if (consent) form.set("consent", "1");
              form.set("file", new File([blob], "feedback.jpg", { type: "image/jpeg" }));
              const r = await postForm(`${base}/media`, form);
              toast(t(r.ok ? "media.added" : "common.error"), r.ok ? "success" : "error");
              if (r.ok) {
                setCover(null);
                void refresh();
              }
            }}
          />
        ) : null}
      </div>
    </section>
  );
}

function AddPhoto({ onFile, label }: { onFile: (f: File) => void; label: string }) {
  const ref = useRef<HTMLInputElement>(null);
  return (
    <>
      <input ref={ref} type="file" accept="image/jpeg,image/png,image/webp" className="hidden" onChange={(e) => { const f = e.target.files?.[0]; if (f) onFile(f); e.target.value = ""; }} />
      <button type="button" className={btn} onClick={() => ref.current?.click()}>{label}</button>
    </>
  );
}

/**
 * The cover tool: the chosen picture, and rectangles dragged over the name, the number and the profile picture. «ارفعي» paints them into the pixels in the
 * browser and sends ONLY the covered picture; the original never leaves the phone. The customer's consent is ticked here; an approver approves afterwards.
 */
function CoverTool({ file, onCancel, onDone }: { file: File; onCancel: () => void; onDone: (covered: Blob, consent: boolean) => Promise<void> }) {
  const { t } = useI18n();
  const [url] = useState(() => URL.createObjectURL(file));
  useEffect(() => () => URL.revokeObjectURL(url), [url]);
  const [rects, setRects] = useState<CoverRect[]>([]);
  const [drag, setDrag] = useState<{ x: number; y: number } | null>(null);
  const [now, setNow] = useState<CoverRect | null>(null);
  const [consent, setConsent] = useState(false);
  const [busy, setBusy] = useState(false);
  const box = useRef<HTMLDivElement>(null);

  const point = (e: React.PointerEvent) => {
    const r = box.current!.getBoundingClientRect();
    return { x: Math.min(1, Math.max(0, (e.clientX - r.left) / r.width)), y: Math.min(1, Math.max(0, (e.clientY - r.top) / r.height)) };
  };
  const rectOf = (a: { x: number; y: number }, b: { x: number; y: number }): CoverRect => ({ x: Math.min(a.x, b.x), y: Math.min(a.y, b.y), w: Math.abs(a.x - b.x), h: Math.abs(a.y - b.y) });

  return (
    <div className="space-y-2 rounded-lg border border-warn/40 bg-warn/10 p-2" data-cover-tool>
      <p className="text-xs">{t("media.cover_help")}</p>
      <div ref={box} className="relative inline-block max-w-full touch-none select-none overflow-hidden rounded border border-border"
        onPointerDown={(e) => { box.current?.setPointerCapture(e.pointerId); setDrag(point(e)); setNow(null); }}
        onPointerMove={(e) => { if (drag) setNow(rectOf(drag, point(e))); }}
        onPointerCancel={() => { setDrag(null); setNow(null); }}
        onPointerUp={() => { if (now && now.w > 0.01 && now.h > 0.01) setRects((r) => [...r, now]); setDrag(null); setNow(null); }}>
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src={url} alt="" draggable={false} className="block max-h-96 max-w-full" />
        {[...rects, ...(now ? [now] : [])].map((r, i) => (
          <span key={i} className="absolute" style={{ backgroundColor: "black" /* the colour the exported picture gets, so the preview is the truth */, left: `${r.x * 100}%`, top: `${r.y * 100}%`, width: `${r.w * 100}%`, height: `${r.h * 100}%` }} />
        ))}
      </div>
      <div className="flex flex-wrap items-center gap-2">
        <button type="button" className={btn} disabled={rects.length === 0} onClick={() => setRects((r) => r.slice(0, -1))}>{t("media.cover_undo")}</button>
        <label className="flex items-center gap-1 text-xs"><input type="checkbox" checked={consent} onChange={(e) => setConsent(e.target.checked)} />{t("media.consent")}</label>
      </div>
      <p className="text-xs text-fg-muted">{t("media.cover_note")}</p>
      <div className="flex gap-2">
        <button type="button" className={`${btn} bg-accent text-accent-fg`} disabled={busy || rects.length === 0} onClick={async () => { setBusy(true); try { await onDone(await coverPicture(file, rects), consent); } finally { setBusy(false); } }}>{busy ? "…" : t("media.upload_covered")}</button>
        <button type="button" className={btn} onClick={() => { URL.revokeObjectURL(url); onCancel(); }}>{t("media.cancel")}</button>
      </div>
    </div>
  );
}
