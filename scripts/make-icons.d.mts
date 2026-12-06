/** The default theme's surface colour, `#RRGGBB`: the splash screen and the title bar of the installed app (the icons themselves are the logo, not drawn on it). */
export const BACKGROUND: string;

/** The maskable safe zone: a circle of this radius, as a fraction of the icon size, around the centre. */
export const SAFE_ZONE: number;

export interface IconSpec {
  /** Path from the repository root. */
  file: string;
  /** Width and height in pixels. */
  size: number;
  /** `any`: the logo square. `maskable`: the logo, drawing inside the safe zone. `apple`: for the iPhone home screen. `launcher`: the Android launcher of the Flutter app. All opaque. */
  kind: "any" | "maskable" | "apple" | "launcher";
}

/** The icons the script writes. */
export const OUTPUTS: readonly IconSpec[];

/** Renders one icon (PNG bytes) from the logo; refuses a maskable one whose drawing leaves the safe zone. */
export function renderIcon(spec: Pick<IconSpec, "size" | "kind">): Promise<Buffer>;

/** Draws and writes every icon in OUTPUTS. */
export function main(): Promise<void>;

/** The logo the icons come from, from the repository root. */
export const LOGO: string;

/** A pixel with at least this red value is part of the drawing, not the blue background. */
export const DRAWING_RED: number;

/** How far the logo's drawing reaches from the centre, as a fraction of the size. */
export function markReach(): Promise<{ reach: number; width: number; height: number }>;
