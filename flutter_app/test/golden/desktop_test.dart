import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/desktop/window_controls.dart';
import 'package:zaki_workspace/src/net/api_result.dart';

import 'support/shots.dart';
import 'support/tour.dart';

/// THE WINDOWS PROGRAM, AS PICTURES: the window at a laptop's size (1100 × 720, density 1) with its own title bar. Each phase of the desktop layout adds its pictures
/// here (`goldens/desktop/<theme>/<phase>_<screen>.png`).
const Size desktopWindow = Size(1100, 720);

void asDesktop(WidgetTester tester, {Size size = desktopWindow}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding.zero;
  tester.view.viewPadding = FakeViewPadding.zero;
  addTearDown(tester.view.reset);
}

void desktopTest(String description, Future<void> Function(WidgetTester tester) body) {
  testWidgets(description, (tester) async {
    asDesktop(tester);
    debugDisableShadows = false;
    try {
      await body(tester);
    } finally {
      debugDisableShadows = true;
    }
  });
}

void main() {
  for (final theme in <String>['night', 'tg-day']) {
    group('[$theme]', () {
      final on = [ownTitleBarProvider.overrideWithValue(true), desktopFrameProvider.overrideWithValue(true)];

      desktopTest('phase 1: the window with its own title bar (minimise · maximise · close)', (tester) async {
        await openTour(tester, theme: theme, extra: on);
        expect(find.byKey(const Key('win-close')), findsOneWidget);
        await shot(tester, 'desktop/$theme/phase1_window');
      });

      desktopTest('phase 2: the folders rail, the chats column and the empty pane', (tester) async {
        await openTour(tester, theme: theme, extra: on);
        await settleAssetImages(tester);
        expect(find.byKey(const Key('empty-pane')), findsOneWidget);
        await shot(tester, 'desktop/$theme/phase2_columns');
      });

      desktopTest('phase 2: a chat open in the pane, its row marked in the list', (tester) async {
        await openTour(tester, theme: theme, extra: on);
        await tester.tap(find.byKey(const ValueKey<String>('dm1')));
        await tester.pumpAndSettle();
        await settleAssetImages(tester);
        await shot(tester, 'desktop/$theme/phase2_open_chat');
      });

      desktopTest('phase 3: the conversation\'s bar and the info panel on the right', (tester) async {
        final t = await openTour(tester, theme: theme, extra: on);
        final inner = t.api.server!;
        t.api.server = (method, path, query, body) async => path == '/api/chat/conversations/dm1/media' && query['counts'] == '1'
            ? const Ok<Map<String, dynamic>>(<String, dynamic>{'counts': <String, dynamic>{'IMAGE': 14, 'VIDEO': 3, 'FILE': 8, 'AUDIO': 6, 'LINK': 21}, 'parts': <String, dynamic>{'GIF': 2, 'MUSIC': 1}})
            : inner(method, path, query, body);
        await tester.tap(find.byKey(const ValueKey<String>('dm1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('conv-info-toggle')));
        await tester.pumpAndSettle();
        await settleAssetImages(tester);
        expect(find.byKey(const Key('info-panel')), findsOneWidget);
        await shot(tester, 'desktop/$theme/phase3_info_panel');
      });

      desktopTest('phase 5: the ☰ panel slid in over the dimmed window', (tester) async {
        await openTour(tester, theme: theme, extra: on);
        await tester.tap(find.byKey(const Key('rail-menu')));
        await tester.pumpAndSettle();
        await settleAssetImages(tester);
        expect(find.byKey(const Key('menu-drawer')), findsOneWidget);
        await shot(tester, 'desktop/$theme/phase5_menu');
      });

      desktopTest('phase 3: a right click on a chat — the menu at the mouse', (tester) async {
        await openTour(tester, theme: theme, extra: on);
        await tester.tap(find.byKey(const ValueKey<String>('dm1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey<String>('g2')), kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
        await tester.pumpAndSettle();
        await settleAssetImages(tester);
        expect(find.byKey(const Key('dm-leave')), findsOneWidget);
        await shot(tester, 'desktop/$theme/phase3_chat_menu');
      });

      desktopTest('phase 3: a right click on a message — reactions, the actions, when it was sent', (tester) async {
        await openTour(tester, theme: theme, extra: on);
        await tester.tap(find.byKey(const ValueKey<String>('dm1')));
        await tester.pumpAndSettle();
        final bubbles = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('bubble-'));
        final shown = bubbles.evaluate().where((e) {
          final p = tester.getCenter(find.byElementPredicate((x) => x == e));
          return p.dx > 500 && p.dy > 200 && p.dy < 420;
        }).toList();
        await tester.tap(find.byElementPredicate((x) => x == shown.first), kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
        await tester.pumpAndSettle();
        await settleAssetImages(tester);
        expect(find.byKey(const Key('dm-reply')), findsOneWidget);
        await shot(tester, 'desktop/$theme/phase3_message_menu');
      });

      testWidgets('phase 2: a narrower window — the list folds to round pictures', (tester) async {
        asDesktop(tester, size: const Size(800, 640));
        debugDisableShadows = false;
        try {
          await openTour(tester, theme: theme, extra: on);
          await tester.tap(find.byKey(const ValueKey<String>('g2')));
          await tester.pumpAndSettle();
          await settleAssetImages(tester);
          await shot(tester, 'desktop/$theme/phase2_pictures_only');
        } finally {
          debugDisableShadows = true;
        }
      });
    });
  }
}
