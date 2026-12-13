import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/calls/call_engine.dart';
import 'package:zaki_workspace/src/calls/call_media.dart';
import 'package:zaki_workspace/src/calls/ui/call_screen.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/net/models.dart';
import 'package:zaki_workspace/src/shell/router.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart';

import 'support/call_fakes.dart';
import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

class CallApp {
  CallApp(this.calls, this.chat, this.r, this.c);
  final FakeCallServer calls;
  final FakeChatServer chat;
  final Rig r;
  final ProviderContainer c;

  FakeRooms get rooms => r.rooms;
  CallUi get ui => c.read(callEngineProvider);

  Future<void> push(WidgetTester tester, String path) async {
    unawaited(c.read(routerProvider).push(path));
    await tester.pumpAndSettle();
  }

  /// The room says somebody came, left, spoke or opened a camera.
  Future<void> changed(WidgetTester tester, List<MediaPeer> others) async {
    rooms.last.others = others;
    rooms.last.emit(const MediaChanged());
    await tester.pumpAndSettle();
  }
}

/// The whole app on a phone, signed in, with a private chat and a group; the site's call doors and the room scripted.
Future<CallApp> boot(WidgetTester tester, {String theme = 'night', void Function(FakeCallServer s, FakeRooms rooms)? setUp}) async {
  final api = FakeApi(signedIn: true);
  api.meNow = Me(id: 'u1', name: 'أحمد', username: 'ahmad', theme: theme);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة'), row('g1', kind: 'GROUP', title: 'فريق المبيعات')];
  chat.messages['dm1'] = <Map<String, dynamic>>[msg('m1', body: 'صباح الخير')];
  chat.messages['g1'] = <Map<String, dynamic>>[msg('g-m1', body: 'تمام')];
  chat.header('dm1');
  chat.header('g1', kind: 'GROUP', title: 'فريق المبيعات');
  final calls = FakeCallServer()..attach(api);
  final r = rig(api: api);
  setUp?.call(calls, r.rooms);
  tester.view.physicalSize = const Size(392 * 2, 850 * 2);
  tester.view.devicePixelRatio = 2;
  tester.view.padding = const FakeViewPadding(top: 28 * 2, bottom: 16 * 2);
  tester.view.viewPadding = const FakeViewPadding(top: 28 * 2, bottom: 16 * 2);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return CallApp(calls, chat, r, ProviderScope.containerOf(tester.element(find.byType(ZakiApp))));
}

MediaPeer other(String id, String name, {bool micOn = true, bool speaking = false, Object? video}) => MediaPeer(id: id, name: name, isMe: false, micOn: micOn, speaking: speaking, video: video);

GlassButton button(WidgetTester tester, String key) => tester.widget<GlassButton>(find.byKey(Key(key)));

void main() {
  group('the call screen (F5), in glass', () {
    testWidgets('the way back and the call\'s name float in glass at the top, the controls each in its own glass at the bottom; no flat bar', (tester) async {
      final a = await boot(tester);
      await a.push(tester, '/call/k1?n=سارة');
      expect(find.byType(CallScreen), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
      expect(find.descendant(of: find.byKey(const Key('call-head')), matching: find.text('سارة')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('call-status'))).data, tr('calls.audio'));
      expect(find.byKey(const Key('call-head')).evaluate().single.widget, isA<Glass>());
      // the microphone opened (a private call I started): the accent; the camera and the loudspeaker off: clear glass; «اطلع» red and larger
      expect(button(tester, 'call-mic').tone, GlassTone.accent);
      expect(button(tester, 'call-mic').label, tr('calls.mic_off'), reason: 'the button says what a tap does');
      expect(button(tester, 'call-cam').tone, GlassTone.clear);
      expect(button(tester, 'call-speaker').tone, GlassTone.clear);
      expect(button(tester, 'call-leave').tone, GlassTone.danger);
      expect(button(tester, 'call-leave').size, CallLook.leave);
      expect(button(tester, 'call-mic').size, CallLook.control);
      expect(find.byKey(const Key('call-flip')), findsNothing, reason: 'flipping the camera only while it is on');
      // right to left: the way back at the right edge; «اطلع» at the end of the row, the left
      final back = tester.getRect(find.byKey(const Key('call-back')));
      final head = tester.getRect(find.byKey(const Key('call-head')));
      expect(back.center.dx, greaterThan(head.center.dx));
      expect(back.right, closeTo(392 - 8, 0.5));
      expect(back.top, closeTo(28 + 6, 0.5), reason: 'under the status bar');
      final leave = tester.getRect(find.byKey(const Key('call-leave')));
      expect(leave.center.dx, lessThan(tester.getRect(find.byKey(const Key('call-mic'))).center.dx));
      expect(leave.bottom, closeTo(850 - 16 - 16, 0.5), reason: 'above the gesture bar');
    });

    testWidgets('one person fills the screen; two share it, one above the other; more make a grid of two that scrolls clear of the glass', (tester) async {
      final a = await boot(tester);
      await a.push(tester, '/call/k1?n=سارة');
      final alone = tester.getRect(find.byKey(const Key('call-tile-me')));
      final controls = tester.getRect(find.byKey(const Key('call-leave')));
      expect(alone.width, closeTo(392 - 16, 0.5));
      expect(alone.top, closeTo(28 + 8, 0.5), reason: 'from under the status bar: the glass head floats over the picture');
      expect(alone.bottom, closeTo(controls.top - 12, 0.5), reason: 'to above the controls: no name is ever under a button');
      expect(alone.height, greaterThan(650), reason: 'alone, my tile is the whole screen');

      await a.changed(tester, <MediaPeer>[other('u2', 'سارة')]);
      final me = tester.getRect(find.byKey(const Key('call-tile-me')));
      final her = tester.getRect(find.byKey(const Key('call-tile-u2')));
      expect(me.width, closeTo(392 - 16, 0.5));
      expect(her.width, closeTo(392 - 16, 0.5));
      expect(her.top, closeTo(me.bottom + CallLook.gap, 0.5), reason: 'one above the other');
      expect(me.height, closeTo(her.height, 0.5));
      final herName = tester.getRect(find.descendant(of: find.byKey(const Key('call-tile-u2')), matching: find.text('سارة')));
      expect(herName.bottom, lessThan(controls.top), reason: 'the lower tile\'s name stands clear of the controls');

      await a.changed(tester, <MediaPeer>[other('u2', 'سارة'), other('u3', 'محمد'), other('u4', 'ليلى')]);
      expect(find.byKey(const Key('call-grid')), findsOneWidget);
      final tile = tester.getRect(find.byKey(const Key('call-tile-u2')));
      expect(tile.width, closeTo((392 - 24) / 2, 0.5));
      expect(tile.width / tile.height, closeTo(0.8, 0.01));
      expect(tester.getRect(find.byKey(const Key('call-tile-me'))).top, greaterThanOrEqualTo(tester.getRect(find.byKey(const Key('call-head'))).bottom), reason: 'the grid starts under the glass');
    });

    testWidgets('whoever speaks has the accent\'s ring; a closed microphone is marked; my tile says «إنت»', (tester) async {
      final a = await boot(tester);
      await a.push(tester, '/call/k1?n=سارة');
      await a.changed(tester, <MediaPeer>[other('u2', 'سارة', speaking: true, micOn: false)]);
      final c = themeOf('night').colors;
      Container tile(String key) => tester.widget<Container>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(Container)).first);
      final ring = tile('call-tile-u2').foregroundDecoration as BoxDecoration?;
      expect(ring, isNotNull);
      expect((ring!.border! as Border).top.color, c.accent);
      expect((ring.border! as Border).top.width, CallLook.ring);
      expect(tile('call-tile-me').foregroundDecoration, isNull, reason: 'I am quiet');
      expect(find.descendant(of: find.byKey(const Key('call-tile-u2')), matching: find.byKey(const Key('call-muted'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('call-tile-me')), matching: find.byKey(const Key('call-muted'))), findsNothing);
      expect(find.descendant(of: find.byKey(const Key('call-tile-me')), matching: find.text(tr('calls.you'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('call-tile-u2')), matching: find.text('سارة')), findsOneWidget);
    });

    testWidgets('a camera shows its picture — my front camera as a mirror, the back one not — and flipping appears while it is on', (tester) async {
      final a = await boot(tester, setUp: (s, _) => s.detail = callJson(video: true));
      await a.push(tester, '/call/k1?n=سارة');
      expect(tester.widget<Text>(find.byKey(const Key('call-status'))).data, tr('calls.video'));
      expect(find.byKey(const Key('video-cam-me-mirror')), findsOneWidget);
      expect(button(tester, 'call-speaker').tone, GlassTone.accent, reason: 'a video call is on the loudspeaker');
      await a.changed(tester, <MediaPeer>[other('u2', 'سارة', video: 'cam-u2')]);
      expect(find.byKey(const Key('video-cam-u2')), findsOneWidget, reason: 'never a mirror of somebody else');
      await tester.tap(find.byKey(const Key('call-flip')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('video-cam-me')), findsOneWidget, reason: 'the back camera is drawn as it is');
      await tester.tap(find.byKey(const Key('call-cam')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('call-flip')), findsNothing);
      expect(find.byKey(const Key('video-cam-me')), findsNothing);
    });

    testWidgets('the host\'s «إنهاء للكل» stands in the header while the call runs, solid in the danger colour; nobody else has it', (tester) async {
      final a = await boot(tester, setUp: (s, _) => s.detail = callJson(kind: 'GROUP', canEnd: true, conversationTitle: 'فريق المبيعات'));
      await a.push(tester, '/call/k1');
      final end = find.byKey(const Key('call-end-all'));
      expect(tester.widget<Glass>(end).tone, GlassTone.danger);
      expect(tester.widget<Text>(find.descendant(of: end, matching: find.byType(Text))).style!.color, themeOf('night').colors.dangerFg);
      await tester.tap(end);
      await tester.pumpAndSettle();
      expect(a.calls.asked, contains('POST /api/calls/k1/end'));
      expect(tester.widget<Text>(find.byKey(const Key('call-ended'))).data, tr('calls.ended'));
      expect(end, findsNothing);
    });

    testWidgets('nobody but the host sees «إنهاء للكل»', (tester) async {
      final a = await boot(tester, setUp: (s, _) => s.detail = callJson(kind: 'GROUP', startedByMe: false, startedBy: 'محمد'));
      await a.push(tester, '/call/k1');
      expect(find.byKey(const Key('call-end-all')), findsNothing);
      expect(button(tester, 'call-mic').tone, GlassTone.clear, reason: 'a group\'s call I did not start: I listen first');
      expect(a.ui.phase, CallPhase.live);
    });

    testWidgets('a notice is solid, never on glass, with the warning\'s mark; a tap clears it', (tester) async {
      final a = await boot(tester, setUp: (_, rooms) => rooms.micFails = true);
      await a.push(tester, '/call/k1?n=سارة');
      final notice = find.byKey(const Key('call-notice'));
      expect(find.descendant(of: notice, matching: find.text(tr('appshell.call.no_media'))), findsOneWidget);
      expect(find.ancestor(of: notice, matching: find.byType(Glass)), findsNothing);
      expect(tester.widget<Material>(notice).color, themeOf('night').colors.surface2);
      expect(tester.widget<Icon>(find.descendant(of: notice, matching: find.byType(Icon))).color, themeOf('night').colors.warn);
      await tester.tap(notice);
      await tester.pumpAndSettle();
      expect(notice, findsNothing);
      expect(a.ui.phase, CallPhase.live, reason: 'the call goes on without the microphone');
    });

    testWidgets('«اطلع»: the end in the middle, then «رجوع» back where I was; the call is forgotten', (tester) async {
      final a = await boot(tester);
      await a.push(tester, '/chat/dm1');
      await a.push(tester, '/call/k1?n=سارة');
      await tester.tap(find.byKey(const Key('call-leave')));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(const Key('call-ended'))).data, tr('calls.ended'));
      expect(tester.widget<Text>(find.byKey(const Key('call-status'))).data, tr('calls.ended'));
      expect(find.byKey(const Key('call-mic')), findsNothing, reason: 'no controls after the end');
      await tester.tap(find.byKey(const Key('call-done')));
      await tester.pumpAndSettle();
      expect(find.byType(CallScreen), findsNothing);
      expect(find.byKey(const Key('conv-call')), findsOneWidget, reason: 'back in the conversation');
      expect(a.ui.callId, isNull);
    });

    testWidgets('the call button of a private chat starts its call (it rings) and opens the screen; «رجوع» leaves the screen, not the call, and the button brings it back without joining again', (tester) async {
      final a = await boot(tester);
      await a.push(tester, '/chat/dm1');
      await tester.tap(find.byKey(const Key('conv-call')));
      await tester.pumpAndSettle();
      expect(a.calls.sent.first.path, '/api/chat/conversations/dm1/call');
      expect(a.calls.sent.first.body, <String, Object?>{'video': false, 'ring': true});
      expect(find.byType(CallScreen), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('call-head')), matching: find.text('سارة')), findsOneWidget);
      await tester.tap(find.byKey(const Key('call-back')));
      await tester.pumpAndSettle();
      expect(find.byType(CallScreen), findsNothing);
      expect(a.ui.phase, CallPhase.live, reason: 'the call goes on');
      await tester.tap(find.byKey(const Key('conv-call')));
      await tester.pumpAndSettle();
      expect(find.byType(CallScreen), findsOneWidget);
      expect(a.calls.count('GET /api/calls/k1'), 1, reason: 'the same call, never joined twice');
      expect(a.rooms.made, hasLength(1));
    });

    testWidgets('a group\'s video button starts a video call without ringing everybody (its people see it in the group)', (tester) async {
      final a = await boot(tester, setUp: (s, _) => s.detail = callJson(kind: 'GROUP', video: true));
      await a.push(tester, '/chat/g1');
      await tester.tap(find.byKey(const Key('conv-video')));
      await tester.pumpAndSettle();
      expect(a.calls.sent.first.path, '/api/chat/conversations/g1/call');
      expect(a.calls.sent.first.body, <String, Object?>{'video': true, 'ring': false});
      expect(find.byType(CallScreen), findsOneWidget);
    });

    testWidgets('a call that cannot start is said in the conversation, and no screen opens', (tester) async {
      final a = await boot(tester, setUp: (s, _) => s.startFailure = ApiFailure(tr('calls.e.cannot_start'), key: 'calls.e.cannot_start', status: 403));
      await a.push(tester, '/chat/dm1');
      await tester.tap(find.byKey(const Key('conv-call')));
      await tester.pump();
      await tester.pump();
      expect(find.text(tr('calls.e.cannot_start')), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(CallScreen), findsNothing);
    });

    testWidgets('in every theme the call screen draws without a fault, the controls\' icons in their own colours', (tester) async {
      for (final t in zkThemes) {
        final a = await boot(tester, theme: t.key);
        await a.push(tester, '/call/k1?n=سارة');
        await a.changed(tester, <MediaPeer>[other('u2', 'سارة', speaking: true, micOn: false)]);
        expect(tester.takeException(), isNull, reason: t.key);
        Icon icon(String key) => tester.widget<Icon>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(Icon)));
        expect(icon('call-leave').color, t.colors.dangerFg, reason: t.key);
        expect(icon('call-mic').color, t.colors.accentFg, reason: t.key);
        expect(icon('call-cam').color, t.colors.fg, reason: t.key);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
