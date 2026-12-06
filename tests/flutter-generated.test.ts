import { readFileSync, existsSync } from "node:fs";
import { createRequire } from "node:module";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { AR } from "@/lib/i18n/dict";
import { FLUTTER_KEYS, FLUTTER_STRINGS_FILE, dartString, renderFlutterStrings } from "@/lib/i18n/flutter";
import { FLUTTER_PALETTES_FILE, renderFlutterPalettes } from "@/lib/themes/flutter";
import { COLOR_TOKENS, PALETTES } from "@/lib/themes/palettes";
import { THEME_KEYS } from "@/lib/themes/registry";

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
  it("the files carry no byte-order mark and end with a line break", () => {
    for (const file of [FLUTTER_PALETTES_FILE, FLUTTER_STRINGS_FILE]) {
      const raw = readFileSync(path.join(ROOT, file));
      expect(raw[0]).not.toBe(0xef);
      expect(raw[raw.length - 1]).toBe(0x0a);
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
  it("the workflow file is valid YAML with both jobs (an unquoted colon in a step name once made GitHub run no job at all)", () => {
    const yaml = createRequire(import.meta.url)("js-yaml") as { load(text: string): { jobs?: Record<string, unknown> } };
    const doc = yaml.load(read(".github/workflows/flutter.yml"));
    expect(Object.keys(doc.jobs ?? {})).toEqual(["test", "apk"]);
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
