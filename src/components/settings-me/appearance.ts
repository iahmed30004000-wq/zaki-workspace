import { fontScaleOf } from "@/lib/chat/prefs";
import { effectiveFontStep, type DevicePrefs } from "@/lib/device-prefs";

/**
 * C4.1 — the choices of «الدردشة» that must show AT ONCE, without a reload: the text size and the shape of the chat. Plain functions over a document (a test hands
 * one in), no React.
 *
 *   text size   `--chat-font-scale` on <html> (globals.css scales the chat and list sizes by it); the device's own override wins over the account's.
 *
 * The wallpaper is not here any more: it is this browser's own choice, kept by `src/lib/chat/wallpaper.ts` and drawn by the rules of `wallpaperCss()`.
 */
export const FONT_SCALE_VAR = "--chat-font-scale";

interface DocLike {
  documentElement: { style: { setProperty(name: string, value: string): void; removeProperty(name: string): void }; setAttribute(name: string, value: string): void; removeAttribute(name: string): void };
}

/** Sets the text size now. `null` puts it back to the stylesheet's own (1). */
export function applyFontScale(doc: Pick<DocLike, "documentElement">, scale: number | null): void {
  if (scale === null) doc.documentElement.style.removeProperty(FONT_SCALE_VAR);
  else doc.documentElement.style.setProperty(FONT_SCALE_VAR, String(scale));
}

/** «تيليجرام على التلفون»: the message text and the bubble's corners. */
export function applyChatShape(doc: Pick<DocLike, "documentElement">, device: DevicePrefs): void {
  const html = doc.documentElement;
  const set = (name: string, px: number | undefined) => (px === undefined ? html.style.removeProperty(name) : html.style.setProperty(name, `${px}px`));
  set("--tg-font-px", device.mirror?.fontPx);
  set("--tg-bubble-radius", device.mirror?.bubbleRadius);
}

/** The browser: applies the choices from what this device holds. Safe to call again. */
export function applyAppearance(device: DevicePrefs): void {
  if (typeof document === "undefined") return;
  applyFontScale(document, fontScaleOf(effectiveFontStep(device)));
  applyChatShape(document, device);
}
