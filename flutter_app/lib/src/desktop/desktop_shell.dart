import 'dart:async';
import 'dart:io' show Platform, exit;
import 'dart:ui' show Rect, Size;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import '../i18n/i18n.dart';
import 'window_state.dart';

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

  /// How many chats wait unread: the icon by the clock says so (its tip and its menu), the way Telegram Desktop's does.
  void setUnread(int count);

  /// Ctrl+Q / «إغلاق البرنامج»: really ends the program (closing the window only hides it).
  Future<void> quit();

  /// The program drew its own title bar (the system's is gone): true only after [start] took it away.
  bool get ownsTitleBar;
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
  @override
  void setUnread(int count) {}
  @override
  Future<void> quit() async {}
  @override
  bool get ownsTitleBar => false;
}

final desktopShellProvider = Provider<DesktopShell>((ref) => _NoShell());

/// Whether the program was started by Windows at sign-in, without a window (the installer's startup entry passes this).
bool startedHidden(List<String> args) => args.contains(trayArgument);

const String trayArgument = '--tray';

class WindowsShell with TrayListener, WindowListener implements DesktopShell {
  WindowsShell({this.store});

  /// Where the window's place is kept; null: not remembered.
  final WindowStateStore? store;
  bool _ownBar = false;
  Timer? _saving;
  int _unread = 0;

  @override
  bool get ownsTitleBar => _ownBar;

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
      // the system's bar goes (the program draws its own: `DesktopTitleBar`); the frame stays, so the edges still resize and snap
      await windowManager.setTitleBarStyle(TitleBarStyle.hidden);
      _ownBar = true;
      await windowManager.setMinimumSize(const Size(380, 480));
      await _restore();
      // the runner shows the window itself on its first frame, and not at all when started with `--tray`
      if (hidden) await windowManager.hide();
      await trayManager.setIcon(_icon);
      await trayManager.setToolTip(tr('desktop.tray.tip'));
      await _menu();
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

  Future<void> _menu() => trayManager.setContextMenu(Menu(items: <MenuItem>[
        MenuItem(key: _openKey, label: _unread > 0 ? '${tr('desktop.tray.open')} · ${tr('desktop.tray.unread', <String, Object?>{'n': _unread})}' : tr('desktop.tray.open')),
        MenuItem(key: _updateKey, label: tr('desktop.tray.update')),
        MenuItem.separator(),
        MenuItem(key: _quitKey, label: tr('desktop.tray.quit')),
      ]));

  @override
  void setUnread(int count) {
    if (!_ready || count == _unread) return;
    _unread = count;
    // the tip (hover) and the menu carry the number; the icon itself stays the program's
    unawaited(trayManager.setToolTip(count > 0 ? '${tr('desktop.tray.tip')}\n${tr('desktop.tray.unread', <String, Object?>{'n': count})}' : tr('desktop.tray.tip')).then((_) => _menu()).catchError((_) {}));
  }

  /// Puts the window where it was: its saved place, kept inside the screens there are now; maximised again if it was.
  Future<void> _restore() async {
    final saved = await store?.read();
    if (saved == null) return;
    try {
      final displays = <Rect>[
        for (final d in await screenRetriever.getAllDisplays())
          Rect.fromLTWH(d.visiblePosition?.dx ?? 0, d.visiblePosition?.dy ?? 0, (d.visibleSize ?? d.size).width, (d.visibleSize ?? d.size).height),
      ];
      final fit = fitToDisplays(saved.rect, displays);
      if (fit != null) await windowManager.setBounds(fit);
      if (saved.maximized && fit != null) await windowManager.maximize();
    } catch (_) {
      // the default place
    }
  }

  /// Kept a moment after the person stops dragging, not at every pixel; a maximised window keeps the place it had BEFORE (and says it is maximised).
  void _remember() {
    final store = this.store;
    if (store == null) return;
    _saving?.cancel();
    _saving = Timer(const Duration(milliseconds: 500), () async {
      try {
        final max = await windowManager.isMaximized();
        if (max) {
          final before = await store.read();
          if (before != null) {
            await store.write(SavedWindow(x: before.x, y: before.y, width: before.width, height: before.height, maximized: true));
            return;
          }
        }
        final b = await windowManager.getBounds();
        await store.write(SavedWindow(x: b.left, y: b.top, width: b.width, height: b.height, maximized: max));
      } catch (_) {
        // not remembered this time
      }
    });
  }

  @override
  void onWindowResized() => _remember();
  @override
  void onWindowMoved() => _remember();
  @override
  void onWindowMaximize() => _remember();
  @override
  void onWindowUnmaximize() => _remember();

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

  @override
  Future<void> quit() => _quit();

  Future<void> _quit() async {
    try {
      await trayManager.destroy();
    } catch (_) {
      // the icon goes with the program
    }
    exit(0);
  }
}
