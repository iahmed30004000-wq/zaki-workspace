"use client";

import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { BellRing } from "lucide-react";
import { apiDelete, apiGet, apiPut, ApiError } from "@/lib/api-client";
import { useI18n } from "@/lib/i18n";
import { useToast } from "@/components/ui/toast";
import { Button } from "@/components/ui/button";
import { Textarea } from "@/components/ui/textarea";

/** The two apps of the push project and the secret of the release: names the owner types into the push service's own pages, never translated. */
const APP_IDS = ["io.zakiai.workspace", "io.zakiai.workspace.next"] as const;
const FILE_NAME = "google-services.json";
const SECRET_NAME = "FIREBASE_GOOGLE_SERVICES_JSON";

interface Status {
  connected: boolean;
  projectId: string | null;
  clientEmail: string | null;
}

/**
 * «تنبيهات الجوال» (src/server/calls/phone-push.ts), under «التكاملات»: the company's push key, pasted here and never anywhere else. The key is write-only (the screen
 * shows the project's name and the service account's address, never the key). The steps the owner does once on the push service's side are written on the card itself.
 * Without a key every call and notification still reaches the live line and the browsers; only a CLOSED phone app is not woken.
 */
export function MobilePushCard() {
  const { t } = useI18n();
  const { toast } = useToast();
  const qc = useQueryClient();
  const status = useQuery({
    queryKey: ["mobile-push"],
    queryFn: () => apiGet<{ status: Status }>("/api/integrations/mobile-push"),
  });
  const [text, setText] = useState("");
  const [replacing, setReplacing] = useState(false);

  const save = useMutation({
    mutationFn: () =>
      apiPut<{ status: Status }>("/api/integrations/mobile-push", {
        serviceAccount: text.trim(),
      }),
    onSuccess: () => {
      setText("");
      setReplacing(false);
      toast(t("mobilepush.saved"), "success");
      qc.invalidateQueries({ queryKey: ["mobile-push"] });
    },
    onError: (err) => toast(errText(err, t), "error"),
  });

  const remove = useMutation({
    mutationFn: () => apiDelete("/api/integrations/mobile-push"),
    onSuccess: () => {
      toast(t("mobilepush.removed"), "success");
      qc.invalidateQueries({ queryKey: ["mobile-push"] });
    },
    onError: (err) => toast(errText(err, t), "error"),
  });

  const current = status.data?.status;
  const connected = Boolean(current?.connected);
  const showForm = !connected || replacing;

  return (
    <section
      className="space-y-4 rounded-[14px] bg-surface-1 p-5"
      aria-labelledby="mobilepush-title"
      data-testid="mobile-push-card"
    >
      <div className="flex items-center gap-2">
        <span className="grid size-9 place-items-center rounded-lg bg-accent/10 text-accent">
          <BellRing className="size-5" />
        </span>
        <div>
          <h2 id="mobilepush-title" className="text-sm font-semibold">
            {t("mobilepush.title")}
          </h2>
          <p className="text-xs text-muted">{t("mobilepush.subtitle")}</p>
        </div>
      </div>

      {status.isError ? (
        <p className="text-xs text-danger">{t("common.error")}</p>
      ) : null}

      {connected ? (
        <div
          className="space-y-1 rounded-lg border border-ok/40 bg-ok/10 p-3 text-xs leading-6"
          role="status"
        >
          <p className="font-medium text-ok">{t("mobilepush.connected")}</p>
          {current?.projectId ? (
            <p>
              {t("mobilepush.project")}:{" "}
              <bdi dir="ltr">{current.projectId}</bdi>
            </p>
          ) : null}
          {current?.clientEmail ? (
            <p>
              {t("mobilepush.account")}:{" "}
              <bdi dir="ltr">{current.clientEmail}</bdi>
            </p>
          ) : null}
        </div>
      ) : (
        <div className="space-y-1 rounded-lg border border-warn/40 bg-warn/10 p-3 text-xs leading-6">
          <p className="text-warn">{t("mobilepush.off.warn")}</p>
          <p>{t("mobilepush.off.fix")}</p>
        </div>
      )}

      {showForm ? (
        <>
          <ol className="list-decimal space-y-2 ps-5 text-sm leading-7">
            <li>{t("mobilepush.step1")}</li>
            <li>
              {t("mobilepush.step2")}{" "}
              {APP_IDS.map((id) => (
                <code
                  key={id}
                  dir="ltr"
                  className="mx-1 inline-block rounded bg-surface-2 px-1.5 font-mono text-xs"
                >
                  {id}
                </code>
              ))}
            </li>
            <li>
              {t("mobilepush.step3")}{" "}
              <code
                dir="ltr"
                className="mx-1 inline-block rounded bg-surface-2 px-1.5 font-mono text-xs"
              >
                {FILE_NAME}
              </code>
              . {t("mobilepush.step3b")}{" "}
              <code
                dir="ltr"
                className="mx-1 inline-block rounded bg-surface-2 px-1.5 font-mono text-xs"
              >
                {SECRET_NAME}
              </code>
            </li>
            <li>{t("mobilepush.step4")}</li>
          </ol>
          <div className="space-y-2">
            <label htmlFor="mobilepush-key" className="text-xs font-medium">
              {t("mobilepush.paste")}
            </label>
            <Textarea
              id="mobilepush-key"
              dir="ltr"
              rows={6}
              value={text}
              onChange={(e) => setText(e.target.value)}
              autoComplete="off"
              spellCheck={false}
              className="font-mono text-xs"
              data-testid="mobile-push-key"
            />
            <p className="text-xs text-muted">{t("mobilepush.writeonly")}</p>
            <div className="flex flex-wrap gap-2">
              <Button
                type="button"
                disabled={text.trim().length < 50 || save.isPending}
                onClick={() => save.mutate()}
              >
                {t("mobilepush.save")}
              </Button>
              {replacing ? (
                <Button
                  type="button"
                  variant="secondary"
                  onClick={() => {
                    setReplacing(false);
                    setText("");
                  }}
                >
                  {t("common.cancel")}
                </Button>
              ) : null}
            </div>
          </div>
        </>
      ) : (
        <div className="flex flex-wrap gap-2">
          <Button
            type="button"
            variant="secondary"
            onClick={() => setReplacing(true)}
          >
            {t("mobilepush.replace")}
          </Button>
          <Button
            type="button"
            variant="danger"
            disabled={remove.isPending}
            onClick={() => {
              if (window.confirm(t("mobilepush.remove_confirm")))
                remove.mutate();
            }}
          >
            {t("mobilepush.remove")}
          </Button>
        </div>
      )}
    </section>
  );
}

function errText(err: unknown, t: (key: string) => string): string {
  if (err instanceof ApiError) {
    for (const key of [err.messageKey, err.code]) {
      if (!key) continue;
      const mapped = t(key);
      if (mapped !== key) return mapped;
    }
  }
  return t("common.error");
}
