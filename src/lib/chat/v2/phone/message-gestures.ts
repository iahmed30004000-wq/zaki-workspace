import { DOUBLE_TAP_MS, DOUBLE_TAP_SLOP, type TapPoint } from "@/lib/chat/v2/menu/quick-reactions";

/**
 * «تيليجرام على التلفون» — what a finger does on a bubble, as on Android: a LONG PRESS opens the menu (the reactions above the message, the actions below
 * it); a plain tap does nothing to the bubble (links, buttons and players keep their own); two quick taps near each other are the quick reaction. The
 * long press is the bubble's own timer (`useLongPress`).
 */

export function isSecondTap(first: TapPoint, second: TapPoint): boolean {
  return second.at - first.at <= DOUBLE_TAP_MS && Math.hypot(second.x - first.x, second.y - first.y) <= DOUBLE_TAP_SLOP;
}
