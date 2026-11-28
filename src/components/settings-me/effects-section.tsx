"use client";

import { useEffect, useState } from "react";
import { SwitchRow } from "@/components/members/switch-row";
import { Group, Scope } from "@/components/settings-me/parts";
import { useI18n } from "@/lib/i18n";
import { patchDevicePrefs, readDevicePrefs } from "@/lib/device-prefs";
import { EFFECT_KEYS, applyEffectsOff, type EffectKey } from "@/lib/motion/effects";
import { DK_DEFAULT_LEVEL, DK_LEVELS, applyDkLevel, type DkLevel } from "@/lib/chat/v2/desktop/motion-level";

/**
 * «التأثيرات الحركية»: one switch per effect, for THIS device. A change is written, put on the page at once (`applyEffectsOff`), and followed by whatever
 * is mounted. A device that asks for less motion stops the moving ones by itself, whatever the switches say, and the page says so.
 */
export function EffectsSection({ gifs = false }: { /** the company's «الصور المتحركة» switch: off, its «play by itself» row is not there */ gifs?: boolean } = {}) {
  const { t } = useI18n();
  const [off, setOff] = useState<EffectKey[]>([]);
  const [reduced, setReduced] = useState(false);
  const [level, setLevel] = useState<DkLevel>(DK_DEFAULT_LEVEL);
  useEffect(() => {
    setLevel(readDevicePrefs().motionLevel ?? DK_DEFAULT_LEVEL);
    setOff(readDevicePrefs().effectsOff ?? []);
    setReduced(typeof window.matchMedia === "function" && window.matchMedia("(prefers-reduced-motion: reduce)").matches);
  }, []);

  function choose(next: DkLevel) {
    setLevel(next);
    patchDevicePrefs({ motionLevel: next === DK_DEFAULT_LEVEL ? undefined : next });
    applyDkLevel(next);
  }

  function set(key: EffectKey, on: boolean) {
    const next = EFFECT_KEYS.filter((k) => (k === key ? !on : off.includes(k)));
    setOff(next);
    patchDevicePrefs({ effectsOff: next.length > 0 ? next : undefined });
    applyEffectsOff(next);
  }

  return (
    <div data-section-body="effects">
      {/* the computer's three levels of movement: not drawn on a phone, whose movements have their switches below */}
      <div data-motion-level="" className="max-md:hidden">
        <Group title={t("settingsMe.fx.level.title")} hint={reduced ? t("settingsMe.fx.reduced") : t("settingsMe.fx.level.lead")} rows>
          <fieldset className="px-3.5 py-2">
            <legend className="sr-only">{t("settingsMe.fx.level.title")}</legend>
            {DK_LEVELS.map((key) => (
              <label key={key} className="flex min-h-12 cursor-pointer items-center gap-3 text-base">
                <input type="radio" name="dk-motion-level" value={key} checked={level === key} onChange={() => choose(key)} className="size-5 accent-[rgb(var(--accent))]" />
                {t(`settingsMe.fx.level.${key}`)}
              </label>
            ))}
          </fieldset>
        </Group>
      </div>
      <Group title={t("settingsMe.fx.title")} hint={reduced ? t("settingsMe.fx.reduced") : t("settingsMe.fx.lead")} rows>
        {EFFECT_KEYS.filter((key) => gifs || key !== "gifs").map((key) => (
          <div key={key} data-effect-row={key} className="px-0.5">
            <SwitchRow title={t(`settingsMe.fx.${key}`)} hint={t(`settingsMe.fx.${key}.hint`)} checked={!off.includes(key)} onChange={(on) => set(key, on)} />
          </div>
        ))}
      </Group>
      <div className="px-4 md:px-1">
        <Scope device />
        {/* the licence of the drawings asks that their maker be named (public/emoji/anim/LICENSE.txt) */}
        <p data-emoji-credit="" className="mt-2 text-xs leading-5 text-fg-muted">
          <a href="https://creativecommons.org/licenses/by/4.0/" target="_blank" rel="noopener noreferrer" className="underline">
            {t("settingsMe.fx.emoji_credit")}
          </a>
        </p>
      </div>
    </div>
  );
}
