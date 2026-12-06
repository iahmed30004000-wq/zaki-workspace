/**
 * A2 — THE SPOTLIGHT of a long-press menu. Telegram dims and blurs the page behind a menu, but what was pressed (a message, a chat row) and the menu
 * itself stay lit, on top. The dim is one full-screen layer; this makes a HOLE in it where the pressed thing is, so the dim never lies over it. The
 * layer is clipped with an alpha mask (an SVG with the whole screen filled and the rounded hole cut out by the even-odd rule), so the blur of the layer
 * is clipped by the same hole. Pure: no DOM, so a server render and a test can draw it.
 */
export interface SpotRect {
  top: number;
  left: number;
  width: number;
  height: number;
}

export interface SpotScreen {
  width: number;
  height: number;
}

/** The lit part is a little larger than what was pressed (a bubble's tail and its shadow are not cut) and rounded like the bubbles. */
export const SPOT_PAD_PX = 4;
export const SPOT_RADIUS_PX = 18;

const px = (n: number): number => Math.round(n * 10) / 10;

/** The SVG of the mask: opaque everywhere (the dim shows), transparent inside the hole (the page shows). `null` when there is nothing to light. */
export function spotlightSvg(screen: SpotScreen, rect: SpotRect | null): string | null {
  if (!rect || !(rect.width > 0) || !(rect.height > 0) || !(screen.width > 0) || !(screen.height > 0)) return null;
  const x = Math.max(0, rect.left - SPOT_PAD_PX);
  const y = Math.max(0, rect.top - SPOT_PAD_PX);
  const w = Math.min(screen.width - x, rect.width + SPOT_PAD_PX * 2);
  const h = Math.min(screen.height - y, rect.height + SPOT_PAD_PX * 2);
  if (w <= 0 || h <= 0) return null;
  const r = Math.min(SPOT_RADIUS_PX, w / 2, h / 2);
  const hole = `M${px(x + r)} ${px(y)}H${px(x + w - r)}A${px(r)} ${px(r)} 0 0 1 ${px(x + w)} ${px(y + r)}V${px(y + h - r)}A${px(r)} ${px(r)} 0 0 1 ${px(x + w - r)} ${px(y + h)}H${px(x + r)}A${px(r)} ${px(r)} 0 0 1 ${px(x)} ${px(y + h - r)}V${px(y + r)}A${px(r)} ${px(r)} 0 0 1 ${px(x + r)} ${px(y)}Z`;
  return `<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 ${px(screen.width)} ${px(screen.height)}' preserveAspectRatio='none'><path fill-rule='evenodd' d='M0 0H${px(screen.width)}V${px(screen.height)}H0Z ${hole}'/></svg>`;
}

/** The CSS value of `mask-image` for that SVG (`none` when there is no hole: the dim covers everything, as a menu of nothing in particular does). */
export function spotlightMaskImage(screen: SpotScreen, rect: SpotRect | null): string {
  const svg = spotlightSvg(screen, rect);
  return svg ? `url("data:image/svg+xml,${encodeURIComponent(svg)}")` : "none";
}

/** Inline style for a dim layer drawn by React: the mask and its box. */
export function spotlightStyle(screen: SpotScreen, rect: SpotRect | null): Record<string, string> {
  const image = spotlightMaskImage(screen, rect);
  if (image === "none") return {};
  return { maskImage: image, WebkitMaskImage: image, maskSize: "100% 100%", WebkitMaskSize: "100% 100%", maskRepeat: "no-repeat", WebkitMaskRepeat: "no-repeat" };
}

/** What a menu of the page's own (`[role=menu]` in a Radix popper) lights: the row the trigger sits in. */
export const SPOT_TARGETS = "[data-chat-row], [data-group-row], [data-row-id]";
export const SPOT_VAR = "--zk-spot-mask";
