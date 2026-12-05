/**
 * The computer: while a space's topics stand beside the list, the list is a strip of pictures (`data-dk-strip`). The row's text slides away with a transform, and
 * the row's link is inside that text — its «cover the whole row» layer shrank to the hidden words, so a click on the picture reached nothing. A press on a picture of
 * the strip opens the chat of its row by that row's own link; a press on a link or a button (the row's menu, the badge) keeps its own.
 */

/** the part of an element the strip needs: where it sits and what it holds */
interface Pressed {
  closest(selector: string): Pressed | null;
  querySelector?(selector: string): unknown;
}

const OWN_THING = "a,button,input,textarea,select,summary,[role=button],[role=menuitem]";
const ROW_LINK = "a[data-row-link]";

/** The link to follow for a press inside a row of the strip, or null when the press has its own meaning (or is not in a row). */
export function stripRowLink<T>(target: unknown): T | null {
  const pressed = target as Pressed | null;
  if (!pressed || typeof pressed.closest !== "function") return null;
  if (pressed.closest(OWN_THING)) return null;
  const row = pressed.closest("[data-chat-row]");
  if (!row || typeof row.querySelector !== "function") return null;
  return (row.querySelector(ROW_LINK) as T | null) ?? null;
}
