import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/desktop/layout/columns.dart';
import 'package:zaki_workspace/src/desktop/window_controls.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';

import 'golden/desktop_test.dart' show asDesktop;
import 'golden/support/tour.dart';

Future<void> rightClick(WidgetTester tester, Finder f) async {
  await tester.tap(f, kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
  await tester.pumpAndSettle();
}

void main() {
  Future<Tour> open(WidgetTester tester) async {
    asDesktop(tester);
    return openTour(tester, extra: [ownTitleBarProvider.overrideWithValue(true), desktopFrameProvider.overrideWithValue(true)]);
  }

  group('right-click on a chat', () {
    testWidgets('a menu at the mouse: pin · archive · mute › · mark as unread (a private chat has no «leave»)', (tester) async {
      await open(tester);
      await rightClick(tester, find.byKey(const ValueKey<String>('dm1')));
      for (final k in <String>['dm-archive', 'dm-pin', 'dm-mute', 'dm-read']) {
        expect(find.byKey(Key(k)), findsOneWidget, reason: k);
      }
      // Telegram's order (pictures 04–05): Archive, then Pin, Mute ›, Mark as unread
      expect(tester.getTopLeft(find.byKey(const Key('dm-archive'))).dy < tester.getTopLeft(find.byKey(const Key('dm-pin'))).dy, isTrue);
      expect(find.byKey(const Key('dm-leave')), findsNothing, reason: 'the site never lets a private chat be left');
      // the menu opens where the mouse is (the row's place), and stays inside the window
      final box = tester.getRect(find.byKey(const Key('dm-pin')));
      expect(box.left >= 0 && box.right <= 1100 && box.bottom <= 720, isTrue);
    });

    testWidgets('«pin» asks the site and the row moves; a click outside, or Esc, closes the menu and does nothing', (tester) async {
      final t = await open(tester);
      await rightClick(tester, find.byKey(const ValueKey<String>('dm1')));
      await tester.tap(find.byKey(const Key('dm-pin')));
      await tester.pumpAndSettle();
      expect(t.api.calls.where((c) => c.startsWith('PUT /api/chat/conversations/dm1/me')), hasLength(1));
      await rightClick(tester, find.byKey(const ValueKey<String>('dm2')));
      expect(find.byKey(const Key('dm-pin')), findsOneWidget);
      await tester.tapAt(const Offset(900, 600));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('dm-pin')), findsNothing);
      await rightClick(tester, find.byKey(const ValueKey<String>('dm2')));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('dm-pin')), findsNothing);
      expect(t.api.calls.where((c) => c.startsWith('PUT /api/chat/conversations/dm2/me')), isEmpty);
    });

    testWidgets('«mute ›» opens «Mute for… ›» (the presets) and «Mute forever»; a group can be left, after an ask', (tester) async {
      final t = await open(tester);
      await rightClick(tester, find.byKey(const ValueKey<String>('g2')));
      expect(find.byKey(const Key('dm-leave')), findsOneWidget);
      await tester.tap(find.byKey(const Key('dm-mute')));
      await tester.pumpAndSettle();
      // Telegram's second menu: «Mute for… ›» and «Mute forever» (red)
      expect(find.byKey(const Key('dm-mute-for')), findsOneWidget);
      expect(find.byKey(const Key('dm-mute-forever')), findsOneWidget);
      await tester.tap(find.byKey(const Key('dm-mute-for')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('dm-mute-hour')), findsOneWidget);
      expect(find.byKey(const Key('dm-mute-week')), findsOneWidget);
      await tester.tap(find.byKey(const Key('dm-mute-day')));
      await tester.pumpAndSettle();
      expect(t.api.calls.where((c) => c.startsWith('PUT /api/chat/conversations/g2/me')), hasLength(1));
      await rightClick(tester, find.byKey(const ValueKey<String>('g2')));
      await tester.tap(find.byKey(const Key('dm-leave')));
      await tester.pumpAndSettle();
      expect(find.text(tr('desktop.menu.leave_ask', <String, Object?>{'name': 'المستودع'})), findsOneWidget);
      await tester.tap(find.byKey(const Key('leave-no')));
      await tester.pumpAndSettle();
      expect(t.api.calls.where((c) => c.startsWith('DELETE /api/chat/conversations/g2')), isEmpty);
      await rightClick(tester, find.byKey(const ValueKey<String>('g2')));
      await tester.tap(find.byKey(const Key('dm-leave')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('leave-yes')));
      await tester.pumpAndSettle();
      expect(t.api.calls.where((c) => c.startsWith('DELETE /api/chat/conversations/g2')), hasLength(1));
    });
  });

  group('right-click on a message', () {
    testWidgets('the reactions strip on top, then reply · pin · copy · forward · select, and when it was sent underneath', (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey<String>('dm1')));
      await tester.pumpAndSettle();
      final shown = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('bubble-'));
      final onScreen = shown.evaluate().where((e) {
        final p = tester.getCenter(find.byElementPredicate((x) => x == e));
        return p.dx > Cols.rail + Cols.chatsDefault + 40 && p.dy > 80 && p.dy < 600;
      }).toList();
      expect(onScreen, isNotEmpty);
      await rightClick(tester, find.byElementPredicate((x) => x == onScreen.last));
      expect(find.byKey(const Key('desk-react-👍')), findsOneWidget);
      // the pill of reactions floats ABOVE the menu, apart from it (picture 08)
      expect(tester.getBottomLeft(find.byKey(const Key('desk-react-👍'))).dy < tester.getTopLeft(find.byKey(const Key('dm-reply'))).dy, isTrue);
      expect(find.byKey(const Key('desk-react-more')), findsOneWidget, reason: '«⌄»: the whole panel');
      expect(find.byKey(const Key('dm-reply')), findsOneWidget);
      expect(find.byKey(const Key('dm-copy')), findsOneWidget);
      expect(find.byKey(const Key('dm-forward')), findsOneWidget);
      expect(find.byKey(const Key('dm-select')), findsOneWidget);
      expect(find.byKey(const Key('desk-sent-at')), findsOneWidget);
    });
  });
}
