/**
 * The press ripple of the computer (the reference, section 1 and 2): a soft circle that grows from the point of the pointer to twice its size and fades, 700 ms.
 * Nothing shrinks. One listener on the chat's shell serves every element the selector names.
 */
import { DK_TOKENS } from "@/lib/chat/v2/desktop/motion.desktop";
import { dkMoves } from "@/lib/chat/v2/desktop/motion-level";

/**
 * Where a press ripples: the rows of the list, and (area 7) the buttons of the list's head, the folder tabs, the conversation's head and its jump buttons, and the
 * rows, the tabs and the head of the info panel. Not the tiles of pictures (they fly open) and nothing that a finger or the keyboard types into.
 */
export const DK_RIPPLE_ON = [
  "[data-chat-list] [data-chat-row]",
  "[data-chat-list] [data-saved-entry]",
  "[data-chat-list] [data-archived-entry]",
  "[data-chat-list] button[data-group-row]",
  '[data-chat-list] [data-chat-folders] [role="tab"]',
  "[data-chat-list] [data-list-menu]",
  "[data-pane-header] button",
  "[data-jump-buttons] button",
  "[data-info-desk] [data-info-head] > button",
  "[data-info-desk] [data-info-card] button",
  "[data-info-desk] [data-info-card] a",
  '[data-info-desk] [data-info-sticky] [role="tab"]',
].join(", ");

/** The circle for a press at (x, y) inside a box: it is centred on the point, and at twice its size it covers the whole box. */
export function rippleBox(box: { width: number; height: number }, x: number, y: number): { size: number; left: number; top: number } {
  const size = Math.ceil(Math.hypot(Math.max(x, box.width - x), Math.max(y, box.height - y)));
  return { size, left: x - size / 2, top: y - size / 2 };
}

export function attachDkRipple(root: HTMLElement): () => void {
  const press = (event: PointerEvent) => {
    if (event.button !== 0 || !dkMoves()) return;
    const host = (event.target as Element | null)?.closest?.(DK_RIPPLE_ON) as HTMLElement | null;
    if (!host || !root.contains(host)) return;
    const box = host.getBoundingClientRect();
    const at = rippleBox(box, event.clientX - box.left, event.clientY - box.top);
    // its own clipping box, so the host keeps whatever it lets out of its edges (a menu button, a badge)
    const clip = document.createElement("span");
    clip.setAttribute("data-dk-ripple", "");
    clip.setAttribute("aria-hidden", "true");
    const wave = document.createElement("span");
    wave.style.cssText = `width:${at.size}px;height:${at.size}px;left:${at.left}px;top:${at.top}px`;
    clip.appendChild(wave);
    if (getComputedStyle(host).position === "static") host.style.position = "relative";
    host.appendChild(clip);
    window.setTimeout(() => clip.remove(), DK_TOKENS.ripple.ms + 50);
  };
  root.addEventListener("pointerdown", press, { passive: true });
  return () => root.removeEventListener("pointerdown", press);
}
