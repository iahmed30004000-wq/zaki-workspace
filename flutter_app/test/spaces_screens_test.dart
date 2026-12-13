import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/work/work_text.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

Map<String, dynamic> cardJson(String id, String name, {String kind = 'STANDARD', int open = 0, int overdue = 0, int unread = 0, int members = 1, String? emoji}) =>
    <String, dynamic>{'id': id, 'name': name, 'kind': kind, 'open': open, 'overdue': overdue, 'unread': unread, 'members': members, 'emoji': emoji};

class FakeSpacesServer {
  FakeSpacesServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      if (path == '/api/spaces/overview') {
        calls.add(path);
        if (refuse != null) return Err<Map<String, dynamic>>(refuse!);
        return Ok(<String, dynamic>{'cards': cards, 'hereId': 'w2', 'archived': <Object?>[]});
      }
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  ApiFailure? refuse;
  final List<String> calls = <String>[];
  List<Map<String, dynamic>> cards = <Map<String, dynamic>>[
    cardJson('w1', 'الشركة', kind: 'HQ', open: 12, overdue: 3, unread: 4, members: 9, emoji: '🏢'),
    cardJson('w2', 'التسويق', open: 5, members: 4),
  ];
}

Future<({FakeApi api, FakeSpacesServer server})> openApp(WidgetTester tester) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  final server = FakeSpacesServer(api);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 2600);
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

Future<void> openSpaces(WidgetTester tester) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, 'home-spaces');
}

void main() {
  test('the site\'s address for «كل المساحات» is the phone\'s', () {
    expect(appRouteOf('/spaces'), '/spaces');
  });

  group('«كل المساحات»', () {
    testWidgets('one row per space with its numbers, and «إنت هون» on the one the person is in', (tester) async {
      final app = await openApp(tester);
      await openSpaces(tester);
      expect(app.server.calls, <String>['/api/spaces/overview']);
      expect(find.byKey(const Key('space-w1')), findsOneWidget);
      expect(find.text('${tr('spaces.overview.open')} 12 · ${tr('spaces.overview.overdue')} 3 · ${tr('spaces.overview.unread')} 4 · ${tr('spaces.overview.members')} 9'), findsOneWidget);
      expect(find.byKey(const Key('space-here-w2')), findsOneWidget);
      expect(find.byKey(const Key('space-here-w1')), findsNothing);
    });

    testWidgets('a person who is not an owner or an admin gets the site\'s refusal and no space', (tester) async {
      await openApp(tester).then((a) => a.server.refuse = failureOf(404, '{"error":"not_found","message":"spaces.manage_denied"}'));
      await openSpaces(tester);
      expect(find.text(tr('spaces.manage_denied')), findsOneWidget);
      expect(find.byKey(const Key('space-w1')), findsNothing);
    });

    testWidgets('a tap opens the space\'s topics', (tester) async {
      await openApp(tester);
      await openSpaces(tester);
      await tapKey(tester, 'space-w2');
      expect(find.byKey(const Key('spaces-list')), findsNothing, reason: 'the space covers the list');
    });
  });
}
