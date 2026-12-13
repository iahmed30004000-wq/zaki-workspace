import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/calls/call_engine.dart';
import 'package:zaki_workspace/src/calls/call_media.dart';
import 'package:zaki_workspace/src/calls/call_models.dart';
import 'package:zaki_workspace/src/calls/call_rules.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/work/work_text.dart';

import 'support/call_fakes.dart';
import 'support/fakes.dart';

/// The engine on its own: the site's doors scripted, the room a stand-in, the clock the test's.
class CallRig {
  CallRig(this.calls, this.r, this.c);
  final FakeCallServer calls;
  final Rig r;
  final ProviderContainer c;

  CallEngine get engine => c.read(callEngineProvider.notifier);
  CallUi get ui => c.read(callEngineProvider);
  FakeRooms get rooms => r.rooms;
  FakeKeeper get keeper => r.keeper;
}

Future<CallRig> callRig(WidgetTester tester, {void Function(FakeCallServer s, FakeRooms rooms)? setUp}) async {
  final api = FakeApi(signedIn: true);
  final calls = FakeCallServer()..attach(api);
  final r = rig(api: api);
  setUp?.call(calls, r.rooms);
  final c = ProviderContainer(overrides: r.overrides);
  addTearDown(c.dispose);
  // the engine lives as long as the app: kept alive here as the app's screens keep it
  c.listen<CallUi>(callEngineProvider, (_, _) {});
  return CallRig(calls, r, c);
}

/// Every answer and every room's step, without moving the clock.
Future<void> flush(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump();
  }
}

MediaPeer peer(String id, String name, {bool micOn = true, bool speaking = false, Object? video}) => MediaPeer(id: id, name: name, isMe: false, micOn: micOn, speaking: speaking, video: video);

void main() {
  group('the call\'s rules (the site\'s src/lib/calls/session.ts, as the Kotlin app keeps them)', () {
    test('a drop is anything but a final reason; the waits are 1, 2, 4, 8 seconds, then 15', () {
      expect(CallRules.isDrop(null), isTrue);
      expect(CallRules.isDrop('SIGNAL_CLOSE'), isTrue);
      for (final r in CallRules.finalReasons) {
        expect(CallRules.isDrop(r), isFalse, reason: r);
      }
      expect(<int>[for (var i = 1; i <= 7; i++) CallRules.rejoinDelay(i).inSeconds], <int>[1, 2, 4, 8, 15, 15, 15]);
      expect(CallRules.maxRejoins, 6);
    });

    test('LiveKit\'s reasons read as the protocol names them', () {
      expect(CallRules.reasonName('participantRemoved'), 'PARTICIPANT_REMOVED');
      expect(CallRules.reasonName('duplicateIdentity'), 'DUPLICATE_IDENTITY');
      expect(CallRules.reasonName('clientInitiated'), 'CLIENT_INITIATED');
    });

    test('the end line: removed, declined, nobody answered, else ended', () {
      CallDetail d(String? how) => CallDetail(callJson(endedHow: how, endedAt: '2026-12-13T09:05:00.000Z'));
      expect(CallRules.endKey(d('declined'), removed: true), 'calls.removed_me');
      expect(CallRules.endKey(d('declined'), removed: false), 'calls.declined');
      expect(CallRules.endKey(d('missed'), removed: false), 'calls.no_answer');
      expect(CallRules.endKey(d('answered'), removed: false), 'calls.ended');
      expect(CallRules.endKey(null, removed: false), 'calls.ended');
    });

    test('the microphone opens at once only in a private chat or for whoever started the call', () {
      expect(CallRules.micOnAtJoin(CallDetail(callJson(kind: 'DM', startedByMe: false))), isTrue);
      expect(CallRules.micOnAtJoin(CallDetail(callJson(kind: 'GROUP', startedByMe: true))), isTrue);
      expect(CallRules.micOnAtJoin(CallDetail(callJson(kind: 'GROUP', startedByMe: false))), isFalse);
      expect(CallRules.micOnAtJoin(CallDetail(callJson(kind: 'TOPIC', startedByMe: false))), isFalse);
    });

    test('what a call is called: a topic\'s title, the call\'s own, the conversation\'s name, the caller who is not me, else «المكالمة»', () {
      expect(callTitle(CallDetail(callJson(conversationTitle: 'إعلانات', title: 'x')), 'سارة'), 'إعلانات');
      expect(callTitle(CallDetail(callJson(title: 'اجتماع الصبح')), 'سارة'), 'اجتماع الصبح');
      expect(callTitle(CallDetail(callJson()), 'سارة'), 'سارة');
      expect(callTitle(CallDetail(callJson(startedByMe: false, startedBy: 'محمد')), null), 'محمد');
      expect(callTitle(CallDetail(callJson(startedBy: 'أحمد')), null), tr('calls.page_title'), reason: 'never my own name');
      expect(callTitle(null, null), tr('calls.page_title'));
    });

    test('a link of the site to a call opens the call screen', () {
      expect(appRouteOf('/calls/k1'), '/call/k1');
      expect(appRouteOf('/calls/k1?x=1'), '/call/k1');
    });
  });

  group('the call engine (F5): the Kotlin app\'s CallEngine', () {
    testWidgets('a private call I start: the detail, a pass that does not stamp «joined», the room, then «joined»; the microphone opens, on the earpiece, and the service keeps it', (tester) async {
      final t = await callRig(tester);
      t.engine.join('k1', name: 'سارة');
      expect(t.ui.phase, CallPhase.connecting);
      await flush(tester);
      expect(t.calls.asked, <String>['GET /api/calls/k1', 'POST /api/calls/k1/token', 'POST /api/calls/k1/joined']);
      expect(t.calls.sent[1].body, <String, Object?>{'prefetch': true}, reason: 'ringing is not answering: the seat is stamped by «joined» once in the room');
      expect(t.rooms.made, hasLength(1));
      expect(t.rooms.last.url, 'wss://calls.example.test');
      expect(t.rooms.last.token, 'pass-1');
      expect(t.rooms.last.micOn, isTrue);
      expect(t.rooms.last.camOn, isFalse);
      expect(t.rooms.last.speaker, isFalse, reason: 'an audio call starts on the earpiece, as a phone call does');
      expect(t.ui.phase, CallPhase.live);
      expect(t.ui.micOn, isTrue);
      expect(t.ui.peers.single.isMe, isTrue);
      expect(t.keeper.log, <String>['start:${tr('calls.pip_card')}|سارة|${tr('calls.leave')}']);
    });

    testWidgets('a group\'s call I did not start: I listen first, the microphone closed (the site\'s rule)', (tester) async {
      final t = await callRig(tester, setUp: (s, _) => s.detail = callJson(kind: 'GROUP', startedByMe: false, startedBy: 'محمد'));
      t.engine.join('k1');
      await flush(tester);
      expect(t.ui.phase, CallPhase.live);
      expect(t.rooms.last.micOn, isFalse);
      expect(t.ui.micOn, isFalse);
    });

    testWidgets('a video call I start: the microphone and the front camera open, on the loudspeaker', (tester) async {
      final t = await callRig(tester, setUp: (s, _) => s.detail = callJson(video: true));
      t.engine.join('k1');
      await flush(tester);
      expect(t.rooms.last.micOn, isTrue);
      expect(t.rooms.last.camOn, isTrue);
      expect(t.rooms.last.speaker, isTrue);
      expect(t.ui.camOn, isTrue);
      expect(t.ui.frontCamera, isTrue);
      expect(t.ui.speaker, isTrue);
      expect(t.ui.peers.single.video, 'cam-me');
    });

    testWidgets('the phone refuses the microphone: the call goes on, the refusal says where to allow it, and once allowed the service is asked again', (tester) async {
      final t = await callRig(tester, setUp: (_, rooms) => rooms.micFails = true);
      t.keeper.answer = false; // nothing allowed yet: Android has nothing to keep
      t.engine.join('k1');
      await flush(tester);
      expect(t.ui.phase, CallPhase.live);
      expect(t.ui.micOn, isFalse);
      expect(t.ui.notice, tr('appshell.call.no_media'));
      t.engine.consumeNotice();
      expect(t.ui.notice, isNull);
      // allowed from the phone's settings: the button opens it, and now the service keeps it
      t.rooms.last.micFails = false;
      t.keeper.answer = true;
      await t.engine.toggleMic();
      await flush(tester);
      expect(t.ui.micOn, isTrue);
      expect(t.keeper.log.where((l) => l.startsWith('start:')), hasLength(2));
    });

    testWidgets('a network drop rejoins quietly after the site\'s wait, and gives back what I chose', (tester) async {
      final t = await callRig(tester);
      t.engine.join('k1');
      await flush(tester);
      await t.engine.toggleMic(); // I closed my microphone
      expect(t.ui.micOn, isFalse);
      final first = t.rooms.last;
      first.emit(const MediaDisconnected(null));
      expect(t.ui.phase, CallPhase.lost);
      expect(first.closed, isTrue);
      await tester.pump(const Duration(milliseconds: 999));
      expect(t.rooms.made, hasLength(1), reason: 'the first wait is one second');
      await tester.pump(const Duration(milliseconds: 1));
      await flush(tester);
      expect(t.rooms.made, hasLength(2));
      expect(t.ui.phase, CallPhase.live);
      expect(t.rooms.last.micOn, isFalse, reason: 'my choice comes back: the microphone stays closed');
      expect(t.calls.count('GET /api/calls/k1'), 2);
      expect(t.keeper.log.where((l) => l.startsWith('start:')), hasLength(1), reason: 'one service for the whole call');
    });

    testWidgets('seven failed connects in a row: six quiet rejoins, then the call ends and says the calls server could not be reached', (tester) async {
      final t = await callRig(tester, setUp: (_, rooms) => rooms.connectFails = true);
      t.engine.join('k1');
      await flush(tester);
      expect(t.ui.phase, CallPhase.lost);
      for (final wait in <int>[1, 2, 4, 8, 15, 15]) {
        await tester.pump(Duration(seconds: wait));
        await flush(tester);
      }
      expect(t.rooms.made, hasLength(7));
      expect(t.ui.phase, CallPhase.ended);
      expect(t.ui.endText, tr('calls.failed'));
      expect(t.rooms.made.every((m) => m.closed), isTrue);
      expect(t.calls.count('POST /api/calls/k1/joined'), 0, reason: 'never in the room: never «joined»');
    });

    testWidgets('a final reason ends it: removed, my seat taken on another device, the room closed — with how it ended', (tester) async {
      final t = await callRig(tester);
      t.engine.join('k1');
      await flush(tester);
      t.rooms.last.emit(const MediaDisconnected('PARTICIPANT_REMOVED'));
      expect(t.ui.phase, CallPhase.ended);
      expect(t.ui.endText, tr('calls.removed_me'));
      expect(t.keeper.log.last, 'stop');

      t.engine.join('k2');
      await flush(tester);
      t.rooms.last.emit(const MediaDisconnected('DUPLICATE_IDENTITY'));
      expect(t.ui.endText, tr('appshell.call.elsewhere'));

      t.engine.join('k3');
      await flush(tester);
      t.calls.detail = callJson(endedAt: '2026-12-13T09:05:00.000Z', endedHow: 'declined');
      t.rooms.last.emit(const MediaDisconnected('CLIENT_INITIATED'));
      await flush(tester);
      expect(t.ui.phase, CallPhase.ended);
      expect(t.ui.endText, tr('calls.declined'), reason: 'the site is asked how it ended');
    });

    testWidgets('a call that cannot start says why: the calls server not set up, a call already over (nobody answered), no network', (tester) async {
      final t = await callRig(tester, setUp: (s, _) => s.passFailure = const ApiFailure('x', key: 'calls.e.not_configured', status: 503));
      t.engine.join('k1');
      await flush(tester);
      expect(t.ui.endText, tr('calls.e.not_configured'));
      expect(t.rooms.made, isEmpty);

      t.calls.passFailure = null;
      t.calls.detail = callJson(endedAt: '2026-12-13T09:05:00.000Z', endedHow: 'missed');
      t.engine.join('k2');
      await flush(tester);
      expect(t.ui.endText, tr('calls.no_answer'));
      expect(t.calls.count('POST /api/calls/k2/token'), 0, reason: 'an ended call asks no pass');

      t.calls.detailFailure = const ApiFailure('offline', offline: true);
      t.engine.join('k3');
      await flush(tester);
      expect(t.ui.endText, tr('calls.failed'));
      expect(t.rooms.made, isEmpty);
    });

    testWidgets('«اطلع» leaves: the site told, the room let go, the service stopped', (tester) async {
      final t = await callRig(tester);
      t.engine.join('k1');
      await flush(tester);
      t.engine.leave();
      await flush(tester);
      expect(t.calls.asked.last, 'POST /api/calls/k1/leave');
      expect(t.ui.phase, CallPhase.ended);
      expect(t.ui.endText, tr('calls.ended'));
      expect(t.rooms.last.closed, isTrue);
      expect(t.keeper.log.last, 'stop');
      // the screen closed after the end: the call is forgotten
      t.engine.dismiss();
      expect(t.ui.callId, isNull);
    });

    testWidgets('«اطلع» while still connecting: the room that answers late is let go and never comes back', (tester) async {
      final gate = Completer<void>();
      final t = await callRig(tester, setUp: (_, rooms) => rooms.connectGate = gate);
      t.engine.join('k1');
      await flush(tester);
      expect(t.rooms.made, hasLength(1));
      t.engine.leave();
      gate.complete();
      await flush(tester);
      expect(t.ui.phase, CallPhase.ended);
      expect(t.rooms.last.closed, isTrue);
      expect(t.calls.count('POST /api/calls/k1/joined'), 0);
      expect(t.rooms.last.micOn, isFalse, reason: 'nothing opened in a room that was left');
      expect(t.keeper.log, isEmpty);
    });

    testWidgets('«إنهاء للكل»: refused, the call goes on and says why; allowed, it ends', (tester) async {
      final t = await callRig(tester, setUp: (s, _) {
        s.detail = callJson(kind: 'GROUP', canEnd: true);
        s.endFailure = ApiFailure(tr('calls.e.cannot_end'), key: 'calls.e.cannot_end', status: 403);
      });
      t.engine.join('k1');
      await flush(tester);
      await t.engine.endForAll();
      expect(t.ui.phase, CallPhase.live);
      expect(t.ui.notice, tr('calls.e.cannot_end'));
      t.calls.endFailure = null;
      await t.engine.endForAll();
      expect(t.ui.phase, CallPhase.ended);
      expect(t.calls.asked, contains('POST /api/calls/k1/end'));
    });

    testWidgets('every 15 seconds the site is asked again: a call that ended meanwhile ends here too', (tester) async {
      final t = await callRig(tester);
      t.engine.join('k1');
      await flush(tester);
      t.calls.detail = callJson(endedAt: '2026-12-13T09:05:00.000Z', endedHow: 'answered');
      await tester.pump(const Duration(seconds: 14));
      await flush(tester);
      expect(t.ui.phase, CallPhase.live);
      await tester.pump(const Duration(seconds: 1));
      await flush(tester);
      expect(t.ui.phase, CallPhase.ended);
      expect(t.ui.endText, tr('calls.ended'));
    });

    testWidgets('the network weakens and comes back: «lost», then in again, in the same room', (tester) async {
      final t = await callRig(tester);
      t.engine.join('k1');
      await flush(tester);
      t.rooms.last.emit(const MediaReconnecting());
      expect(t.ui.phase, CallPhase.lost);
      t.rooms.last.emit(const MediaReconnected());
      expect(t.ui.phase, CallPhase.live);
      expect(t.rooms.made, hasLength(1));
    });

    testWidgets('somebody comes in and speaks: the people are read again', (tester) async {
      final t = await callRig(tester);
      t.engine.join('k1');
      await flush(tester);
      t.rooms.last.others = <MediaPeer>[peer('u2', 'سارة', speaking: true)];
      t.rooms.last.emit(const MediaChanged());
      expect(t.ui.peers.map((p) => p.id), <String>['u1', 'u2']);
      expect(t.ui.peers.last.speaking, isTrue);
    });

    testWidgets('opening the screen again never joins again; another call leaves this one first', (tester) async {
      final t = await callRig(tester);
      t.engine.join('k1');
      await flush(tester);
      t.engine.join('k1');
      await flush(tester);
      expect(t.calls.count('GET /api/calls/k1'), 1);
      expect(t.rooms.made, hasLength(1));
      t.engine.join('k2');
      await flush(tester);
      expect(t.calls.asked, contains('POST /api/calls/k1/leave'));
      expect(t.rooms.made.first.closed, isTrue);
      expect(t.ui.callId, 'k2');
      expect(t.ui.phase, CallPhase.live);
    });

    testWidgets('the controls: the camera opens and flips, the loudspeaker turns', (tester) async {
      final t = await callRig(tester);
      t.engine.join('k1');
      await flush(tester);
      await t.engine.toggleCamera();
      expect(t.ui.camOn, isTrue);
      await t.engine.flipCamera();
      expect(t.rooms.last.flippedToBack, isTrue);
      expect(t.ui.frontCamera, isFalse);
      await t.engine.flipCamera();
      expect(t.rooms.last.flippedToBack, isFalse);
      expect(t.ui.frontCamera, isTrue);
      await t.engine.toggleSpeaker();
      expect(t.rooms.last.speaker, isTrue);
      expect(t.ui.speaker, isTrue);
      // a refused camera is said, and nothing else changes
      await t.engine.toggleCamera();
      t.rooms.last.camFails = true;
      await t.engine.toggleCamera();
      expect(t.ui.camOn, isFalse);
      expect(t.ui.notice, tr('appshell.call.no_media'));
    });

    testWidgets('«اطلع» on the notification leaves the call', (tester) async {
      final t = await callRig(tester);
      t.engine.join('k1');
      await flush(tester);
      t.keeper.leave!();
      await flush(tester);
      expect(t.ui.phase, CallPhase.ended);
      expect(t.calls.asked, contains('POST /api/calls/k1/leave'));
    });
  });
}
