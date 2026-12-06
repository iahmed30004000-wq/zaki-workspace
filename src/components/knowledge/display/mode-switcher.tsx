"use client";

import { GalleryHorizontal, Columns3, LayoutGrid, List, PanelBottom, Rows3 } from "lucide-react";
import { Segmented } from "@/components/ui/segmented";
import { useI18n } from "@/lib/i18n";
import { MODES, type ModeOf, type Place } from "@/lib/knowledge/display";

const ICON = { flow: GalleryHorizontal, grid: LayoutGrid, list: List, big: PanelBottom, story: Rows3, masonry: Columns3 } as const;

/**
 * The small icon switcher above each place (like Zaki Pages'): one icon per mode, the name as the tooltip and as the screen-reader label. It is the existing
 * `Segmented` radio group, so the arrows move between the modes (and follow the reading direction).
 */
export function ModeSwitcher<P extends Place>({ place, mode, onChange }: { place: P; mode: ModeOf<P>; onChange: (m: ModeOf<P>) => void }) {
  const { t } = useI18n();
  const options = (MODES[place] as readonly ModeOf<P>[]).map((m) => {
    const Icon = ICON[m as keyof typeof ICON];
    return {
      value: m,
      label: (
        <span title={t(`knowledge.mode.${m}`)} className="inline-flex items-center">
          <Icon className="size-4" aria-hidden />
          <span className="sr-only">{t(`knowledge.mode.${m}`)}</span>
        </span>
      ),
    };
  });
  return <Segmented value={mode} options={options} onChange={onChange} label={t(`knowledge.display.${place}`)} className="[&_button]:px-2.5" />;
}
