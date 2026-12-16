import { readFileSync, existsSync } from "node:fs";
import { createRequire } from "node:module";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { AR } from "@/lib/i18n/dict";
import { FLUTTER_KEYS, FLUTTER_STRINGS_FILE, dartString, renderFlutterStrings } from "@/lib/i18n/flutter";
import { DUSK_THEMES, FLUTTER_PALETTES_FILE, cardRadiusPx, parseCardShadow, renderFlutterPalettes } from "@/lib/themes/flutter";
import { COLOR_TOKENS, FX_COLORS, PALETTES } from "@/lib/themes/palettes";
import { THEME_KEYS } from "@/lib/themes/registry";
import { PATTERN } from "@/lib/themes/decor";
import { MERIDIEM_AM, MERIDIEM_PM, MONTHS, WEEKDAYS_LONG, WEEKDAYS_SHORT } from "@/lib/calendar-names";
import { fmtDMY, fmtLongDate, fmtTime12, monthName, weekdayLong, weekdayName } from "@/lib/format";

/**
 * The Flutter app (F0, docs/restructure/M3-flutter-app.md) draws with the site's palettes and says the site's own Arabic sentences; both reach it as
 * GENERATED Dart files. These pins fail while a committed file differs from what the generator writes (so a palette or a sentence changed on the site is
 * changed on the phone), while a listed word has left the dictionary, and while the app writes a sentence of its own.
 */
const ROOT = path.resolve(__dirname, "..");
const read = (file: string) => readFileSync(path.join(ROOT, file), "utf8").replace(/\r\n/g, "\n");

describe("the generated Dart files are the site's", () => {
  it("palettes.g.dart is exactly what the generator writes", () => {
    expect(read(FLUTTER_PALETTES_FILE)).toBe(renderFlutterPalettes(AR));
  });
  it("strings.g.dart is exactly what the generator writes", () => {
    expect(read(FLUTTER_STRINGS_FILE)).toBe(renderFlutterStrings(AR));
  });
  it("every theme and every colour token of the site is in the Dart palette, with its exact value", () => {
    const dart = read(FLUTTER_PALETTES_FILE);
    for (const key of THEME_KEYS) {
      expect(dart).toContain(`key: '${key}'`);
      for (const token of COLOR_TOKENS) {
        const hex = PALETTES[key].colors[token].replace("#", "").toUpperCase();
        expect(dart).toContain(`Color(0xFF${hex})`);
      }
    }
  });
  it("the glass of the phone catches the site's light: every theme carries its fx-glass-edge, fx-glass-glow and its card shadow, layer by layer", () => {
    const dart = read(FLUTTER_PALETTES_FILE);
    for (const key of THEME_KEYS) {
      const block = dart.slice(dart.indexOf(`key: '${key}'`));
      const own = block.slice(0, block.indexOf("  ),\n  ZkTheme(") === -1 ? undefined : block.indexOf("  ),\n  ZkTheme("));
      expect(own).toContain(`glassEdge: Color(0xFF${FX_COLORS[key]["fx-glass-edge"].slice(1).toUpperCase()})`);
      expect(own).toContain(`glassGlow: Color(0xFF${FX_COLORS[key]["fx-glass-glow"].slice(1).toUpperCase()})`);
      const layers = parseCardShadow(PALETTES[key].style["shadow-card"]);
      expect(layers.length).toBeGreaterThan(0);
      for (const l of layers) expect(own).toContain(`ZkShadow(color: Color(${l.color})`);
    }
  });
  it("the door of the phone wears the site's stars: «ليل» and «نهار» carry their PATTERN's ink and tile, every other theme none", () => {
    const dart = read(FLUTTER_PALETTES_FILE);
    const patterns = PATTERN as Record<string, { ink: number; tile: number } | undefined>;
    expect(Object.keys(patterns).sort()).toEqual(["day", "night"]);
    for (const key of THEME_KEYS) {
      const block = dart.slice(dart.indexOf(`key: '${key}'`));
      const end = block.indexOf("  ),\n  ZkTheme(");
      const own = end === -1 ? block : block.slice(0, end);
      const p = patterns[key];
      const num = (n: number) => (Number.isInteger(n) ? `${n}.0` : `${n}`);
      expect(own, key).toContain(p ? `stars: ZkStars(ink: ${num(p.ink)}, tile: ${num(p.tile)}),` : "stars: null,");
    }
  });
  it("«المهمّة الجاية» of the phone wears the dusk scene in exactly the themes the site's .zk-hero-photo names, and every card has the site's corner", () => {
    const css = read("src/app/globals.css");
    const named = [...css.matchAll(/\[data-theme="([a-z-]+)"\]:not\(\[data-decor="off"\]\) \.zk-hero-photo/g)].map((m) => m[1]).sort();
    expect(named).toEqual(["day", "night"]);
    expect([...DUSK_THEMES].sort()).toEqual(named);
    const dart = read(FLUTTER_PALETTES_FILE);
    for (const key of THEME_KEYS) {
      const block = dart.slice(dart.indexOf(`key: '${key}'`));
      const end = block.indexOf("  ),\n  ZkTheme(");
      const own = end === -1 ? block : block.slice(0, end);
      expect(own, key).toContain(`dusk: ${named.includes(key)},`);
      const px = cardRadiusPx(PALETTES[key].style["radius-card"]);
      expect(px, key).toBeGreaterThan(0);
      expect(own, key).toContain(`cardRadius: ${Number.isInteger(px) ? `${px}.0` : px},`);
    }
    expect(cardRadiusPx("1.125rem")).toBe(18);
    expect(cardRadiusPx("12px")).toBe(12);
    expect(() => cardRadiusPx("calc(1rem + 2px)")).toThrow(/cannot read/);
  });
  it("a card shadow is read layer by layer, with its colour's alpha, and a shape the phone cannot draw stops the generator", () => {
    expect(parseCardShadow("0 1px 2px rgb(0 0 0 / 0.52), 0 2px 6px rgb(15 27 42 / 0.08)")).toEqual([
      { color: "0x85000000", dx: 0, dy: 1, blur: 2, spread: 0 },
      { color: "0x140F1B2A", dx: 0, dy: 2, blur: 6, spread: 0 },
    ]);
    expect(parseCardShadow("0 4px 12px 2px rgb(1 2 3 / 1)")).toEqual([{ color: "0xFF010203", dx: 0, dy: 4, blur: 12, spread: 2 }]);
    expect(() => parseCardShadow("inset 0 1px 2px rgb(0 0 0 / 0.5)")).toThrow(/cannot draw/);
    expect(() => parseCardShadow("0 1px 2px #000")).toThrow(/cannot draw/);
  });
  it("every word the app lists is in the dictionary with a sentence (a missing one stops the generator)", () => {
    for (const key of FLUTTER_KEYS) expect(typeof AR[key], key).toBe("string");
    expect(AR["appshell.name"]).toBe("Zaki Team");
  });
  it("the generator refuses a key that is not in the dictionary", () => {
    expect(() => renderFlutterStrings({})).toThrow(/not in the dictionary/);
  });
  it("a Dart string is escaped: quote, backslash, dollar and line break", () => {
    expect(dartString("a'b\\c$d\ne")).toBe("'a\\'b\\\\c\\$d\\ne'");
  });
  it("a mark that turns the direction of the text is written as its escape, never as itself (the Dart analyzer refuses a hidden one)", () => {
    // «أنشأها {name}» carries the two isolates the site puts round a name; the embeddings, the overrides and the two plain marks go the same way
    expect(dartString("\u2068{name}\u2069")).toBe("'\\u2068{name}\\u2069'");
    for (const mark of ["\u200e", "\u200f", "\u202a", "\u202b", "\u202c", "\u202d", "\u202e", "\u2066", "\u2067", "\u2068", "\u2069"]) {
      expect(dartString(mark)).toBe(`'\\u${mark.codePointAt(0)!.toString(16).padStart(4, "0")}'`);
    }
    expect(dartString("أنشأها")).toBe("'أنشأها'");
  });
  it("the files carry no byte-order mark and end with a line break", () => {
    for (const file of [FLUTTER_PALETTES_FILE, FLUTTER_STRINGS_FILE]) {
      const raw = readFileSync(path.join(ROOT, file));
      expect(raw[0]).not.toBe(0xef);
      expect(raw[raw.length - 1]).toBe(0x0a);
    }
  });
});

describe("the phone says dates the way the site does (F1a)", () => {
  it("every month, every weekday and the two clock letters of the site's dates are in the Dart words, from the SAME arrays format.ts reads", () => {
    const dart = read(FLUTTER_STRINGS_FILE);
    MONTHS.forEach((v, i) => expect(dart).toContain(`'format.month.${i}': ${dartString(v)}`));
    WEEKDAYS_SHORT.forEach((v, i) => expect(dart).toContain(`'format.weekday_short.${i}': ${dartString(v)}`));
    WEEKDAYS_LONG.forEach((v, i) => expect(dart).toContain(`'format.weekday_long.${i}': ${dartString(v)}`));
    expect(dart).toContain(`'format.am': ${dartString(MERIDIEM_AM)}`);
    expect(dart).toContain(`'format.pm': ${dartString(MERIDIEM_PM)}`);
  });
  it("the site's own dates still read those arrays (moving them into calendar-names.ts changed nothing)", () => {
    expect(fmtDMY(new Date(2026, 9, 5))).toBe(`5 ${MONTHS[9]} 2026`);
    expect(monthName(0)).toBe(MONTHS[0]);
    expect(weekdayName(3)).toBe(WEEKDAYS_SHORT[3]);
    expect(weekdayLong(6)).toBe(WEEKDAYS_LONG[6]);
    expect(fmtLongDate(new Date(2026, 9, 22))).toBe(`${WEEKDAYS_LONG[4]} 22 ${MONTHS[9]} 2026`);
    expect(fmtTime12(new Date(2026, 9, 5, 18, 49))).toBe(`6:49 ${MERIDIEM_PM}`);
    expect(fmtTime12(new Date(2026, 9, 5, 0, 5))).toBe(`12:05 ${MERIDIEM_AM}`);
  });
  it("the chat words the phone needs are the site's own: a few keys named, each with its sentence", () => {
    for (const key of ["chath.title", "chatui.row.you", "chatc.send", "chatc.menu.delete_title", "outbox.pending", "outbox.reason.forbidden", "appshell.chat.reply_to"]) {
      expect(FLUTTER_KEYS).toContain(key);
      expect(typeof AR[key]).toBe("string");
    }
  });
  it("every plural base the phone reads has its four forms listed (one, two, few, many)", () => {
    for (const base of ["chatui.row.unread", "chatc.members", "chatc.new_below", "outbox.status.offline", "outbox.status.online", "outbox.status.failed"]) {
      for (const form of ["one", "two", "few", "many"]) expect(FLUTTER_KEYS).toContain(`${base}.${form}`);
    }
  });
});

describe("the project's own rules", () => {
  it("no folder named app or pages sits at the repository root: Next would take it for the site's routes and ignore src/app (PR 433: every page and API answered 404)", () => {
    expect(existsSync(path.join(ROOT, "app"))).toBe(false);
    expect(existsSync(path.join(ROOT, "pages"))).toBe(false);
    expect(existsSync(path.join(ROOT, "src", "app"))).toBe(true);
  });
  it("the two builds and the real package id are the plan's (the new app installs over the old one only at F7)", () => {
    const gradle = read("flutter_app/android/app/build.gradle.kts");
    expect(gradle).toContain('applicationId = "io.zakiai.workspace.next"');
    expect(gradle).toContain('applicationId = "io.zakiai.workspace"');
    // a flavour that sets resValue() fails the whole build unless the feature is on (found by the CI APK build)
    expect(gradle).toMatch(/buildFeatures\s*\{[^}]*resValues\s*=\s*true/);
  });
  it("the Kotlin app is untouched: it keeps shipping until the owner approves its removal", () => {
    expect(existsSync(path.join(ROOT, "android/app/build.gradle.kts"))).toBe(true);
    expect(read("android/app/build.gradle.kts")).toContain('applicationId = "io.zakiai.workspace"');
  });
  it("no signing key, password or token is written in the Flutter project", () => {
    for (const file of ["flutter_app/android/app/build.gradle.kts", "flutter_app/pubspec.yaml", "flutter_app/lib/src/bootstrap.dart"]) {
      expect(read(file), file).not.toMatch(/(storePassword|keyPassword)\s*=\s*"/);
    }
    expect(read("flutter_app/android/.gitignore")).toContain("/local.properties");
    expect(read("flutter_app/android/.gitignore")).toMatch(/key\.properties/);
  });
  it("every Android manifest of the app is well-formed: a comment may not contain two hyphens in a row (the CI APK build failed on one)", () => {
    for (const flavour of ["debug", "main", "profile"]) {
      const xml = read(`flutter_app/android/app/src/${flavour}/AndroidManifest.xml`);
      for (const comment of xml.match(/<!--[\s\S]*?-->/g) ?? []) {
        expect(comment.slice(4, -3), flavour).not.toContain("--");
      }
    }
  });
  it("the workflow pins the Flutter version and publishes nothing on a pull request", () => {
    const wf = read(".github/workflows/flutter.yml");
    expect(wf).toMatch(/FLUTTER_VERSION: '\d+\.\d+\.\d+'/);
    expect(wf).toContain("permissions:\n  contents: read");
    expect(wf).not.toMatch(/gh release|softprops|contents: write/);
  });
  it("the workflow file is valid YAML with its three jobs (an unquoted colon in a step name once made GitHub run no job at all)", () => {
    const yaml = createRequire(import.meta.url)("js-yaml") as { load(text: string): { jobs?: Record<string, unknown> } };
    const doc = yaml.load(read(".github/workflows/flutter.yml"));
    expect(Object.keys(doc.jobs ?? {})).toEqual(["test", "apk", "windows"]);
  });
  it("the Windows job builds the same Flutter code on a Windows runner after the tests, from the locked packages, and only keeps a zip (it publishes nothing)", () => {
    type Step = { uses?: string; run?: string; with?: Record<string, string> };
    const yaml = createRequire(import.meta.url)("js-yaml") as { load(text: string): { jobs: Record<string, { "runs-on": string; needs?: string; steps: Step[] }> } };
    const job = yaml.load(read(".github/workflows/flutter.yml")).jobs.windows!;
    expect(job["runs-on"]).toBe("windows-latest");
    expect(job.needs).toBe("test");
    const runs = job.steps.map((s) => s.run ?? "").join("\n");
    expect(runs).toContain("flutter pub get --enforce-lockfile");
    expect(runs).toContain("flutter build windows --release -t lib/main_next.dart");
    const up = job.steps.find((s) => s.uses?.startsWith("actions/upload-artifact@"));
    expect(up?.with?.path).toContain("flutter_app/zaki-next-windows.zip");
    expect(up?.with?.path).toContain("flutter_app/installer-out/zaki-windows-setup.exe");
    expect(up?.with?.["retention-days"]).toBe(30);
  });
  it("the APK job keeps Gradle's downloads between runs, keyed on the Flutter app's own build files (the library site refused the build twice on 2026-12-14)", () => {
    type Step = { uses?: string; with?: Record<string, string> };
    const yaml = createRequire(import.meta.url)("js-yaml") as { load(text: string): { jobs: Record<string, { steps: Step[] }> } };
    const java = yaml.load(read(".github/workflows/flutter.yml")).jobs.apk?.steps.find((s) => s.uses?.startsWith("actions/setup-java@"));
    expect(java?.with?.cache).toBe("gradle");
    const key = String(java?.with?.["cache-dependency-path"] ?? "").split("\n").map((p) => p.trim()).filter(Boolean);
    // a name that matches no file stops setup-java, so every one is a real file (no pattern)
    for (const file of key) expect(existsSync(path.join(ROOT, file)), file).toBe(true);
    expect(key).toEqual(
      expect.arrayContaining([
        "flutter_app/android/settings.gradle.kts",
        "flutter_app/android/build.gradle.kts",
        "flutter_app/android/app/build.gradle.kts",
        "flutter_app/android/gradle/wrapper/gradle-wrapper.properties",
        // a package with Android code brings its own libraries, and the pinned Flutter version its engine's
        "flutter_app/pubspec.lock",
        ".github/workflows/flutter.yml",
      ]),
    );
    // the Kotlin app's files are not in the key: a change there does not throw this cache away
    expect(key.filter((file) => file.startsWith("android/"))).toEqual([]);
  });
  it("the app asks the site only for routes that exist", () => {
    const api = read("flutter_app/lib/src/net/http_workspace_api.dart");
    for (const route of ["api/auth/login", "api/auth/logout", "api/me", "api/me/password", "api/me/transparency", "api/client-errors"]) {
      expect(api).toContain(`/${route}'`);
      const file = path.join(ROOT, "src/app", route, "route.ts");
      expect(existsSync(file), route).toBe(true);
    }
  });
});
