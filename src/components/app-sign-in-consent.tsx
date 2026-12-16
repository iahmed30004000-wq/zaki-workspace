"use client";

import { useState } from "react";
import { DoorShell } from "@/components/theme/door-shell";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { apiPost } from "@/lib/api-client";
import { useI18n } from "@/lib/i18n";
import type { AppSignInAsk } from "@/lib/app-sign-in";

const portOf = (redirect: string) => new URL(redirect).port;

/** The one question of «ادخل من المتصفح». The button is the only filled one; «لا» tells the program too, so it stops waiting. */
export function AppSignInConsent({ name, ask }: { name: string; ask: AppSignInAsk | null }) {
  const { t } = useI18n();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [said, setSaid] = useState<"done" | "denied" | null>(null);

  async function answer(allow: boolean) {
    if (!ask || busy) return;
    setBusy(true);
    setError(null);
    try {
      const res = await apiPost<{ redirectTo: string }>("/api/auth/app-sign-in/approve", { ...ask, allow });
      setSaid(allow ? "done" : "denied");
      window.location.href = res.redirectTo;
    } catch {
      setError(t("appsignin.failed"));
      setBusy(false);
    }
  }

  return (
    <DoorShell width="md">
      <Card className="rounded-2xl p-5 shadow-card sm:p-6">
        <h1 className="text-xl font-semibold text-fg">{t("appsignin.title")}</h1>
        {ask === null ? (
          <p className="mt-3 text-sm text-danger">{t("appsignin.bad_ask")}</p>
        ) : said ? (
          <p className="mt-3 text-sm text-fg-muted">{t(said === "done" ? "appsignin.done" : "appsignin.denied")}</p>
        ) : (
          <>
            <p className="mt-2 text-sm text-fg-muted">{t("appsignin.intro", { name, client: t(`appsignin.client.${ask.client}`) })}</p>
            <p className="mt-2 text-xs text-fg-muted">{t("appsignin.port", { port: portOf(ask.redirect) })}</p>
            <p className="mt-3 text-xs text-warn">{t("appsignin.risk")}</p>
            {error ? <p className="mt-3 text-sm text-danger">{error}</p> : null}
            <div className="mt-4 flex flex-col gap-2 sm:flex-row-reverse">
              <Button type="button" disabled={busy} onClick={() => void answer(true)} className="min-h-11">
                {busy ? t("appsignin.opening") : t("appsignin.open")}
              </Button>
              <Button type="button" variant="ghost" disabled={busy} onClick={() => void answer(false)} className="min-h-11">
                {t("appsignin.deny")}
              </Button>
            </div>
          </>
        )}
      </Card>
    </DoorShell>
  );
}
