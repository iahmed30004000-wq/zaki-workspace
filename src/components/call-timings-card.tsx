"use client";

import { useEffect, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { PhoneOutgoing } from "lucide-react";
import { apiGet, apiPut, ApiError } from "@/lib/api-client";
import { useI18n } from "@/lib/i18n";
import { useToast } from "@/components/ui/toast";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";

interface Answer {
  timings: { ringSeconds: number; reachSeconds: number };
  defaults: { ringSeconds: number; reachSeconds: number };
  bounds: { ringSeconds: { min: number; max: number }; reachSeconds: { min: number; max: number } };
}

/**
 * «مهلة الرنين» (src/server/calls/ring-state.ts), under «التكاملات»: the company's own two numbers for a private call — how long it rings before it reads «ما رد», and how
 * long it may stay «عم يتصل…» before it reads «مش متصل هلق». Whoever holds «integrations.manage»; the route decides again and audits the change.
 */
export function CallTimingsCard() {
  const { t } = useI18n();
  const { toast } = useToast();
  const qc = useQueryClient();
  const q = useQuery({ queryKey: ["call-timings"], queryFn: () => apiGet<Answer>("/api/integrations/call-timings") });
  const [ring, setRing] = useState("");
  const [reach, setReach] = useState("");
  useEffect(() => {
    if (q.data) {
      setRing(String(q.data.timings.ringSeconds));
      setReach(String(q.data.timings.reachSeconds));
    }
  }, [q.data]);

  const b = q.data?.bounds;
  const ringN = Number(ring);
  const reachN = Number(reach);
  const valid = !!b && Number.isInteger(ringN) && Number.isInteger(reachN) && ringN >= b.ringSeconds.min && ringN <= b.ringSeconds.max && reachN >= b.reachSeconds.min && reachN <= b.reachSeconds.max;

  const save = useMutation({
    mutationFn: () => apiPut("/api/integrations/call-timings", { ringSeconds: ringN, reachSeconds: reachN }),
    onSuccess: () => {
      toast(t("calltimings.saved"), "success");
      qc.invalidateQueries({ queryKey: ["call-timings"] });
    },
    onError: (err) => toast(err instanceof ApiError && err.messageKey && t(err.messageKey) !== err.messageKey ? t(err.messageKey) : t("common.error"), "error"),
  });

  return (
    <section className="space-y-4 rounded-[14px] bg-surface-1 p-5" aria-labelledby="calltimings-title" data-testid="call-timings-card">
      <div className="flex items-center gap-2">
        <span className="grid size-9 place-items-center rounded-lg bg-accent/10 text-accent">
          <PhoneOutgoing className="size-5" />
        </span>
        <div>
          <h2 id="calltimings-title" className="text-sm font-semibold">
            {t("calltimings.title")}
          </h2>
          <p className="text-xs text-muted">{t("calltimings.subtitle")}</p>
        </div>
      </div>
      {q.isError ? <p className="text-xs text-danger">{t("common.error")}</p> : null}
      <div className="grid gap-3 sm:grid-cols-2">
        <label className="space-y-1 text-xs font-medium">
          {t("calltimings.ring")}
          <Input type="number" inputMode="numeric" min={b?.ringSeconds.min} max={b?.ringSeconds.max} value={ring} onChange={(e) => setRing(e.target.value)} data-testid="call-timings-ring" />
          {b ? <span className="block font-normal text-muted">{t("calltimings.range", { min: b.ringSeconds.min, max: b.ringSeconds.max })}</span> : null}
        </label>
        <label className="space-y-1 text-xs font-medium">
          {t("calltimings.reach")}
          <Input type="number" inputMode="numeric" min={b?.reachSeconds.min} max={b?.reachSeconds.max} value={reach} onChange={(e) => setReach(e.target.value)} data-testid="call-timings-reach" />
          {b ? <span className="block font-normal text-muted">{t("calltimings.range", { min: b.reachSeconds.min, max: b.reachSeconds.max })}</span> : null}
        </label>
      </div>
      <Button type="button" disabled={!valid || save.isPending} onClick={() => save.mutate()}>
        {t("calltimings.save")}
      </Button>
    </section>
  );
}
