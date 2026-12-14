/** The owner's approved logo (a 1024x1024 opaque PNG), from the repository root: the one source of every picture the script writes. */
export const SOURCE: string;

/** The default theme's surface colour, `#RRGGBB`: the splash screen and the title bar of the installed app (the icons themselves are the logo, not drawn on it). */
export const BACKGROUND: string;

/** The maskable safe zone: a circle of this radius, as a fraction of the icon size, around the centre. */
export const SAFE_ZONE: number;

/** The adaptive icon's safe zone: a circle of 66dp in its 108dp layer, as a fraction of the layer. */
export const ADAPTIVE_SAFE_ZONE: number;

/** The rounded corners of the logo on the app's launch screen, as a fraction of its width. */
export const SPLASH_CORNER: number;

export interface IconSpec {
  /** Path from the repository root. */
  file: string;
  /** Width and height in pixels. */
  size: number;
  /**
   * `logo`: the logo the site draws, a lossless WebP. `any`: the logo square. `maskable`: the logo set smaller on its own field, its drawing
   * inside the safe zone. `apple`: the same, for the iPhone home screen. `launcher`: the Android launcher of the Flutter app before Android 8.
   * `adaptive`: the layer of the adaptive launcher icon, its drawing inside the adaptive safe zone. `splash`: the logo with rounded corners on
   * BACKGROUND, for the app's launch screen. All opaque.
   */
  kind: "logo" | "any" | "maskable" | "apple" | "launcher" | "adaptive" | "splash";
}

/** The pictures the script writes. */
export const OUTPUTS: readonly IconSpec[];

/** The colours file the script writes (the launch screen's and the adaptive icon's background), from the repository root. */
export const COLORS_XML: string;

/** Renders one picture from SOURCE: PNG bytes, or WebP bytes for the `logo` kind. */
export function renderIcon(spec: Pick<IconSpec, "size" | "kind">): Promise<Buffer>;

/** The text of COLORS_XML. */
export function renderColors(): Promise<string>;

/** The average colour of the logo's four edges, `#RRGGBB`. */
export function fieldColour(): Promise<string>;

/** Draws and writes every picture in OUTPUTS, and COLORS_XML. */
export function main(): Promise<void>;

/** The logo the site draws, from the repository root (one of OUTPUTS). */
export const LOGO: string;

/** A pixel with at least this red value is part of the drawing, not the blue background. */
export const DRAWING_RED: number;

/** Where the logo sits in a fitted picture of [size]: its side and the margin on every side, for a drawing that may reach [zone] of the size and reaches [reach] of the logo, with a pixel to spare. */
export function innerSquare(size: number, zone: number, reach: number): { side: number; margin: number };

/** How far the drawing of SOURCE reaches from the centre, as a fraction of the size, and its size. */
export function markReach(): Promise<{ reach: number; width: number; height: number }>;
