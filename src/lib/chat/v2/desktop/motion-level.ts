/**
 * «مستوى الحركة» — the computer's three levels of movement (the reference «حركات تيليجرام ويب، الجزء 2», section 1):
 *
 *   min   nothing moves
 *   med   a change of screen or tab is a «slide-fade»: 24 px of travel with a fade (the default: the level the reference account uses)
 *   max   a change of screen or tab slides its whole width
 *
 * The choice belongs to the DEVICE and is written on `<html data-dk-motion="…">` before the first paint (the boot script) and again when it changes. A device
 * that asks for less movement, and the switch «الانتقالات السلسة» turned off, both mean `min` whatever was chosen. Only the computer's stylesheet and the
 * computer's own code read it: nothing a phone draws looks here.
 */
import { effectFacts, EFFECTS_EVENT } from "@/lib/motion/effects";

export const DK_LEVELS = ["min", "med", "max"] as const;
export type DkLevel = (typeof DK_LEVELS)[number];
export const DK_DEFAULT_LEVEL: DkLevel = "med";
export const DK_LEVEL_ATTR = "data-dk-motion";

export const isDkLevel = (value: unknown): value is DkLevel => typeof value === "string" && (DK_LEVELS as readonly string[]).includes(value);

/** The one rule, with every fact handed to it. */
export function dkLevelOf(chosen: unknown, facts: { off: readonly string[]; reducedMotion: boolean }): DkLevel {
  if (facts.reducedMotion || facts.off.includes("transitions")) return "min";
  return isDkLevel(chosen) ? chosen : DK_DEFAULT_LEVEL;
}

/** The level in force on this page now. With no page (the server, a test without one) it is the default. */
export function dkLevelNow(): DkLevel {
  if (typeof document === "undefined") return DK_DEFAULT_LEVEL;
  return dkLevelOf(document.documentElement?.getAttribute(DK_LEVEL_ATTR), effectFacts());
}

/** Writes the chosen level on `<html>` and tells whoever is listening (the effects' own event). */
export function applyDkLevel(level: DkLevel): void {
  if (typeof document === "undefined") return;
  if (level === DK_DEFAULT_LEVEL) document.documentElement.removeAttribute(DK_LEVEL_ATTR);
  else document.documentElement.setAttribute(DK_LEVEL_ATTR, level);
  window.dispatchEvent(new Event(EFFECTS_EVENT));
}

/** A computer is a screen of 768 px and wider: the phone's movements are not decided here. */
export const onComputer = (): boolean => typeof window !== "undefined" && typeof window.matchMedia === "function" && window.matchMedia("(min-width: 768px)").matches;

/** May the computer's page move right now? */
export const dkMoves = (): boolean => onComputer() && dkLevelNow() !== "min";
