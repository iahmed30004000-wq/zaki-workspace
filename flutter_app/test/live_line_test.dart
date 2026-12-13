import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/auth/session.dart';
import 'package:zaki_workspace/src/calls/call_ring.dart';
import 'package:zaki_workspace/src/live/live_line.dart';
import 'package:zaki_workspace/src/live/sse.dart';
import 'package:zaki_workspace/src/net/api_result.dart';

import 'support/call_app.dart';
import 'support/call_fakes.dart';

/// The app leaves the screen, or comes back to it (the way Android says it, one step at a time).
Future<void> leave(WidgetTester tester) async {
  for (final s in <AppLifecycleState>[AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
  await tester.pump();
}

Future<void> comeBack(WidgetTester tester) async {
  for (final s in <AppLifecycleState>[AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
  await tester.pump();
}

void main() {
  group('the stream\'s frames (text/event-stream: the Kotlin app\'s SseParser)', () {
    test('an event with its id, a named one, data on two lines; a comment and an empty line with nothing before it make no frame', () {
      final p = SseParser();
      final out = <SseFrame>[];
      for (final l in <String>[
        'retry: 3000',
        '',
        ': connected',
        '',
        'id: 41',
        'data: {"kind":"call.ring","callId":"k1"}',
        '',
        'event: ping',
        'data: 1',
        '',
        'data: a',
        'data:b',
        '',
        'event: bye',
        'data: {"reason":"evicted"}',
        '',
      ]) {
        final f = p.line(l);
        if (f != null) out.add(f);
      }
      expect(out.map((f) => '${f.id}|${f.event}|${f.data}'), <String>[
        '41|null|{"kind":"call.ring","callId":"k1"}',
        'null|ping|1',
        'null|null|a\nb',
        'null|bye|{"reason":"evicted"}',
      ]);
    });

    test('the waits of a line that cannot open: 1, 2, 5, 10, then 30 s', () {
      expect(<int>[for (var i = 1; i <= 7; i++) LiveLine.backoff(i).inSeconds], <int>[1, 2, 5, 10, 30, 30, 30]);
    });
  });

  group('the site\'s live line while the app is on screen (F5b: the Kotlin app\'s LiveLine)', () {
    testWidgets('it opens /api/rt as the website does, once the app is on screen, asking no replay; a ring on it asks the site for the call and rings', (tester) async {
      final a = await boot(tester, setUp: (s, _) => s.detail = callJson(startedByMe: false, startedBy: 'سارة'));
      final api = a.r.api;
      expect(api.lines, hasLength(1));
      expect(api.line.path, '/api/rt');
      expect(api.line.query, <String, String>{'tab': 'flutter'});
      expect(api.line.headers, isEmpty);
      api.line.ring('k9', id: '41');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(a.calls.asked, contains('GET /api/calls/k9'));
      expect(a.c.read(callRingerProvider)?.id, 'k9');
      expect(a.r.tone.log, <String>['ring']);
    });

    testWidgets('a line that ends comes back after a second asking for what it missed; one gone for longer than a ring starts from «now»', (tester) async {
      final a = await boot(tester);
      final api = a.r.api;
      api.line.ping();
      api.line.event(<String, Object?>{'kind': 'conversation.changed', 'conversationId': 'dm1'}, id: '41');
      await tester.pump();
      api.line.end();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 999));
      expect(api.lines, hasLength(1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(api.lines, hasLength(2));
      expect(api.line.headers, <String, String>{'Last-Event-ID': '41'});

      // the network goes for longer than a ring lives: no old ring may ring when it comes back
      api.streamRefusal = offlineFailure('appshell.net.offline');
      api.line.end();
      await tester.pump();
      await tester.pump(ringFor + const Duration(seconds: 1));
      api.streamRefusal = null;
      await tester.pump(const Duration(seconds: 30));
      final opened = api.lines.where((l) => !l.refused).toList();
      expect(opened, hasLength(3));
      expect(opened.last.headers, isEmpty);
    });

    testWidgets('a line that cannot open waits 1, 2, 5, 10, then 30 s; a 401 ends the session and the line with it', (tester) async {
      final a = await boot(tester);
      final api = a.r.api;
      api.streamRefusal = offlineFailure('appshell.net.offline');
      api.line.end();
      await tester.pump();
      final at = <int>[];
      for (var s = 1; s <= 50; s++) {
        final before = api.lines.length;
        await tester.pump(const Duration(seconds: 1));
        if (api.lines.length > before) at.add(s);
      }
      expect(at, <int>[1, 3, 8, 18, 48]);

      api.streamRefusal = const ApiFailure('انتهت جلستك', key: 'auth.required', status: 401);
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(a.c.read(sessionProvider).gate, Gate.signedOut);
      final tried = api.lines.length;
      await tester.pump(const Duration(minutes: 2));
      expect(api.lines, hasLength(tried), reason: 'nobody signed in: no line');
    });

    testWidgets('a line silent for a minute is dead and comes back; the site\'s ping keeps it alive', (tester) async {
      final a = await boot(tester);
      final api = a.r.api;
      await tester.pump(const Duration(seconds: 50));
      api.line.ping();
      await tester.pump(const Duration(seconds: 50));
      expect(api.lines, hasLength(1));
      expect(api.line.open, isTrue);
      await tester.pump(const Duration(seconds: 10));
      expect(api.lines.single.cancelled, isTrue);
      await tester.pump(const Duration(seconds: 1));
      expect(api.lines, hasLength(2));
    });

    testWidgets('«bye: evicted» (too many lines of this person) waits a minute; «bye: signed_out» ends the session', (tester) async {
      final a = await boot(tester);
      final api = a.r.api;
      api.line.bye('evicted');
      await tester.pump();
      await tester.pump(const Duration(seconds: 59));
      expect(api.lines, hasLength(1));
      await tester.pump(const Duration(seconds: 1));
      expect(api.lines, hasLength(2));

      api.line.bye('signed_out');
      await tester.pump();
      await tester.pumpAndSettle();
      expect(a.c.read(sessionProvider).gate, Gate.signedOut);
    });

    testWidgets('leaving the app ends the line; coming back opens it again from «now», never replaying what rang meanwhile', (tester) async {
      final a = await boot(tester);
      final api = a.r.api;
      api.line.event(<String, Object?>{'kind': 'conversation.changed', 'conversationId': 'dm1'}, id: '41');
      await tester.pump();
      await leave(tester);
      expect(api.lines.single.cancelled, isTrue);
      expect(a.c.read(liveLineProvider).running, isFalse);
      await tester.pump(const Duration(minutes: 5));
      expect(api.lines, hasLength(1));
      await comeBack(tester);
      expect(api.lines, hasLength(2));
      expect(api.line.headers, isEmpty);
    });
  });
}
