/**
 * «شاشة المواضيع» of the phone — the pure part: its sizes (read from the real Android app's forum screen: a plain list of 64 rows under a 56 header, no strip
 * of spaces beside it) and which way a line of it runs. The timings are `TG_MOTION`'s.
 */
export const TOPICS_SIZE = {
  headerPx: 56,
  headerAvatarPx: 45,
  rowPx: 64,
} as const;

/** How many spaces have their topics asked for before anyone taps them. */
export const WARM_SPACES = 12;

/**
 * Which way a line of the screen runs, by its first letter: the target screenshot puts an Arabic name's icon at its RIGHT (and an Arabic sender at the
 * right of the words) and a Latin one's at the left, as one line of that language reads.
 */
export function lineDirection(first: string | null | undefined): "rtl" | "ltr" {
  const letter = /\p{L}/u.exec(first ?? "")?.[0];
  return letter !== undefined && /\p{Script=Latin}/u.test(letter) ? "ltr" : "rtl";
}
