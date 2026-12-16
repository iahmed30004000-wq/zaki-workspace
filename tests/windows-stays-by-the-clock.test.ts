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

  it("started with `--tray` no window is shown by the runner, and a second copy started that way shows nothing; the other copy is found by class AND title", () => {
    const win = read("flutter_app/windows/runner/flutter_window.cpp");
    expect(win).toContain('L"--tray"');
    expect(win).toMatch(/if \(!startHidden\) \{\s*flutter_controller_->engine\(\)->SetNextFrameCallback/);
    const main = read("flutter_app/windows/runner/main.cpp");
    expect(main).toContain('L"--tray"');
    expect(main).toMatch(/FindWindowW\(L"FLUTTER_RUNNER_WIN32_WINDOW", kWindowTitle\)/);
    expect(main).toContain("window.Create(kWindowTitle");
  });

  it("an update ends the running program first and opens it again with no window", () => {
    const iss = read("flutter_app/windows/installer/zaki.iss");
    expect(iss).toContain("taskkill.exe");
    expect(iss).toContain("zaki_workspace.exe /F");
    expect(iss).toMatch(/Parameters: "--tray"; Flags: nowait runasoriginaluser; Check: WizardSilent/);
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
    expect(read("flutter_app/lib/src/calls/call_ring.dart")).toMatch(/if \(Platform.isWindows\) \{\s*final tone = WindowsRingTone\(\)/);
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
