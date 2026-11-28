/** The numbers of the computer's info panel while it scrolls (the reference, section 4). Pure. */

/** The tabs stick 16 px under the panel's head. */
export const STICK_AT_PX = 16;
/** The thumb is never shorter than this. */
export const THUMB_MIN_PX = 32;

/** `tabsTop`: how far under the top of the scrolling box the tabs' row stands now (null: there is no row). */
export function deskScrollOf(tabsTop: number | null, scrollTop: number): { stuck: boolean } {
  return { stuck: tabsTop !== null && scrollTop > 0 && tabsTop <= STICK_AT_PX + 0.5 };
}

/** Where the thin thumb stands and how long it is, for a box `view` high over `all` of content, scrolled by `at`. */
export function thumbOf(view: number, all: number, at: number): { height: number; top: number } {
  if (all <= view || view <= 0) return { height: 0, top: 0 };
  const height = Math.max(THUMB_MIN_PX, Math.round((view * view) / all));
  const share = Math.min(1, Math.max(0, at / (all - view)));
  return { height, top: Math.round((view - height) * share) };
}

/** A person's own uploaded picture, at our avatars address: the only kind that opens to a photo. */
export const isProfilePhoto = (src: string | null | undefined): src is string => typeof src === "string" && /^\/api\/avatars\/[A-Za-z0-9_-]+$/.test(src);
