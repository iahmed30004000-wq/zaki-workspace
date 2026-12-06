import { MAX_PICTURES, MIN_PICTURES } from "@/lib/cards/collage-layout";

/**
 * «نقّي» (Q1.4): the select mode of «آراء الزباين». Tapping ticks and unticks several pictures; then the person downloads them one by one or makes ONE picture
 * of them (the existing collage layout decides how many fit). Pure.
 */
export const toggleSelected = (selected: readonly string[], id: string): string[] => (selected.includes(id) ? selected.filter((x) => x !== id) : [...selected, id]);

/** What the bar offers for the number ticked: the pictures are kept in the order of the list, not of the ticking. */
export function selectActions(ticked: number): { oneByOne: boolean; collage: boolean; collageHint: "min" | "max" | null } {
  return {
    oneByOne: ticked >= 1,
    collage: ticked >= MIN_PICTURES && ticked <= MAX_PICTURES,
    collageHint: ticked >= 1 && ticked < MIN_PICTURES ? "min" : ticked > MAX_PICTURES ? "max" : null,
  };
}

/** The ticked items in the order they stand in the list (a list that changed under the selection drops the ones that are gone). */
export function chosenInOrder<T extends { id: string }>(items: readonly T[], selected: readonly string[]): T[] {
  return items.filter((i) => selected.includes(i.id));
}

/** The list with the item at `from` taken out and put at `to` (drag to reorder the photos). Out-of-range positions are clamped; the input is not changed. */
export function moveItem<T>(list: readonly T[], from: number, to: number): T[] {
  if (from < 0 || from >= list.length) return [...list];
  const next = [...list];
  const [item] = next.splice(from, 1);
  next.splice(Math.min(Math.max(0, to), next.length), 0, item as T);
  return next;
}

/** Which slot a pointer at height `y` is over, given the vertical middles of the rows as they stand now. */
export function slotAt(middles: readonly number[], y: number): number {
  let slot = 0;
  for (const m of middles) if (y > m) slot += 1;
  return Math.min(slot, Math.max(0, middles.length - 1));
}
