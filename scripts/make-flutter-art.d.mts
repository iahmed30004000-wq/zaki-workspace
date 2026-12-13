export interface ArtSpec {
  /** The site's picture, from the repository root. */
  source: string;
  /** Where the app's copy goes, from the repository root. */
  file: string;
  /** Size in pixels, at the source's own proportions. */
  width: number;
  height: number;
}

/** The pictures the script writes. */
export const ART: readonly ArtSpec[];

/** Renders one picture (opaque PNG bytes) from its source. */
export function renderArt(spec: ArtSpec): Promise<Buffer>;

/** Draws and writes every picture in ART. */
export function main(): Promise<void>;
