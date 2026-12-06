/**
 * The three places where the product sheets show pictures or cards, and the modes each place can be drawn in (Q1.4). The choice of a mode is the person's own
 * (remembered per place on their device); where they never chose, the owner's default for the place (`Organization.settings.knowledgeDisplay`) applies; where
 * he never set one, the built-in default. Pure: a stored value that is not a mode of that place is ignored, never trusted.
 */
export const PLACES = ["products", "photos", "feedback"] as const;
export type Place = (typeof PLACES)[number];

export const MODES = {
  /** /knowledge, the products outside: the 3D cover-flow, a grid, a row list */
  products: ["flow", "grid", "list"],
  /** inside a sheet, the product photos: one big photo with a strip, the cover-flow, a grid */
  photos: ["big", "flow", "grid"],
  /** inside a sheet, «آراء الزباين»: story, cover-flow, masonry (never crops), list */
  feedback: ["story", "flow", "masonry", "list"],
} as const satisfies Record<Place, readonly string[]>;

export type ModeOf<P extends Place> = (typeof MODES)[P][number];
export type AnyMode = ModeOf<Place>;

/** What a place is drawn in when nobody chose anything. */
export const BUILT_IN: { [P in Place]: ModeOf<P> } = { products: "flow", photos: "big", feedback: "story" };

export type DisplayDefaults = Partial<{ [P in Place]: ModeOf<P> }>;

export function isModeOf<P extends Place>(place: P, value: unknown): value is ModeOf<P> {
  return typeof value === "string" && (MODES[place] as readonly string[]).includes(value);
}

/** person's choice > the owner's default for the place > the built-in default; a value that is not a mode of THIS place is skipped. */
export function resolveMode<P extends Place>(place: P, personChoice: unknown, ownerDefault: unknown): ModeOf<P> {
  if (isModeOf(place, personChoice)) return personChoice;
  if (isModeOf(place, ownerDefault)) return ownerDefault;
  return BUILT_IN[place];
}

/** The owner's defaults as stored in `Organization.settings`: only known places with a mode of that place survive. */
export function cleanDisplayDefaults(raw: unknown): DisplayDefaults {
  const out: Record<string, string> = {};
  if (typeof raw === "object" && raw !== null && !Array.isArray(raw)) {
    for (const place of PLACES) {
      const v = (raw as Record<string, unknown>)[place];
      if (isModeOf(place, v)) out[place] = v;
    }
  }
  return out as DisplayDefaults;
}

/** The key the person's choice is kept under on their device (one per person, one per place). */
export const choiceKey = (userId: string, place: Place): string => `knowledge.display.${userId}.${place}`;
