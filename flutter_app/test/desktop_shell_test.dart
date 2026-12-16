import 'dart:io' show Platform;

import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/desktop/desktop_shell.dart';

void main() {
  group('the Windows program that stays by the clock', () {
    test('Windows starts it with no window only when the startup entry says so', () {
      expect(startedHidden(const <String>['--tray']), isTrue);
      expect(startedHidden(const <String>[]), isFalse);
      expect(startedHidden(const <String>['--other']), isFalse);
    });

    test('off Windows nothing happens: no window is hidden, no icon is drawn, nothing throws', () async {
      final shell = WindowsShell();
      await shell.start(hidden: true);
      await shell.bringToFront();
    }, skip: Platform.isWindows);
  });
}
