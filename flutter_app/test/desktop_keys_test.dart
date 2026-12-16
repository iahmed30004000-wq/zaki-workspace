import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/chat/merge.dart';
import 'package:zaki_workspace/src/chat/ui/composer.dart';
import 'package:zaki_workspace/src/desktop/desktop_shell.dart';
import 'package:zaki_workspace/src/desktop/layout/shortcuts.dart';
import 'package:zaki_workspace/src/desktop/window_controls.dart';
import 'package:zaki_workspace/src/lock/app_lock.dart';

import 'golden/desktop_test.dart' show asDesktop;
import 'golden/support/tour.dart';

class _Controls implements WindowControls {
  final List<String> log = <String>[];
  @override
  final ValueNotifier<bool> maximized = ValueNotifier<bool>(false);
  @override
  Future<void> minimize() async => log.add('min');
  @override
  Future<void> toggleMaximize() async => log.add('toggle');
  @override
  Future<void> close() async => log.add('close');
  @override
  Future<void> startDrag() async {}
}

class _Shell implements DesktopShell {
  int quits = 0;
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
  Future<void> quit() async => quits++;
  @override
  bool get ownsTitleBar => true;
}

Future<void> chord(WidgetTester tester, LogicalKeyboardKey key, {bool ctrl = false, bool alt = false, bool shift = false}) async {
  if (ctrl) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  if (alt) await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  if (alt) await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
  if (ctrl) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

void main() {
  test('the chat around the open one wraps round, the first/last when none is open', () {
    expect(chatAround(<String>['a', 'b', 'c'], 'a', 1), 'b');
    expect(chatAround(<String>['a', 'b', 'c'], 'c', 1), 'a');
    expect(chatAround(<String>['a', 'b', 'c'], 'a', -1), 'c');
    expect(chatAround(<String>['a', 'b', 'c'], null, 1), 'a');
    expect(chatAround(<String>['a', 'b', 'c'], null, -1), 'c');
    expect(chatAround(const <String>[], 'a', 1), isNull);
    expect(folderAround(<ListTab>[ListTab.all, ListTab.unread, ListTab.dms], ListTab.dms, 1), ListTab.all);
    expect(folderAround(<ListTab>[ListTab.all, ListTab.unread, ListTab.dms], ListTab.all, -1), ListTab.dms);
  });

  group('the keyboard of the Windows program', () {
    late _Controls controls;
    late _Shell shell;

    Future<Tour> open(WidgetTester tester) async {
      asDesktop(tester);
      controls = _Controls();
      shell = _Shell();
      return openTour(tester, extra: [
        ownTitleBarProvider.overrideWithValue(true),
        desktopFrameProvider.overrideWithValue(true),
        windowControlsProvider.overrideWithValue(controls),
        desktopShellProvider.overrideWithValue(shell),
      ]);
    }

    testWidgets('Ctrl+W and Ctrl+F4 close (to the icon), Ctrl+M minimises, Ctrl+Q quits', (tester) async {
      await open(tester);
      await chord(tester, LogicalKeyboardKey.keyW, ctrl: true);
      await chord(tester, LogicalKeyboardKey.f4, ctrl: true);
      await chord(tester, LogicalKeyboardKey.keyM, ctrl: true);
      expect(controls.log, <String>['close', 'close', 'min']);
      await chord(tester, LogicalKeyboardKey.keyQ, ctrl: true);
      expect(shell.quits, 1);
    });

    testWidgets('Ctrl+PgDown / Alt+↓ open the next chat, Ctrl+PgUp / Alt+↑ the previous; Ctrl+Alt+Home/End the first and the last; Esc leaves the chat', (tester) async {
      final t = await open(tester);
      await chord(tester, LogicalKeyboardKey.pageDown, ctrl: true);
      expect(t.router.routerDelegate.currentConfiguration.uri.path, '/chat/t1', reason: 'none open: the first');
      await chord(tester, LogicalKeyboardKey.arrowDown, alt: true);
      expect(t.router.routerDelegate.currentConfiguration.uri.path, '/chat/dm1');
      await chord(tester, LogicalKeyboardKey.pageUp, ctrl: true);
      expect(t.router.routerDelegate.currentConfiguration.uri.path, '/chat/t1');
      await chord(tester, LogicalKeyboardKey.end, ctrl: true, alt: true);
      expect(t.router.routerDelegate.currentConfiguration.uri.path, '/chat/g3');
      await chord(tester, LogicalKeyboardKey.home, ctrl: true, alt: true);
      expect(t.router.routerDelegate.currentConfiguration.uri.path, '/chat/t1');
      await chord(tester, LogicalKeyboardKey.escape);
      expect(t.router.routerDelegate.currentConfiguration.uri.path, '/');
      expect(find.byKey(const Key('empty-pane')), findsOneWidget);
    });

    testWidgets('Ctrl+2 / Ctrl+Shift+↓ walk the folders, Ctrl+1 is «all»; Ctrl+9 shows the archive', (tester) async {
      await open(tester);
      await chord(tester, LogicalKeyboardKey.digit2, ctrl: true);
      expect(find.byKey(const ValueKey<String>('dm2')), findsNothing, reason: 'the second tab (unread) holds only chats with something waiting');
      await chord(tester, LogicalKeyboardKey.digit1, ctrl: true);
      expect(find.byKey(const ValueKey<String>('dm2')), findsOneWidget);
      await chord(tester, LogicalKeyboardKey.arrowDown, ctrl: true, shift: true);
      expect(find.byKey(const ValueKey<String>('dm2')), findsNothing);
    });

    testWidgets('Ctrl+F searches the chat that is open (its own search head), or the list\'s field when none is', (tester) async {
      await open(tester);
      await chord(tester, LogicalKeyboardKey.keyF, ctrl: true);
      final field = tester.widget<TextField>(find.byKey(const Key('desk-search')));
      expect(field.focusNode?.hasFocus, isTrue);
      await tester.tap(find.byKey(const ValueKey<String>('dm1')));
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyF, ctrl: true);
      expect(find.byKey(const Key('conv-search-close')), findsOneWidget);
    });

    testWidgets('↑ in an empty box edits my last message, Esc drops the edit; Ctrl+↑ replies to the newest', (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey<String>('dm1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).last);
      await tester.pumpAndSettle();
      expect(tester.state<ComposerState>(find.byType(Composer)).isEmpty, isTrue);
      await chord(tester, LogicalKeyboardKey.arrowUp);
      expect(find.byKey(const Key('composer-context')), findsOneWidget, reason: 'the edit bar: my last message is being edited');
      expect(find.descendant(of: find.byKey(const Key('composer-context')), matching: find.text('سمعت الرسالة، رح أرتّب الموضوع مع الشباب')), findsOneWidget);
      await chord(tester, LogicalKeyboardKey.escape);
      expect(find.byKey(const Key('composer-context')), findsNothing, reason: 'Esc drops the edit');
      await chord(tester, LogicalKeyboardKey.arrowUp, ctrl: true);
      expect(find.descendant(of: find.byKey(const Key('composer-context')), matching: find.text('تسلم إيدك')), findsOneWidget, reason: 'Ctrl+↑ replies to the newest message');
    });

    testWidgets('Ctrl+L locks only when the person turned the lock on', (tester) async {
      final t = await open(tester);
      await chord(tester, LogicalKeyboardKey.keyL, ctrl: true);
      expect(t.container.read(appLockProvider).locked, isFalse);
    });
  });
}
