import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/auth/session.dart';
import 'package:zaki_workspace/src/calls/call_engine.dart';
import 'package:zaki_workspace/src/calls/call_ring.dart';
import 'package:zaki_workspace/src/calls/ui/call_ring_view.dart';
import 'package:zaki_workspace/src/calls/ui/call_screen.dart';
import 'package:zaki_workspace/src/desktop/desktop_shell.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart';

import 'support/call_app.dart';
import 'support/call_fakes.dart';

/// The site writes a ring on the live line; the app asks for the call and shows it (a frame or two), then its arrival runs to the end.
Future<void> rang(WidgetTester tester, CallApp a, String callId) async {
  a.r.api.line.ring(callId);
  for (var i = 0; i < 3; i++) {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 200));
}

/// Somebody else's call: a private one from سارة unless told otherwise.
void Function(FakeCallServer, FakeRooms) theirs({String kind = 'DM', bool video = false, String? conversationTitle}) =>
    (s, _) => s.detail = callJson(kind: kind, video: video, startedByMe: false, startedBy: 'سارة', conversationTitle: conversationTitle);

Icon iconIn(WidgetTester tester, String key) => tester.widget<Icon>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(Icon)));

void main() {
  group('the ring while the app is open (F5b: the site\'s CallRing)', () {
    testWidgets('a private call takes the whole screen, right to left: the caller\'s picture, «سارة عم يرنّ عليك», «مكالمة صوت»; «رفض» at the right, «ردّ» at the left; the phone rings', (tester) async {
      final a = await boot(tester, setUp: theirs());
      await rang(tester, a, 'k9');
      expect(find.byKey(const Key('ring-screen')), findsOneWidget);
      expect(find.byKey(const Key('ring-card')), findsNothing);
      expect(find.text(tr('calls.ring.from', <String, Object?>{'name': 'سارة'})), findsOneWidget);
      expect(find.text('سارة عم يرنّ عليك'), findsOneWidget);
      expect(find.text(tr('calls.audio')), findsOneWidget);
      final screen = tester.getRect(find.byKey(const Key('ring-screen')));
      expect(screen, const Rect.fromLTWH(0, 0, 392, 850), reason: 'the whole screen');
      final decline = tester.getCenter(find.byKey(const Key('ring-decline')));
      final answer = tester.getCenter(find.byKey(const Key('ring-answer')));
      expect(decline.dx, greaterThan(answer.dx), reason: 'right to left: «رفض» first');
      expect(decline.dy, answer.dy);
      expect(answer.dy, greaterThan(850 - 16 - 40 - 100), reason: 'the buttons at the bottom, under the thumb');
      expect(tester.getSize(find.descendant(of: find.byKey(const Key('ring-answer')), matching: find.byType(GlassButton))), const Size.square(RingLook.action));
      expect(find.text(tr('calls.ring.answer')), findsOneWidget, reason: 'the word under the button');
      expect(find.text(tr('calls.ring.decline')), findsOneWidget);
      expect(a.r.tone.log, <String>['ring']);
    });

    testWidgets('a ring brings the Windows program\'s window up in front (it may be sitting by the clock with no window); a call already ringing does not ask twice', (tester) async {
      final shell = _FrontShell();
      final a = await boot(tester, setUp: theirs(), extra: <Override>[desktopShellProvider.overrideWithValue(shell)]);
      await rang(tester, a, 'k9');
      expect(shell.asked, 1);
      await rang(tester, a, 'k9');
      expect(shell.asked, 1, reason: 'the same call is one ring');
    });

    testWidgets('the ring tells the site this device is RINGING (the caller\'s «عم يرن…»), once per ring, and rings as long as the company says', (tester) async {
      final a = await boot(tester, setUp: (s, _) => s.detail = callJson(startedByMe: false, ringSeconds: 45));
      await rang(tester, a, 'k9');
      expect(a.calls.count('POST /api/calls/k9/ringing'), 1);
      await tester.pump(const Duration(seconds: 31));
      expect(find.byKey(const Key('ring-screen')), findsOneWidget, reason: 'the old 30 s no longer ends it: the company said 45');
      await tester.pump(const Duration(seconds: 15));
      expect(find.byKey(const Key('ring-screen')), findsNothing);
    });

    testWidgets('«ردّ» opens the call screen on that call and joins it; the ring goes quiet', (tester) async {
      final a = await boot(tester, setUp: theirs());
      await rang(tester, a, 'k9');
      await tester.tap(find.byKey(const Key('ring-answer')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ring-screen')), findsNothing);
      expect(find.byType(CallScreen), findsOneWidget);
      expect(a.ui.callId, 'k9');
      expect(a.ui.phase, CallPhase.live);
      expect(a.calls.asked, containsAllInOrder(<String>['GET /api/calls/k9', 'POST /api/calls/k9/token', 'POST /api/calls/k9/joined']));
      expect(a.calls.asked, isNot(contains('POST /api/calls/k9/decline')));
      expect(a.r.tone.log, <String>['ring', 'quiet']);
      expect(find.descendant(of: find.byKey(const Key('call-head')), matching: find.text('سارة')), findsOneWidget, reason: 'the caller names the call');
    });

    testWidgets('«رفض» tells the site (the caller hears it at once) and the ring goes; the page under it stays', (tester) async {
      final a = await boot(tester, setUp: theirs());
      await rang(tester, a, 'k9');
      await tester.tap(find.byKey(const Key('ring-decline')));
      await tester.pumpAndSettle();
      expect(a.calls.asked.last, 'POST /api/calls/k9/decline');
      expect(find.byKey(const Key('ring-screen')), findsNothing);
      expect(find.byType(CallScreen), findsNothing);
      expect(find.byKey(const Key('chat-list-title')), findsOneWidget);
      expect(a.r.tone.log, <String>['ring', 'quiet']);
    });

    testWidgets('a topic\'s ring is a glass card at the top, not the whole screen — with where it rings — and the page under it still works', (tester) async {
      final a = await boot(tester, setUp: theirs(kind: 'TOPIC', conversationTitle: 'إعلانات الشركة'));
      await rang(tester, a, 'k9');
      expect(find.byKey(const Key('ring-screen')), findsNothing);
      final card = tester.getRect(find.byKey(const Key('ring-card')));
      expect(card.top, 28 + 8);
      expect(card.left, 12);
      expect(card.right, 392 - 12);
      expect(tester.widget<Glass>(find.byKey(const Key('ring-card'))).tone, GlassTone.clear);
      // above the pages: the card's words still have the app's font and style, never Flutter's fallback (boxes underlined in yellow)
      TextStyle styleOf(String key) => tester.widget<RichText>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(RichText))).text.style!;
      expect(styleOf('ring-from').fontFamily, styleOf('chat-list-title').fontFamily);
      expect(styleOf('ring-kind').decoration, isNot(TextDecoration.underline));
      expect(find.text('${tr('calls.audio')} ${tr('calls.ring.in', <String, Object?>{'title': 'إعلانات الشركة'})}'), findsOneWidget);
      expect(tester.getSize(find.byKey(const Key('ring-answer'))), const Size.square(RingLook.cardAction));
      expect(tester.getCenter(find.byKey(const Key('ring-decline'))).dx, greaterThan(tester.getCenter(find.byKey(const Key('ring-answer'))).dx));
      // the page under the card answers a tap
      await tester.tap(find.text('فريق المبيعات'));
      await tester.pumpAndSettle();
      expect(a.c.read(callRingerProvider), isNotNull, reason: 'the ring stays over the next page');
      expect(find.byKey(const Key('ring-card')), findsOneWidget);
    });

    testWidgets('a video call says so, and «ردّ» shows the camera', (tester) async {
      final a = await boot(tester, setUp: theirs(video: true));
      await rang(tester, a, 'k9');
      expect(find.text(tr('calls.video')), findsOneWidget);
      expect(iconIn(tester, 'ring-answer').icon, Icons.videocam_rounded);
    });

    testWidgets('no ring for a call I am already in, for one that ended, or for one I answered on another device', (tester) async {
      final a = await boot(tester, setUp: theirs());
      await a.push(tester, '/call/k1?n=سارة');
      expect(a.ui.running, isTrue);
      final asked = a.calls.count('GET /api/calls/k1');
      await rang(tester, a, 'k1');
      expect(a.c.read(callRingerProvider), isNull);
      expect(a.calls.count('GET /api/calls/k1'), asked, reason: 'not even asked');

      a.calls.detail = callJson(startedByMe: false, startedBy: 'سارة', endedAt: '2026-12-13T09:01:00.000Z', endedHow: 'missed');
      await rang(tester, a, 'k8');
      expect(a.c.read(callRingerProvider), isNull);

      a.calls.detail = callJson(startedByMe: false, startedBy: 'سارة', answered: true);
      await rang(tester, a, 'k7');
      expect(a.c.read(callRingerProvider), isNull);
      expect(a.r.tone.log, isEmpty);
    });

    testWidgets('the call changing under the ring ends it once it is over for me (answered on another device, or ended), not before', (tester) async {
      final a = await boot(tester, setUp: theirs());
      await rang(tester, a, 'k9');
      a.r.api.line.changed('k9');
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('ring-screen')), findsOneWidget, reason: 'still ringing: somebody else joined');
      a.r.api.line.changed('k4');
      await tester.pump();
      expect(a.calls.count('GET /api/calls/k4'), 0, reason: 'another call is not this ring\'s business');

      a.calls.detail = callJson(startedByMe: false, startedBy: 'سارة', answered: true);
      a.r.api.line.changed('k9');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('ring-screen')), findsNothing);
      expect(a.calls.asked, isNot(contains('POST /api/calls/k9/decline')));
      expect(a.r.tone.log, <String>['ring', 'quiet']);
    });

    testWidgets('thirty seconds of ringing end it quietly; nothing is said to the site', (tester) async {
      final a = await boot(tester, setUp: theirs());
      await rang(tester, a, 'k9');
      await tester.pump(ringFor - const Duration(milliseconds: 300));
      expect(find.byKey(const Key('ring-screen')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.byKey(const Key('ring-screen')), findsNothing);
      expect(a.calls.asked, isNot(contains('POST /api/calls/k9/decline')));
      expect(a.r.tone.ringing, isFalse);
    });

    testWidgets('a newer ring takes the place of the older one, as on the site', (tester) async {
      final a = await boot(tester, setUp: theirs());
      await rang(tester, a, 'k9');
      a.calls.detail = callJson(startedByMe: false, startedBy: 'محمد العلي');
      await rang(tester, a, 'k8');
      expect(a.c.read(callRingerProvider)?.id, 'k8');
      expect(find.text('محمد العلي عم يرنّ عليك'), findsOneWidget);
      expect(find.byKey(const Key('ring-screen')), findsOneWidget);
    });

    testWidgets('back silences the ring without refusing the call; the page under it stays', (tester) async {
      final a = await boot(tester, setUp: theirs());
      await a.push(tester, '/chat/dm1');
      await rang(tester, a, 'k9');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ring-screen')), findsNothing);
      expect(a.calls.asked, isNot(contains('POST /api/calls/k9/decline')));
      expect(a.c.read(callRingerProvider), isNull);
      expect(find.byKey(const Key('conv-call')), findsOneWidget, reason: 'still in the conversation: back did not leave it');
    });

    testWidgets('while a call is on, another call\'s ring only vibrates; «ردّ» moves to the new call', (tester) async {
      final a = await boot(tester, setUp: theirs());
      await a.push(tester, '/call/k1?n=سارة');
      await rang(tester, a, 'k9');
      expect(a.r.tone.log, <String>['buzz']);
      await tester.tap(find.byKey(const Key('ring-answer')));
      await tester.pumpAndSettle();
      expect(a.ui.callId, 'k9');
      expect(a.calls.asked, contains('POST /api/calls/k1/leave'));
      expect(find.byType(CallScreen), findsOneWidget, reason: 'the new call\'s screen in place of the old one');
    });

    testWidgets('leaving the app or signing out silences the ring', (tester) async {
      final a = await boot(tester, setUp: theirs());
      await rang(tester, a, 'k9');
      for (final s in <AppLifecycleState>[AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pump();
      expect(a.c.read(callRingerProvider), isNull);
      expect(a.r.tone.ringing, isFalse);
      for (final s in <AppLifecycleState>[AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pump();

      await rang(tester, a, 'k9');
      expect(a.r.tone.ringing, isTrue);
      await a.c.read(sessionProvider.notifier).signOut();
      await tester.pumpAndSettle();
      expect(a.c.read(callRingerProvider), isNull);
      expect(a.r.tone.ringing, isFalse);
    });

    testWidgets('reduced motion: the pulse around the picture stands still and the ring appears at once', (tester) async {
      final a = await boot(tester, setUp: theirs());
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      a.r.api.line.ring('k9');
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('ring-screen')), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpAndSettle();
    });

    testWidgets('in every theme the ring draws without a fault: «ردّ» in the ok colour with its own word colour, «رفض» in the danger colour', (tester) async {
      for (final t in zkThemes) {
        final a = await boot(tester, theme: t.key, setUp: theirs());
        await rang(tester, a, 'k9');
        expect(tester.takeException(), isNull, reason: t.key);
        expect(iconIn(tester, 'ring-answer').color, t.colors.okFg, reason: t.key);
        expect(iconIn(tester, 'ring-decline').color, t.colors.dangerFg, reason: t.key);
        await tester.tap(find.byKey(const Key('ring-decline')));
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}

/// The Windows program's window, scripted: how many times a ring asked for it.
class _FrontShell implements DesktopShell {
  int asked = 0;
  @override
  Future<void> start({required bool hidden}) async {}
  @override
  Future<void> bringToFront() async => asked++;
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
