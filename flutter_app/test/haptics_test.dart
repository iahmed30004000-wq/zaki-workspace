import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/chat/ui/swipe_reply.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

/// THE LIGHT BUZZ AND THE SWIPE TO REPLY (the site's `hapticTick` and `swipe-reply.ts`): a long press, a swipe that reaches its trigger, and a reaction each buzz once.
void main() {
  group('the swipe\'s rules are the site\'s', () {
    test('the bubble follows the finger up to the trigger, then with a little resistance, never past 96', () {
      expect(replyPullOf(-5), 0);
      expect(replyPullOf(0), 0);
      expect(replyPullOf(30), 30);
      expect(replyPullOf(64), 64);
      expect(replyPullOf(100), closeTo(64 + 36 * 0.3, 1e-9));
      expect(replyPullOf(1000), 96);
    });

    test('lifting at 64 or more starts the reply, lifting before does not', () {
      expect(commitsReply(63.9), isFalse);
      expect(commitsReply(64), isTrue);
    });
  });

  group('on the screen', () {
    late List<String> buzzes;

    Future<FakeChatServer> open(WidgetTester tester, {bool canPost = true, bool oversight = false}) async {
      buzzes = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') buzzes.add(call.arguments as String);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final api = FakeApi(signedIn: true);
      final server = FakeChatServer(api);
      server.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
      server.messages['dm1'] = <Map<String, dynamic>>[msg('m1', at: '2026-12-12T07:00:00.000Z'), msg('m2', mine: true, status: 'read', at: '2026-12-12T07:01:00.000Z')];
      server.header('dm1', canPost: canPost, oversight: oversight);
      final r = rig(api: api);
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('dm1')));
      await tester.pumpAndSettle();
      buzzes.clear();
      return server;
    }

    testWidgets('a pull toward the end past the trigger starts the reply, and buzzes once', (tester) async {
      await open(tester);
      await tester.drag(find.byKey(const Key('bubble-m1')), const Offset(-90, 0));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('composer-context')), findsOneWidget, reason: 'the quote is over the field');
      expect(buzzes, <String>['HapticFeedbackType.lightImpact']);
    });

    testWidgets('a short pull, a pull the other way, and a vertical scroll start nothing and do not buzz', (tester) async {
      await open(tester);
      await tester.drag(find.byKey(const Key('bubble-m1')), const Offset(-30, 0));
      await tester.pumpAndSettle();
      await tester.drag(find.byKey(const Key('bubble-m1')), const Offset(120, 0));
      await tester.pumpAndSettle();
      await tester.drag(find.byKey(const Key('bubble-m1')), const Offset(0, 60));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('composer-context')), findsNothing);
      expect(buzzes, isEmpty);
    });

    testWidgets('the bubble follows the finger while it is down and settles back after', (tester) async {
      await open(tester);
      final before = tester.getTopLeft(find.byKey(const Key('bubble-m1')));
      final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('bubble-m1'))));
      await g.moveBy(const Offset(-20, 0));
      await g.moveBy(const Offset(-30, 0));
      await tester.pump();
      expect(tester.getTopLeft(find.byKey(const Key('bubble-m1'))).dx, lessThan(before.dx - 20), reason: 'it follows');
      expect(find.byKey(const Key('swipe-reply-mark')), findsOneWidget, reason: 'the arrow it uncovers');
      await g.up();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(const Key('bubble-m1'))).dx, closeTo(before.dx, 0.5));
    });

    testWidgets('where I may not write, or only watch in silence, there is no swipe', (tester) async {
      await open(tester, canPost: false);
      await tester.drag(find.byKey(const Key('bubble-m1')), const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('composer-context')), findsNothing);
      expect(buzzes, isEmpty);
    });

    testWidgets('a long press on a message buzzes once as the menu opens', (tester) async {
      await open(tester);
      await tester.longPress(find.byKey(const Key('bubble-m1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('overlay-menu')), findsOneWidget);
      expect(buzzes, <String>['HapticFeedbackType.lightImpact']);
    });

    testWidgets('a reaction buzzes once', (tester) async {
      await open(tester);
      await tester.longPress(find.byKey(const Key('bubble-m1')));
      await tester.pumpAndSettle();
      buzzes.clear();
      await tester.tap(find.byKey(const Key('react-🔥')));
      await tester.pumpAndSettle();
      expect(buzzes, <String>['HapticFeedbackType.lightImpact']);
    });
  });
}
