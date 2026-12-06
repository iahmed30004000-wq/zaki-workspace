"use client";

import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { apiGet, apiPost, ApiError } from "@/lib/api-client";
import { fmtDateTime, fmtNumber } from "@/lib/format";
import { useI18n } from "@/lib/i18n";
import { useToast } from "@/components/ui/toast";
import { Button } from "@/components/ui/button";
import { Modal } from "@/components/ui/modal";
import type { ChatCounts, DoneMerge, MergeItem, MergeOverview } from "@/server/chat/dm-merge-admin";

type T = (key: string, vars?: Record<string, string | number>) => string;

const pairKey = (i: MergeItem) => `${i.keeper.id}:${i.twin.id}`;

function Counts({ t, who, c }: { t: T; who: string; c: ChatCounts }) {
  const parts = [
    t("dmmerge.count.messages", { n: fmtNumber(c.liveMessages) }),
    c.attachments ? t("dmmerge.count.attachments", { n: fmtNumber(c.attachments) }) : null,
    c.pinnedMessages ? t("dmmerge.count.pinned", { n: fmtNumber(c.pinnedMessages) }) : null,
    c.calls ? t("dmmerge.count.calls", { n: fmtNumber(c.calls) }) : null,
    c.scheduled ? t("dmmerge.count.scheduled", { n: fmtNumber(c.scheduled) }) : null,
    c.hasBoard ? t("dmmerge.count.board") : null,
  ].filter(Boolean);
  return (
    <p className="text-xs leading-6 text-fg-muted" data-dm-chat={c.id}>
      <span className="font-semibold text-fg">{who}</span> · {t("dmmerge.space", { name: c.space })} · {t("dmmerge.created", { date: fmtDateTime(c.createdAt) })} · {parts.join(" · ")}
    </p>
  );
}

/**
 * The list of the screen: one row per twin, thin dividers, numbers only. It draws what it is given and calls back; the container below talks to the server.
 * Every press that writes (`ادمج`, `رجّع`) goes through a confirmation; `جرّب` writes nothing.
 */
export function DmMergeList({
  t,
  data,
  busy,
  tried,
  onTry,
  onMerge,
  onUndo,
}: {
  t: T;
  data: MergeOverview;
  busy: string | null;
  tried: Record<string, true>;
  onTry: (i: MergeItem) => void;
  onMerge: (i: MergeItem) => void;
  onUndo: (d: DoneMerge) => void;
}) {
  const bk = data.backup;
  return (
    <div className="space-y-5" data-testid="dm-merge">
      <p className="text-sm leading-6 text-fg-muted">{t("dmmerge.hint")}</p>
      <div className="space-y-1 rounded-lg bg-surface-1 p-3 text-xs leading-6" data-dm-backup={bk.freshness}>
        <p className={bk.freshness === "fresh" ? "text-ok" : "text-warn"}>{bk.lastSuccessAt ? t(bk.freshness === "fresh" ? "dmmerge.backup.fresh" : "dmmerge.backup.stale", { date: fmtDateTime(bk.lastSuccessAt) }) : t("dmmerge.backup.never")}</p>
        {bk.freshness !== "fresh" ? <p>{t("dmmerge.backup.fix")}</p> : null}
        <p className="text-fg-muted">{t("dmmerge.record_note")}</p>
      </div>

      {data.items.length === 0 ? (
        <p className="rounded-lg bg-surface-1 p-4 text-sm text-fg-muted" data-dm-empty>
          {t("dmmerge.empty")}
        </p>
      ) : (
        <ul className="divide-y divide-border" data-dm-items>
          {data.items.map((i) => {
            const key = pairKey(i);
            const a = i.people[0]?.name ?? "؟";
            const b = i.people[1]?.name ?? "؟";
            const blocked = i.blockers.length > 0;
            const working = busy === key;
            return (
              <li key={key} className="space-y-2 py-4" data-dm-pair={key}>
                <h3 className="text-sm font-semibold">{t("dmmerge.pair", { a, b })}</h3>
                <Counts t={t} who={t("dmmerge.keeper")} c={i.keeper} />
                <Counts t={t} who={t("dmmerge.twin")} c={i.twin} />
                <p className="text-xs font-medium">{t("dmmerge.after", { n: fmtNumber(i.keeper.liveMessages + i.twin.liveMessages) })}</p>
                <ul className="space-y-0.5 text-xs text-fg-muted">
                  {i.people.map((p) => (
                    <li key={p.name}>
                      {t("dmmerge.unread", { name: p.name, a: fmtNumber(p.unreadKeeper), b: fmtNumber(p.unreadTwin), c: fmtNumber(p.unreadAfter) })}
                      {p.notes.length ? ` · ${p.notes.map((n) => t(n)).join(" ")}` : ""}
                    </li>
                  ))}
                </ul>
                <p className="text-xs text-fg-muted">{t("dmmerge.rewrites", { orders: fmtNumber(i.rewrites.orders), prefs: fmtNumber(i.rewrites.prefs), notifications: fmtNumber(i.rewrites.notifications) })}</p>
                {blocked ? (
                  <div className="rounded-lg border border-warn/40 bg-warn/10 p-2 text-xs leading-6 text-warn" data-dm-blocked role="status">
                    <p className="font-semibold">⚠️ {t("dmmerge.blocked_title")}</p>
                    <ul>
                      {i.blockers.map((k) => (
                        <li key={k}>{t(k)}</li>
                      ))}
                    </ul>
                  </div>
                ) : null}
                {tried[key] ? (
                  <p className="text-xs text-ok" role="status" data-dm-tried>
                    {t("dmmerge.tried")}
                  </p>
                ) : null}
                <div className="flex flex-wrap gap-2 pt-1">
                  <Button size="sm" variant="secondary" onClick={() => onTry(i)} disabled={busy !== null} data-dm-try>
                    {working ? t("dmmerge.trying") : t("dmmerge.try")}
                  </Button>
                  <Button size="sm" onClick={() => onMerge(i)} disabled={busy !== null || blocked} data-dm-merge>
                    {t("dmmerge.merge")}
                  </Button>
                </div>
              </li>
            );
          })}
        </ul>
      )}

      <section className="space-y-2" aria-label={t("dmmerge.done_title")}>
        <h2 className="text-sm font-semibold">{t("dmmerge.done_title")}</h2>
        {data.done.length === 0 ? (
          <p className="text-xs text-fg-muted">{t("dmmerge.done_none")}</p>
        ) : (
          <ul className="divide-y divide-border" data-dm-done>
            {data.done.map((d) => (
              <li key={d.auditId} className="flex flex-wrap items-center justify-between gap-2 py-3" data-dm-done-row={d.auditId}>
                <div className="space-y-0.5 text-xs leading-6">
                  <p>{t("dmmerge.done_line", { date: fmtDateTime(d.at), a: d.people[0] ?? "؟", b: d.people[1] ?? "؟", n: fmtNumber(d.moved.messages) })}</p>
                  {d.by ? <p className="text-fg-muted">{t("dmmerge.done_by", { name: d.by })}</p> : null}
                  {d.undone ? <p className="text-fg-muted">{t("dmmerge.done_undone")}</p> : null}
                </div>
                {d.undone ? null : (
                  <Button size="sm" variant="secondary" onClick={() => onUndo(d)} disabled={busy !== null} data-dm-undo>
                    {busy === d.auditId ? t("dmmerge.undoing") : t("dmmerge.undo")}
                  </Button>
                )}
              </li>
            ))}
          </ul>
        )}
      </section>
    </div>
  );
}

/** The owner's screen: loads the overview and runs the four buttons. */
export function DmMergeScreen() {
  const { t } = useI18n();
  const { toast } = useToast();
  const qc = useQueryClient();
  const [busy, setBusy] = useState<string | null>(null);
  const [tried, setTried] = useState<Record<string, true>>({});
  const [confirmMerge, setConfirmMerge] = useState<MergeItem | null>(null);
  const [confirmUndo, setConfirmUndo] = useState<DoneMerge | null>(null);

  const overview = useQuery({ queryKey: ["dm-merge"], queryFn: () => apiGet<MergeOverview>("/api/chat/dm-merge") });
  const refresh = () => qc.invalidateQueries({ queryKey: ["dm-merge"] });

  const failed = (err: unknown) => {
    const issues = err instanceof ApiError && Array.isArray(err.details) ? (err.details as Array<{ message?: string }>).map((i) => i.message ?? "").filter(Boolean) : [];
    const key = issues[0] ?? (err instanceof ApiError ? (err.messageKey ?? err.code) : "common.error");
    const plain = t(key);
    toast(plain === key ? t("common.error") : plain, "error");
  };

  const run = useMutation({
    mutationFn: async (job: { key: string; call: () => Promise<string | null> }) => {
      setBusy(job.key);
      return job.call();
    },
    onSuccess: (message) => {
      if (message) toast(message, "success");
    },
    onError: failed,
    onSettled: () => {
      setBusy(null);
      void refresh();
    },
  });

  const tryOne = (i: MergeItem) =>
    run.mutate({
      key: pairKey(i),
      call: async () => {
        await apiPost("/api/chat/dm-merge/try", { keeperId: i.keeper.id, twinId: i.twin.id });
        setTried((s) => ({ ...s, [pairKey(i)]: true }));
        return null;
      },
    });

  const mergeOne = (i: MergeItem) =>
    run.mutate({
      key: pairKey(i),
      call: async () => {
        const r = await apiPost<{ moved: number }>("/api/chat/dm-merge/apply", { keeperId: i.keeper.id, twinId: i.twin.id });
        return t("dmmerge.merged", { n: fmtNumber(r.moved) });
      },
    });

  const undoOne = (d: DoneMerge) =>
    run.mutate({
      key: d.auditId,
      call: async () => {
        const r = await apiPost<{ moved: number }>("/api/chat/dm-merge/undo", { auditId: d.auditId });
        return t("dmmerge.undone_ok", { n: fmtNumber(r.moved) });
      },
    });

  if (overview.isLoading) return <p className="p-4 text-sm text-fg-muted">{t("dmmerge.loading")}</p>;
  if (overview.isError || !overview.data) return <p className="p-4 text-sm text-danger">{t("common.error")}</p>;

  const names = (i: MergeItem) => ({ a: i.people[0]?.name ?? "؟", b: i.people[1]?.name ?? "؟" });
  return (
    <>
      <DmMergeList t={t} data={overview.data} busy={busy} tried={tried} onTry={tryOne} onMerge={setConfirmMerge} onUndo={setConfirmUndo} />
      <Modal open={confirmMerge !== null} onClose={() => setConfirmMerge(null)} title={confirmMerge ? t("dmmerge.merge_confirm_title", names(confirmMerge)) : ""}>
        {confirmMerge ? (
          <div className="space-y-3">
            <p className="text-sm leading-6">{t("dmmerge.merge_confirm", { n: fmtNumber(confirmMerge.twin.liveMessages) })}</p>
            <div className="flex justify-end gap-2">
              <Button variant="ghost" size="sm" onClick={() => setConfirmMerge(null)}>
                {t("dmmerge.cancel")}
              </Button>
              <Button
                size="sm"
                data-dm-merge-yes
                onClick={() => {
                  const i = confirmMerge;
                  setConfirmMerge(null);
                  mergeOne(i);
                }}
              >
                {t("dmmerge.merge_yes")}
              </Button>
            </div>
          </div>
        ) : null}
      </Modal>
      <Modal open={confirmUndo !== null} onClose={() => setConfirmUndo(null)} title={confirmUndo ? t("dmmerge.undo_confirm_title", { a: confirmUndo.people[0] ?? "؟", b: confirmUndo.people[1] ?? "؟" }) : ""}>
        {confirmUndo ? (
          <div className="space-y-3">
            <p className="text-sm leading-6">{t("dmmerge.undo_confirm")}</p>
            <div className="flex justify-end gap-2">
              <Button variant="ghost" size="sm" onClick={() => setConfirmUndo(null)}>
                {t("dmmerge.cancel")}
              </Button>
              <Button
                size="sm"
                variant="danger"
                data-dm-undo-yes
                onClick={() => {
                  const d = confirmUndo;
                  setConfirmUndo(null);
                  undoOne(d);
                }}
              >
                {t("dmmerge.undo_yes")}
              </Button>
            </div>
          </div>
        ) : null}
      </Modal>
    </>
  );
}
