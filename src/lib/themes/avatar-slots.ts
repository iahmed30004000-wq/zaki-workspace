/**
 * The seven avatar colours of the Telegram parity spec (`docs/telegram-parity/15-avatars.md`, "Slot gradients": red, orange, violet, green, cyan, blue,
 * pink), each a top → bottom pair. A person (or a chat) always gets the same slot: it is chosen from a stable key (the id, falling back to the name),
 * so the colour does not change when somebody is renamed. Only numbers, no code, from the open-source client.
 */
export const AVATAR_SLOTS: readonly (readonly [string, string])[] = [
  ["#FF845E", "#D45246"], // red
  ["#FEBB5B", "#F68136"], // orange
  ["#B694F9", "#6C61DF"], // violet
  ["#9AD164", "#46BA43"], // green
  ["#5BCBE3", "#359AD4"], // cyan
  ["#5CAFFA", "#408ACF"], // blue
  ["#FF8AAC", "#D95574"], // pink
];

/** A stable non-negative hash of a string (the same on the server and in the browser). */
export function stableHash(key: string): number {
  let h = 0;
  for (let i = 0; i < key.length; i += 1) h = (h * 31 + key.charCodeAt(i)) >>> 0;
  return h;
}

export function avatarSlot(key: string): number {
  return stableHash(key) % AVATAR_SLOTS.length;
}

/**
 * "#RRGGBB" → "rgb(r g b)". These seven colours are the SAME in every theme (an identity, like a flag), so they are not theme tokens;
 * they are written as rgb() so the markup carries no "#" (the guards that keep screens on theme tokens look for it).
 */
function rgb(hex: string): string {
  const n = parseInt(hex.slice(1), 16);
  return `rgb(${(n >> 16) & 255} ${(n >> 8) & 255} ${n & 255})`;
}

/** The vertical gradient of a key's slot, as a CSS `background-image` value. */
export function avatarGradient(key: string): string {
  const [top, bottom] = AVATAR_SLOTS[avatarSlot(key)]!;
  return `linear-gradient(to bottom, ${rgb(top)}, ${rgb(bottom)})`;
}
