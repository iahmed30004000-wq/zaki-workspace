/**
 * Writes the Flutter app's generated Dart files from the site: the palettes (src/lib/themes/palettes.ts), the Arabic words (src/lib/i18n) and the tones (src/lib/sound-library/flutter.ts).
 *
 *   npx tsx scripts/build-flutter-generated.mjs           write the files
 *   npx tsx scripts/build-flutter-generated.mjs --check   write nothing; exit 1 if one is stale
 *
 * UTF-8 without a byte-order mark, LF line endings. tests/flutter-generated.test.ts fails while a committed file differs.
 */
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { FLUTTER_PALETTES_FILE, renderFlutterPalettes } from "../src/lib/themes/flutter.ts";
import { FLUTTER_STRINGS_FILE, renderFlutterStrings } from "../src/lib/i18n/flutter.ts";
import { FLUTTER_SOUNDS_FILE, renderFlutterSounds } from "../src/lib/sound-library/flutter.ts";
import { AR } from "../src/lib/i18n/dict.ts";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const files = [
  [FLUTTER_PALETTES_FILE, renderFlutterPalettes(AR)],
  [FLUTTER_STRINGS_FILE, renderFlutterStrings(AR)],
  [FLUTTER_SOUNDS_FILE, renderFlutterSounds()],
];
const check = process.argv.includes("--check");
let stale = 0;
for (const [file, source] of files) {
  const target = path.join(root, file);
  let current = null;
  try {
    current = readFileSync(target, "utf8").replace(/\r\n/g, "\n");
  } catch {
    current = null;
  }
  if (current === source) {
    console.log(`${file} is up to date.`);
    continue;
  }
  if (check) {
    console.error(`${file} is stale: run  npx tsx scripts/build-flutter-generated.mjs`);
    stale++;
    continue;
  }
  mkdirSync(path.dirname(target), { recursive: true });
  writeFileSync(target, source, { encoding: "utf8" });
  console.log(`wrote ${file} (${Buffer.byteLength(source)} bytes)`);
}
process.exit(stale ? 1 : 0);
