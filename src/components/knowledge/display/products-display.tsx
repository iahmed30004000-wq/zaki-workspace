"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { Package } from "lucide-react";
import { fmtMoney } from "@/lib/cards/copy-text";
import { useI18n } from "@/lib/i18n";
import type { ModeOf } from "@/lib/knowledge/display";
import type { SheetListItem } from "@/server/services/knowledge";
import { stockWord } from "../sheet-view";
import { CoverFlow } from "./cover-flow";
import { Pic } from "./pic";

/** The photo of a product, or the quiet placeholder of one that has none (the slot keeps its shape either way). */
function Cover({ s, width, className }: { s: SheetListItem; width: 160 | 360 | 720; className: string }) {
  const { t } = useI18n();
  if (s.coverFileId) return <Pic fileId={s.coverFileId} alt={s.name} width={width} className={className} />;
  return (
    <span className={`flex flex-col items-center justify-center gap-1 bg-surface-2 text-fg-muted ${className}`}>
      <Package className="size-7" aria-hidden />
      <span className="text-xs">{t("knowledge.no_photo")}</span>
    </span>
  );
}

/** The words of a product: name and stock word, category, the one line, the price, the badges, and for an editor what is missing. One place, three looks. */
function Meta({ s, canEdit, centered = false }: { s: SheetListItem; canEdit: boolean; centered?: boolean }) {
  const { t } = useI18n();
  const stock = stockWord(s.stockStatus);
  return (
    <div className={`space-y-1 ${centered ? "text-center" : ""}`}>
      <div className={`flex items-start gap-2 ${centered ? "justify-center" : "justify-between"}`}>
        <span className="text-[15.5px] font-bold">{s.name}</span>
        {stock ? <span className={`shrink-0 rounded-full px-2 py-0.5 text-xs ${stock === "out" ? "bg-danger/15 text-danger" : "bg-ok/15 text-ok"}`}>{t(stock === "out" ? "knowledge.stock.out" : "knowledge.stock.in")}</span> : null}
      </div>
      {s.category ? <p className="text-xs text-muted">{s.category}</p> : null}
      {s.tagline ? <p className="text-sm">{s.tagline}</p> : null}
      <div className={`flex flex-wrap items-center gap-2 text-xs ${centered ? "justify-center" : ""}`}>
        {s.price !== null ? <span className={s.stale ? "text-warn" : ""}>{`${fmtMoney(s.price)} ${s.currency ?? ""}${s.stale ? " ⚠️" : ""}`}</span> : <span className="text-warn">{t("knowledge.no_price_short")}</span>}
        {s.badges.includes("test") ? <span className="rounded-full bg-warn/15 px-2 text-warn">{t("knowledge.badge.test")}</span> : null}
        {s.missing ? <span className="rounded-full bg-danger/15 px-2 text-danger">{t("oms.missing")}</span> : null}
        {canEdit && s.status !== "APPROVED" ? <span className="rounded-full border border-border px-2 text-muted">{t(`cards.status.${s.status}`)}</span> : null}
      </div>
      {s.gaps && s.gaps.length > 0 ? <p className="text-xs text-warn">{`${t("knowledge.lacks")}: ${s.gaps.map((g) => t(`knowledge.gap.${g}`)).join(" · ")}`}</p> : null}
    </div>
  );
}

/**
 * «المنتجات» outside the sheets (Q1.4), in the look the person (or the owner) chose: the 3D cover-flow (the default), a grid of tiles, or a list of small rows.
 * The same words in all three; the flow shows the words of the card in the middle under it, with a plain link, so it can be used with a keyboard and read by a
 * screen reader too.
 */
export function ProductsDisplay({ sheets, mode, canEdit }: { sheets: SheetListItem[]; mode: ModeOf<"products">; canEdit: boolean }) {
  const { t } = useI18n();
  const router = useRouter();
  const [at, setAt] = useState(0);

  if (mode === "flow") {
    const current = sheets[Math.min(at, sheets.length - 1)];
    return (
      <div className="space-y-3" data-products-display="flow">
        <CoverFlow
          count={sheets.length}
          label={t("knowledge.display.products")}
          aspect={0.74}
          autoplayKey="knowledge.autoplay.products"
          onActive={setAt}
          onOpen={(i) => router.push(`/knowledge/${sheets[i]!.id}`)}
          renderCard={(i) => {
            const s = sheets[i]!;
            return (
              <div className="flex size-full flex-col">
                <Cover s={s} width={360} className="min-h-0 flex-1" />
                <div className="space-y-0.5 p-2.5">
                  <p className="truncate text-sm font-bold">{s.name}</p>
                  {s.category ? <p className="truncate text-xs text-muted">{s.category}</p> : null}
                </div>
              </div>
            );
          }}
        />
        {current ? (
          <div className="mx-auto max-w-md space-y-2 text-center">
            <Meta s={current} canEdit={canEdit} centered />
            <Link href={`/knowledge/${current.id}`} className="inline-block rounded-full bg-accent px-4 py-1.5 text-[13px] font-semibold text-accent-fg">
              {t("knowledge.open_sheet")}
            </Link>
          </div>
        ) : null}
      </div>
    );
  }

  if (mode === "list") {
    return (
      <ul className="divide-y divide-border rounded-[14px] bg-surface-1" data-products-display="list">
        {sheets.map((s) => (
          <li key={s.id}>
            <Link href={`/knowledge/${s.id}`} className="flex items-center gap-3 p-2.5 transition-colors hover:bg-surface-2">
              <Cover s={s} width={160} className="size-14 shrink-0 rounded-lg" />
              <span className="min-w-0 flex-1">
                <span className="block truncate text-[15px] font-bold">{s.name}</span>
                <span className="block truncate text-[13px] text-muted">{s.tagline || s.category || ""}</span>
              </span>
              <span className={`shrink-0 text-xs ${s.price === null || s.stale ? "text-warn" : "text-fg-muted"}`}>{s.price !== null ? `${fmtMoney(s.price)} ${s.currency ?? ""}${s.stale ? " ⚠️" : ""}` : t("knowledge.no_price_short")}</span>
            </Link>
          </li>
        ))}
      </ul>
    );
  }

  return (
    <ul className="grid grid-cols-2 gap-3 sm:grid-cols-[repeat(auto-fill,minmax(186px,1fr))]" data-products-display="grid">
      {sheets.map((s) => (
        <li key={s.id}>
          <Link href={`/knowledge/${s.id}`} className="block h-full overflow-hidden rounded-[14px] bg-surface-1 transition-shadow hover:shadow-card-hover">
            <Cover s={s} width={360} className="aspect-[4/3] w-full" />
            <div className="p-3">
              <Meta s={s} canEdit={canEdit} />
            </div>
          </Link>
        </li>
      ))}
    </ul>
  );
}
