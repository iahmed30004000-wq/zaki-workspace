"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { useQueryClient } from "@tanstack/react-query";
import { Button } from "@/components/ui/button";
import { Modal } from "@/components/ui/modal";
import { useI18n } from "@/lib/i18n";
import { useToast } from "@/components/ui/toast";
import { cn } from "@/lib/utils";

/** The small «🔒 خاصة» mark of a private space, drawn only for somebody who can see the space (the server sends the flag to nobody else). */
export function PrivateSpaceLabel({ className }: { className?: string }) {
  const { t } = useI18n();
  return (
    <span data-space-private className={cn("shrink-0 rounded-full border border-border bg-surface-2 px-2 py-0.5 text-xs font-semibold text-fg-muted", className)}>
      {t("privspace.label")}
    </span>
  );
}

/**
 * «مساحة خاصة» — the switch of one space. The server draws it for the company's PRIMARY owner only, and `PUT
 * /api/workspaces/[id]/privacy` refuses everybody else. Both directions ask first, with the ⚠️ of what changes and its 🔧.
 */
export function SpacePrivacySwitch({ spaceId, name, on }: { spaceId: string; name: string; on: boolean }) {
  const { t } = useI18n();
  const { toast } = useToast();
  const router = useRouter();
  const qc = useQueryClient();
  const [value, setValue] = useState(on);
  const [asking, setAsking] = useState(false);
  const [busy, setBusy] = useState(false);

  async function apply() {
    if (busy) return;
    setBusy(true);
    const next = !value;
    const r = await fetch(`/api/workspaces/${encodeURIComponent(spaceId)}/privacy`, { method: "PUT", headers: { "content-type": "application/json" }, body: JSON.stringify({ private: next }) }).catch(() => null);
    setBusy(false);
    if (!r?.ok) return toast(t("common.error"), "error");
    setValue(next);
    setAsking(false);
    toast(t(next ? "privspace.on" : "privspace.off"), "success");
    // the switcher lists the spaces (client-fetched), the page is drawn by the server
    void qc.invalidateQueries({ queryKey: ["orgs"] });
    router.refresh();
  }

  const warning = value ? "privspace.risk_off" : "privspace.risk_on";
  const fix = value ? "privspace.fix_off" : "privspace.fix_on";

  return (
    <div data-space-privacy={value ? "on" : "off"} className="space-y-1">
      <div className="flex min-h-11 items-center justify-between gap-3">
        <span className="min-w-0 text-sm font-semibold text-fg">{t("privspace.title")}</span>
        <button
          type="button"
          role="switch"
          aria-checked={value}
          aria-label={`${t("privspace.switch")}: ${name}`}
          onClick={() => setAsking(true)}
          className={cn("relative inline-flex h-7 w-12 shrink-0 items-center rounded-full border border-border transition-colors focus-visible:outline focus-visible:outline-2 focus-visible:outline-accent", value ? "bg-accent" : "bg-surface-2")}
        >
          <span aria-hidden="true" className={cn("inline-block size-5 rounded-full bg-surface-1 shadow transition-[margin]", value ? "ms-6" : "ms-1")} />
        </button>
      </div>
      <p className="text-xs leading-5 text-fg-muted">{t(value ? "privspace.hint_on" : "privspace.hint_off")}</p>
      <Modal open={asking} onClose={() => setAsking(false)} title={`${t("privspace.title")}: ${name}`}>
        <div className="space-y-3">
          <p className="text-sm leading-6 text-fg">⚠️ {t(warning)}</p>
          <p className="text-sm leading-6 text-fg-muted">🔧 {t(fix)}</p>
          <div className="flex justify-end gap-2">
            <Button type="button" variant="ghost" onClick={() => setAsking(false)}>{t("common.cancel")}</Button>
            <Button type="button" disabled={busy} onClick={() => void apply()}>{t(value ? "privspace.confirm_off" : "privspace.confirm_on")}</Button>
          </div>
        </div>
      </Modal>
    </div>
  );
}
