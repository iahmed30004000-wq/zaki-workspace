import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { layoutAlbum, type AlbumSize } from "@/lib/chat/album-layout";

/**
 * The Flutter app draws an album with a Dart port of `layoutAlbum` (flutter_app/lib/src/chat/album_layout.dart). `flutter_app/test/fixtures/album_site.json`
 * holds what THIS function answers for a set of albums; the Dart test must give the same numbers, and this test fails when the site's function moves
 * away from the fixture — so the two can never drift apart without a red check.
 */
interface Case {
  name: string;
  sizes: AlbumSize[];
  width?: number;
  w: number;
  h: number;
  cells: number[][];
}

describe("album layout fixture of the phone app", () => {
  const cases = JSON.parse(readFileSync("flutter_app/test/fixtures/album_site.json", "utf8")) as Case[];
  it("has cases", () => expect(cases.length).toBeGreaterThanOrEqual(8));
  for (const c of cases) {
    it(`${c.name}: the site's layoutAlbum gives the numbers the phone is tested against`, () => {
      const l = layoutAlbum(c.sizes, c.width ? { width: c.width } : {});
      expect({ w: l.width, h: l.height, cells: l.cells.map((x) => [x.index, x.x, x.y, x.width, x.height]) }).toEqual({ w: c.w, h: c.h, cells: c.cells });
    });
  }
});
