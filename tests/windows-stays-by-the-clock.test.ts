import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

/**
 * The Windows program that stays by the clock (Ahmad's order of 2026-12-16: a call rings even when its window is closed). The behaviour is Dart (`desktop_shell.dart`,
 * proven by the Flutter tests) and native (the runner and the installer, which only CI's Windows job can build): these pins keep the pieces that make it work from being
 * dropped by accident.
 */
const read = (p: string) => readFileSync(new URL(`../${p}`, import.meta.url), "utf8");

describe("the Windows program stays after its window is closed", () => {
  it("one copy runs per person: a second start hands over to the first one and ends", () => {
    const main = read("flutter_app/windows/runner/main.cpp");
    expect(main).toContain("CreateMutexW");
    expect(main).toContain("ERROR_ALREADY_EXISTS");
    expect(main).toContain("FLUTTER_RUNNER_WIN32_WINDOW");
    // the check comes before the window is made
    expect(main.indexOf("ERROR_ALREADY_EXISTS")).toBeLessThan(main.indexOf("window.Create"));
  });

  it("the installer offers to start it with Windows with no window (`--tray`), per person, and the entry goes with the uninstall", () => {
    const iss = read("flutter_app/windows/installer/zaki.iss");
    expect(iss).toMatch(/\[Tasks\][\s\S]*Name: "startup"/);
    expect(iss).toMatch(/Root: HKCU; Subkey: "Software\\Microsoft\\Windows\\CurrentVersion\\Run"/);
    expect(iss).toContain("--tray");
    expect(iss).toContain("uninsdeletevalue");
    expect(iss).toContain("PrivilegesRequired=lowest");
  });

  it("the program reads `--tray` and a ring brings the window up and sounds", () => {
    expect(read("flutter_app/lib/src/desktop/desktop_shell.dart")).toContain("const String trayArgument = '--tray'");
    expect(read("flutter_app/lib/src/calls/call_ring.dart")).toMatch(/desktopShellProvider\)\.bringToFront\(\)/);
    expect(read("flutter_app/lib/src/calls/call_ring.dart")).toContain("Platform.isWindows ? WindowsRingTone()");
    expect(read("flutter_app/lib/main.dart")).toContain("args: args");
    expect(read("flutter_app/lib/main_next.dart")).toContain("args: args");
  });

  it("the ring sound and the tray icon are bundled, and the ring is the site's own file", () => {
    const pubspec = read("flutter_app/pubspec.yaml");
    expect(pubspec).toContain("assets/tray/zaki.ico");
    expect(pubspec).toContain("assets/sounds/ring.mp3");
    const a = readFileSync(new URL("../flutter_app/assets/sounds/ring.mp3", import.meta.url));
    const b = readFileSync(new URL("../public/sounds/ring.mp3", import.meta.url));
    expect(a.equals(b)).toBe(true);
    const icon = readFileSync(new URL("../flutter_app/assets/tray/zaki.ico", import.meta.url));
    const app = readFileSync(new URL("../flutter_app/windows/runner/resources/app_icon.ico", import.meta.url));
    expect(icon.equals(app)).toBe(true);
  });
});
