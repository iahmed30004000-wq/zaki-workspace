import 'dart:async';
import 'dart:io' show Platform, exit;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import '../i18n/i18n.dart';

/// THE WINDOWS PROGRAM THAT STAYS (Ahmad's order of 2026-12-16: a call rings even when the program's window is closed). Closing the window does not end the
/// program: it hides the window and leaves a small icon by the clock; the program goes on holding the site's live line, so a call that rings opens the
/// window in front of everything and sounds the ring (`CallRinger.ring` → [bringToFront]; the sound is `WindowsRingTone`). «إغلاق البرنامج» in the icon's
/// menu really ends it. A copy that is started while another runs (the program starts with Windows, then the person opens it) hands over to the first one
/// (`windows/runner/main.cpp`). Off Windows nothing here does anything. A test uses the stand-in.
abstract class DesktopShell {
  /// Sets the window up: close hides it, the tray icon appears. [hidden]: started by Windows at sign-in (`--tray`): no window until a call or a click.
  Future<void> start({required bool hidden});

  /// A call rings: the window comes up in front (from the tray, from the taskbar, from behind other windows).
  Future<void> bringToFront();

  /// «شيّك على تحديث» in the icon's menu: set by the app, which opens the page that shows the answer and looks.
  set onCheckUpdate(void Function()? f);

  /// The window is on screen and in use (visible, not minimised, in focus): what it shows itself needs no toast. False where there is no such window.
  Future<bool> inFront();
}

class _NoShell implements DesktopShell {
  @override
  Future<void> start({required bool hidden}) async {}
  @override
  Future<void> bringToFront() async {}
  @override
  set onCheckUpdate(void Function()? f) {}
  @override
  Future<bool> inFront() async => true;
}

final desktopShellProvider = Provider<DesktopShell>((ref) => _NoShell());

/// Whether the program was started by Windows at sign-in, without a window (the installer's startup entry passes this).
bool startedHidden(List<String> args) => args.contains(trayArgument);

const String trayArgument = '--tray';

class WindowsShell with TrayListener, WindowListener implements DesktopShell {
  /// The window may be hidden by a close only once the icon that brings it back exists: with no icon a hidden program could not be reached.
  bool _ready = false;
  Timer? _onTop;

  static const String _openKey = 'open';
  static const String _updateKey = 'update';
  static const String _quitKey = 'quit';
  void Function()? _onCheckUpdate;

  @override
  set onCheckUpdate(void Function()? f) => _onCheckUpdate = f;
  static const String _icon = 'assets/tray/zaki.ico';

  @override
  Future<void> start({required bool hidden}) async {
    if (!Platform.isWindows) return;
    try {
      await windowManager.ensureInitialized();
      await windowManager.setPreventClose(true);
      windowManager.addListener(this);
      // the runner shows the window itself on its first frame, and not at all when started with `--tray`
      if (hidden) await windowManager.hide();
      await trayManager.setIcon(_icon);
      await trayManager.setToolTip(tr('desktop.tray.tip'));
      await trayManager.setContextMenu(Menu(items: <MenuItem>[
        MenuItem(key: _openKey, label: tr('desktop.tray.open')),
        MenuItem(key: _updateKey, label: tr('desktop.tray.update')),
        MenuItem.separator(),
        MenuItem(key: _quitKey, label: tr('desktop.tray.quit')),
      ]));
      trayManager.addListener(this);
      _ready = true;
    } catch (_) {
      // no tray: the window then closes like any other window (the program is only a program), and is shown if it was started without one
      _ready = false;
      try {
        await windowManager.setPreventClose(false);
        await windowManager.show();
      } catch (_) {
        // nothing more to undo
      }
    }
  }

  @override
  Future<void> bringToFront() async {
    if (!Platform.isWindows) return;
    try {
      final visible = await windowManager.isVisible();
      final minimized = await windowManager.isMinimized();
      // a window the person is already looking at is left alone (no stolen focus, no flicker)
      if (visible && !minimized && await windowManager.isFocused()) return;
      if (!visible) await windowManager.show();
      if (minimized) await windowManager.restore();
      // Windows does not let a background program take the front by asking: sitting on top for a moment does
      await windowManager.setAlwaysOnTop(true);
      await windowManager.focus();
      _onTop?.cancel();
      _onTop = Timer(const Duration(seconds: 2), () async {
        try {
          await windowManager.setAlwaysOnTop(false);
        } catch (_) {
          // the window stays on top until the next ring: harmless
        }
      });
    } catch (_) {
      // the ring still shows and sounds wherever the window is
    }
  }

  @override
  Future<bool> inFront() async {
    if (!Platform.isWindows) return true;
    try {
      return await windowManager.isVisible() && !await windowManager.isMinimized() && await windowManager.isFocused();
    } catch (_) {
      return false;
    }
  }

  /// The close button: the window goes, the program stays (and rings).
  @override
  void onWindowClose() {
    if (_ready) unawaited(windowManager.hide());
  }

  @override
  void onTrayIconMouseDown() {
    unawaited(_open());
  }

  @override
  void onTrayIconRightMouseDown() {
    unawaited(trayManager.popUpContextMenu());
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    if (menuItem.key == _openKey) {
      unawaited(_open());
    } else if (menuItem.key == _updateKey) {
      unawaited(_open().then((_) => _onCheckUpdate?.call()));
    } else if (menuItem.key == _quitKey) {
      unawaited(_quit());
    }
  }

  Future<void> _open() async {
    try {
      if (!await windowManager.isVisible()) await windowManager.show();
      if (await windowManager.isMinimized()) await windowManager.restore();
      await windowManager.focus();
    } catch (_) {
      // nothing to show
    }
  }

  Future<void> _quit() async {
    try {
      await trayManager.destroy();
    } catch (_) {
      // the icon goes with the program
    }
    exit(0);
  }
}
