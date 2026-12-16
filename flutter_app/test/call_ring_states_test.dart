import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Key, Text;
import 'package:zaki_workspace/src/calls/call_engine.dart';
import 'package:zaki_workspace/src/calls/call_rules.dart';
import 'package:zaki_workspace/src/calls/call_tones.dart';
import 'package:zaki_workspace/src/calls/ui/call_screen.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';

import 'support/call_app.dart';
import 'support/call_fakes.dart';

String statusOf(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('call-status'))).data ?? '';

Future<(CallApp, FakeTones)> booted(WidgetTester tester, String? ring) async {
  final tones = FakeTones();
  final a = await boot(tester, setUp: (s, _) => s.detail = callJson(ring: ring), extra: <Override>[callTonesProvider.overrideWithValue(tones)]);
  await a.push(tester, '/call/k1?n=سارة');
  return (a, tones);
}

void main() {
  group('what the caller reads under the name and hears (Ahmad\'s order of 16/12)', () {
    test('the words of the site\'s states, and the clock', () {
      expect(CallRules.ringKey('calling'), 'appshell.call.st_calling');
      expect(CallRules.ringKey('ringing'), 'appshell.call.st_ringing');
      expect(CallRules.ringKey('busy'), 'appshell.call.st_busy');
      expect(CallRules.ringKey('noAnswer'), 'appshell.call.st_noanswer');
      expect(CallRules.ringKey('offline'), 'appshell.call.st_offline');
      expect(CallRules.ringKey('answered'), isNull);
      expect(CallRules.ringKey(null), isNull);
      expect(callClock(Duration.zero), '00:00');
      expect(callClock(const Duration(seconds: 62)), '01:02');
      expect(callClock(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
    });

    test('how a call ended is told in the caller\'s own words', () {
      expect(CallRules.endKey(null, removed: false), 'calls.ended');
    });

    testWidgets('«عم يتصل…» with the ringback, then «عم يرن…» by itself; the ringback plays once, on the call\'s route', (tester) async {
      final (a, tones) = await booted(tester, 'calling');
      expect(statusOf(tester), tr('appshell.call.st_calling'));
      expect(tones.log.where((l) => l.startsWith('ringback')), <String>['ringback:ear'], reason: 'an audio call goes out on the earpiece');
      a.calls.detail = callJson(ring: 'ringing');
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(statusOf(tester), tr('appshell.call.st_ringing'));
      expect(tones.log.where((l) => l.startsWith('ringback')), <String>['ringback:ear'], reason: 'the same tone goes on, it is not started again');
    });

    testWidgets('the loudspeaker pressed while it rings moves the ringback with it', (tester) async {
      final (_, tones) = await booted(tester, 'ringing');
      await tester.tap(find.byKey(const Key('call-speaker')));
      await tester.pumpAndSettle();
      expect(tones.log, contains('route:speaker'));
    });

    testWidgets('«مشغول»: the busy tone, then the call is hung up by itself', (tester) async {
      final (a, tones) = await booted(tester, 'ringing');
      a.calls.detail = callJson(ring: 'busy');
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(statusOf(tester), tr('appshell.call.st_busy'));
      expect(tones.log, containsAllInOrder(<String>['ringback:ear', 'busy:ear']));
      a.calls.detail = callJson(ring: 'busy', endedAt: '2026-12-13T09:00:10.000Z', endedHow: 'declined');
      await tester.pump(CallEngine.busyFor);
      await tester.pumpAndSettle();
      expect(a.ui.phase, CallPhase.ended);
      expect(a.ui.endText, tr('appshell.call.st_busy'));
    });

    testWidgets('«ما رد» and «مش متصل هلق» are how the call ends when it rang out or reached nobody', (tester) async {
      final (a, _) = await booted(tester, 'ringing');
      a.calls.detail = callJson(ring: 'noAnswer', endedAt: '2026-12-13T09:00:35.000Z', endedHow: 'missed');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(a.ui.endText, tr('appshell.call.st_noanswer'));
    });

    testWidgets('«مش متصل هلق» when it reached nobody', (tester) async {
      final (b, _) = await booted(tester, 'calling');
      b.calls.detail = callJson(ring: 'offline', endedAt: '2026-12-13T09:00:35.000Z', endedHow: 'missed');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(b.ui.endText, tr('appshell.call.st_offline'));
    });

    testWidgets('when they answer the tone stops and the timer starts at 00:00, counting by the second', (tester) async {
      var now = DateTime(2026, 12, 16, 10);
      final tones = FakeTones();
      final a = await boot(tester, setUp: (s, _) => s.detail = callJson(ring: 'ringing'), extra: <Override>[callTonesProvider.overrideWithValue(tones), callNowProvider.overrideWithValue(() => now)]);
      await a.push(tester, '/call/k1?n=سارة');
      a.calls.detail = callJson(ring: 'answered');
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(tones.log.last, 'stop');
      expect(a.ui.answeredAt, isNotNull);
      expect(statusOf(tester), '00:00');
      now = now.add(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 1));
      expect(statusOf(tester), '00:03');
    });

    testWidgets('the person who is rung sees the call\'s own words and a timer from when they got in; nothing is played to them', (tester) async {
      final tones = FakeTones();
      final a = await boot(tester, setUp: (s, _) => s.detail = callJson(startedByMe: false), extra: <Override>[callTonesProvider.overrideWithValue(tones)]);
      await a.push(tester, '/call/k1?n=سارة');
      expect(a.ui.answeredAt, isNotNull);
      expect(statusOf(tester), '00:00');
      expect(tones.log, isEmpty);
    });
  });
}
