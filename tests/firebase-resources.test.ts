import { describe, expect, it } from "vitest";
import { readFileSync } from "node:fs";
import { firebaseResources } from "../scripts/firebase-resources.mjs";

/** The values the push service reads, written from the owner's google-services.json: both apps, nothing invented, nothing left half-written. */
const file = {
  project_info: { project_number: "123456789012", project_id: "zaki-test-1", storage_bucket: "zaki-test-1.firebasestorage.app" },
  client: [
    { client_info: { mobilesdk_app_id: "1:123456789012:android:prod", android_client_info: { package_name: "io.zakiai.workspace" } }, api_key: [{ current_key: "AIzaProdKey" }] },
    { client_info: { mobilesdk_app_id: "1:123456789012:android:next", android_client_info: { package_name: "io.zakiai.workspace.next" } }, api_key: [{ current_key: "AIzaNextKey" }] },
  ],
};

describe("scripts/firebase-resources.mjs", () => {
  it("writes the app's own id and key for each package, with the project's number and name", () => {
    const next = firebaseResources(file, "io.zakiai.workspace.next");
    expect(next).toContain('<string name="google_app_id" translatable="false">1:123456789012:android:next</string>');
    expect(next).toContain('<string name="google_api_key" translatable="false">AIzaNextKey</string>');
    expect(next).toContain('<string name="gcm_defaultSenderId" translatable="false">123456789012</string>');
    expect(next).toContain('<string name="project_id" translatable="false">zaki-test-1</string>');
    expect(next).not.toContain("AIzaProdKey");
    expect(firebaseResources(file, "io.zakiai.workspace")).toContain("android:prod");
  });

  it("stops with a word when the file has no app for the package, or half an app", () => {
    expect(() => firebaseResources(file, "io.example.other")).toThrow(/no app for the package/);
    expect(() => firebaseResources({ project_info: file.project_info, client: [{ client_info: { android_client_info: { package_name: "io.zakiai.workspace" } } }] }, "io.zakiai.workspace")).toThrow(/no app id or API key/);
    expect(() => firebaseResources({ client: file.client }, "io.zakiai.workspace")).toThrow(/project_info/);
  });

  it("escapes what it writes (a value can never break the XML)", () => {
    const evil = { ...file, project_info: { ...file.project_info, project_id: 'a<b>"c' } };
    const out = firebaseResources(evil, "io.zakiai.workspace");
    expect(out).toContain("a&lt;b&gt;&quot;c");
  });

  it("the release workflow writes the files from a secret, never prints it, removes it at once, and git ignores the results", () => {
    const yml = readFileSync(".github/workflows/flutter-release.yml", "utf8");
    expect(yml).toContain("FIREBASE_JSON: ${{ secrets.FIREBASE_GOOGLE_SERVICES_JSON }}");
    expect(yml).toContain('rm -f "$RUNNER_TEMP/google-services.json"');
    expect(yml.indexOf("firebase-resources.mjs")).toBeLessThan(yml.indexOf("flutter build apk --release --flavor prod"));
    expect(yml).not.toMatch(/echo .*FIREBASE_JSON/);
    const ignore = readFileSync("flutter_app/.gitignore", "utf8");
    expect(ignore).toContain("/android/app/src/prod/res/values/firebase.xml");
    expect(ignore).toContain("/android/app/src/next/res/values/firebase.xml");
  });
});

describe("what cannot be a string resource", () => {
  it("refuses a value that starts like a reference or carries a backslash or a line break, and writes no crash-reporting key", () => {
    const good = {
      project_info: { project_id: "p", project_number: "1" },
      client: [{ client_info: { mobilesdk_app_id: "1:1:android:a", android_client_info: { package_name: "io.x" } }, api_key: [{ current_key: "k" }] }],
    };
    expect(firebaseResources(good, "io.x")).not.toContain("crash_reporting");
    for (const bad of ["@string/x", "?attr/x", "a\\b", "a\nb"]) {
      const j = JSON.parse(JSON.stringify(good));
      j.client[0].api_key[0].current_key = bad;
      expect(() => firebaseResources(j, "io.x")).toThrow();
    }
  });
});
