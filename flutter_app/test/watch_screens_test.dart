import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/watch/watch_state.dart';
import 'package:zaki_workspace/src/work/work_text.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

Map<String, dynamic> watchJson() => <String, dynamic>{
      'spaceId': 'w1',
      'canStart': false,
      'candidates': <Object?>[],
      'sessions': <Map<String, dynamic>>[
        <String, dynamic>{'id': 's1', 'title': 'محاضرة التسويق', 'live': true, 'peopleCount': 3, 'host': <String, dynamic>{'id': 'u2', 'name': 'سارة خليل'}, 'conversationId': 'cv1', 'createdAt': '2026-12-10T08:00:00.000Z'},
        <String, dynamic>{'id': 's2', 'title': 'شرح المنتج', 'live': false, 'peopleCount': 2, 'host': <String, dynamic>{'id': 'u3', 'name': 'خالد عمر'}, 'conversationId': 'cv2', 'createdAt': '2026-12-01T08:00:00.000Z'},
      ],
    };

class FakeWatchServer {
  FakeWatchServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      if (path == '/api/watch/home') {
        calls.add(path);
        if (refuse != null) return Err<Map<String, dynamic>>(refuse!);
        return Ok(data);
      }
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  ApiFailure? refuse;
  final List<String> calls = <String>[];
  Map<String, dynamic> data = watchJson();
}

Future<({FakeApi api, FakeWatchServer server})> openApp(WidgetTester tester) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  final server = FakeWatchServer(api);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 4400);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return (api: api, server: server);
}

Future<void> tapKey(WidgetTester tester, String key) async {
  if (key.startsWith('home-') && find.byKey(Key(key)).evaluate().isEmpty) {
    await tester.scrollUntilVisible(find.byKey(Key(key)), 300, scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first);
  }
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Future<void> openWatch(WidgetTester tester) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, 'home-watch');
}

void main() {
  test('a session reads the site\'s fields', () {
    final s = WatchSession(watchJson()['sessions'][0] as Map<String, dynamic>);
    expect(s.live, isTrue);
    expect(s.hostName, 'سارة خليل');
    expect(s.conversationId, 'cv1');
    expect(WatchSession(<String, dynamic>{}).hostName, '');
    expect(appRouteOf('/watch'), '/watch');
  });

  group('«نتفرّج سوا»', () {
    testWidgets('live sessions first, the ended ones after, and the note about the player with its fix', (tester) async {
      final app = await openApp(tester);
      await openWatch(tester);
      expect(app.server.calls, <String>['/api/watch/home']);
      expect(find.text('محاضرة التسويق'), findsOneWidget);
      expect(find.text('شرح المنتج'), findsOneWidget);
      expect(find.text(tr('watch.live')), findsOneWidget);
      expect(find.text(tr('watch.past')), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(const Key('watch-s1'))).dy, lessThan(tester.getTopLeft(find.byKey(const Key('watch-s2'))).dy));
      expect(find.textContaining(tr('watch.phone.warn')), findsOneWidget);
      expect(find.textContaining(tr('watch.phone.fix')), findsOneWidget);
    });

    testWidgets('a tap goes to the session\'s talk', (tester) async {
      await openApp(tester);
      await openWatch(tester);
      await tester.tap(find.byKey(const Key('watch-s1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('watch-list')), findsNothing);
    });

    testWidgets('no sessions says so', (tester) async {
      await openApp(tester).then((a) => a.server.data = <String, dynamic>{'spaceId': 'w1', 'sessions': <Object?>[], 'candidates': <Object?>[], 'canStart': false});
      await openWatch(tester);
      expect(find.text(tr('watch.empty')), findsOneWidget);
    });

    testWidgets('a person the site refuses (external partner, switch off or no box) gets the «not here» note', (tester) async {
      await openApp(tester).then((a) => a.server.refuse = failureOf(403, '{"error":"forbidden","message":"section.view_denied"}'));
      await openWatch(tester);
      expect(find.text(tr('section.view_denied')), findsOneWidget);
      expect(find.byKey(const Key('watch-list')), findsNothing);
    });
  });
}
