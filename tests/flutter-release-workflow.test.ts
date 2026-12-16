import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

/**
 * The signed release of the Flutter app (.github/workflows/flutter-release.yml): started by hand only, never on a pull request or a push, signed
 * with the same key as the Kotlin app, and stopped before the build when the key or a password is missing. The key is never written into git.
 */
const yml = readFileSync(".github/workflows/flutter-release.yml", "utf8");
const gradle = readFileSync("flutter_app/android/app/build.gradle.kts", "utf8");

describe("the Flutter release workflow", () => {
  it("is started by hand and by nothing else", () => {
    expect(yml).toMatch(/^on:\n {2}workflow_dispatch:\n/m);
    expect(yml).not.toMatch(/pull_request|push:|schedule:/);
  });

  it("stops before the build unless the key and both passwords are there, and never prints them", () => {
    const stop = yml.indexOf("exit 1");
    const build = yml.indexOf("flutter build apk --release --flavor prod");
    expect(stop).toBeGreaterThan(0);
    expect(stop).toBeLessThan(build);
    for (const s of ["ANDROID_KEYSTORE_B64", "ANDROID_KEYSTORE_PASSWORD", "ANDROID_KEY_PASSWORD"]) expect(yml).toContain(`secrets.${s}`);
    // a secret appears only as the value of an env: line, never inside a script
    for (const line of yml.split("\n").filter((l) => l.includes("${{ secrets."))) expect(line).toMatch(/^\s+[A-Z0-9_]+: \$\{\{ secrets\.[A-Z0-9_]+ \}\}$/);
    expect(yml).not.toContain("set -x");
    expect(yml).toMatch(/permissions:\n {2}contents: read/);
    expect(yml).not.toContain("pull_request_target");
    expect(yml).toMatch(/rm -f "\$RUNNER_TEMP\/zaki\.p12"/);
  });

  it("builds only from main, in its own environment, and checks the key before spending minutes on tests", () => {
    expect(yml).toContain("if: github.ref == 'refs/heads/main'");
    expect(yml).toContain("environment: release-signing");
    expect(yml.indexOf("exit 1")).toBeLessThan(yml.indexOf("flutter analyze"));
    expect(yml).toContain("keytool -list");
  });

  it("uses the Flutter version CI tests with", () => {
    const pin = (f: string) => /FLUTTER_VERSION: '([^']+)'/.exec(readFileSync(f, "utf8"))?.[1];
    expect(pin(".github/workflows/flutter-release.yml")).toBe(pin(".github/workflows/flutter.yml"));
  });

  it("asks the build for exactly the variables the app's gradle file reads, with the Kotlin app's alias", () => {
    for (const v of ["ZAKI_KEYSTORE_FILE", "ZAKI_KEYSTORE_PASSWORD", "ZAKI_KEY_ALIAS", "ZAKI_KEY_PASSWORD"]) {
      expect(yml).toContain(v);
      expect(gradle).toContain(v);
    }
    expect(yml).toContain("ZAKI_KEY_ALIAS: zaki");
    expect(readFileSync("android/app/build.gradle.kts", "utf8")).toContain('keyAlias = "zaki"');
  });

  it("builds the real id and the experimental one (the phone Ahmad tries on updates itself too), each with the run's build number", () => {
    expect(yml).toContain("--flavor prod -t lib/main_prod.dart --build-number");
    expect(yml).toContain("--flavor next -t lib/main_next.dart --build-number");
  });

  it("the build number only grows: the pubspec's own as the floor plus the run number", () => {
    expect(yml).toContain("build=$((floor + GITHUB_RUN_NUMBER))");
  });

  it("publishes to one rolling release, from a job of its own that may write but never holds the key", () => {
    const doc = yml.slice(yml.indexOf("\n  publish:"));
    expect(doc).toContain("needs: release");
    expect(doc).toContain("if: github.ref == 'refs/heads/main'");
    expect(doc).toMatch(/permissions:\n {6}contents: write/);
    expect(doc).not.toContain("secrets.");
    expect(doc).not.toContain("zaki.p12");
    // the only `contents: write` of the file is that job's
    expect(yml.match(/contents: write/g)).toHaveLength(1);
    expect(doc).toContain("gh release upload flutter-latest");
    expect(doc).toContain("--clobber");
    expect(doc).toContain("scripts/make-update-manifest.mjs");
  });
});
