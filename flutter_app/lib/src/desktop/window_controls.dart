import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

/// THE WINDOW'S OWN BUTTONS, as the title bar draws them (Telegram Desktop draws its own, the system's bar being gone): minimise, maximise or restore,
/// close (which hides to the icon by the clock — `WindowsShell.onWindowClose`), and a drag from the bar. A test uses the stand-in.
abstract class WindowControls {
  /// Whether the window fills the screen now (the middle button draws «restore» then).
  ValueListenable<bool> get maximized;
  Future<void> minimize();
  Future<void> toggleMaximize();
  Future<void> close();

  /// A press on the bar: the system moves the window (and snaps it to a screen edge, as it does for any window).
  Future<void> startDrag();
}

class NoWindowControls implements WindowControls {
  @override
  final ValueNotifier<bool> maximized = ValueNotifier<bool>(false);
  @override
  Future<void> minimize() async {}
  @override
  Future<void> toggleMaximize() async {}
  @override
  Future<void> close() async {}
  @override
  Future<void> startDrag() async {}
}

final windowControlsProvider = Provider<WindowControls>((ref) => NoWindowControls());

/// Whether the program draws its own title bar: only the Windows program, and only when its shell took the system's bar away (`WindowsShell.start`).
final ownTitleBarProvider = Provider<bool>((ref) => false);

class WindowManagerControls with WindowListener implements WindowControls {
  WindowManagerControls() {
    if (Platform.isWindows) windowManager.addListener(this);
  }

  @override
  final ValueNotifier<bool> maximized = ValueNotifier<bool>(false);

  @override
  void onWindowMaximize() => maximized.value = true;
  @override
  void onWindowUnmaximize() => maximized.value = false;

  @override
  Future<void> minimize() => windowManager.minimize();

  @override
  Future<void> toggleMaximize() async {
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  @override
  Future<void> close() => windowManager.close();

  @override
  Future<void> startDrag() => windowManager.startDragging();
}
