import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/desktop/window_controls.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';

import 'golden/desktop_test.dart' show asDesktop;
import 'golden/support/tour.dart';

void main() {
  Future<Tour> open(WidgetTester tester, {double width = 1100}) async {
    asDesktop(tester, size: Size(width, 720));
    return openTour(tester, extra: [ownTitleBarProvider.overrideWithValue(true), desktopFrameProvider.overrideWithValue(true)]);
  }

  testWidgets('☰ slides the panel in from the left over a dimmed window: the account, Telegram\'s lines, the places, night mode, the version', (tester) async {
    await open(tester);
    expect(find.byKey(const Key('menu-name')), findsNothing, reason: 'closed: nothing of it is drawn');
    await tester.tap(find.byKey(const Key('rail-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('menu-drawer')), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const Key('menu-drawer'))).dx, 0);
    expect(find.byKey(const Key('menu-name')), findsOneWidget);
    for (final k in <String>['menu-profile', 'menu-group', 'menu-contacts', 'menu-saved', 'menu-today', 'menu-work', 'menu-library', 'menu-settings', 'menu-night']) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: k);
    }
    expect(find.byKey(const Key('menu-version')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('menu-version'))).data, startsWith(tr('desktop.menu.version', <String, Object?>{'version': ''}).split('—').first));
  });

  testWidgets('a click on the dim, or Esc, closes it; a line goes where it says and closes it', (tester) async {
    final t = await open(tester);
    await tester.tap(find.byKey(const Key('rail-menu')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(900, 400));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('menu-name')), findsNothing);
    await tester.tap(find.byKey(const Key('rail-menu')));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('menu-name')), findsNothing);
    await tester.tap(find.byKey(const Key('rail-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-contacts')));
    await tester.pumpAndSettle();
    expect(t.router.routerDelegate.currentConfiguration.uri.path, '/people');
    expect(find.byKey(const Key('menu-name')), findsNothing);
  });

  testWidgets('«Night Mode» is a switch that reads the theme, and pressing it asks the site for the other one', (tester) async {
    final t = await open(tester);
    await tester.tap(find.byKey(const Key('rail-menu')));
    await tester.pumpAndSettle();
    final before = tester.widget<Switch>(find.byKey(const Key('menu-night-switch'))).value;
    await tester.tap(find.byKey(const Key('menu-night')));
    await tester.pumpAndSettle();
    expect(t.api.calls.where((c) => c.contains('/api/me/theme')), hasLength(1));
    expect(before, isTrue, reason: 'the tour opens in the night theme');
  });
}
