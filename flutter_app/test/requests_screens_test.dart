import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/requests/requests_state.dart';
import 'package:zaki_workspace/src/work/work_text.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

Map<String, dynamic> waitingJson() => <String, dynamic>{
      'total': 3,
      'sections': <Map<String, dynamic>>[
        <String, dynamic>{
          'key': 'approvals',
          'total': 2,
          'rows': <Map<String, dynamic>>[
            <String, dynamic>{'kind': 'approval', 'id': 'a1', 'title': 'شراء شاشة', 'byName': 'سارة خليل', 'place': 'المشتريات', 'at': '2026-12-10T08:00:00.000Z', 'canDecide': true},
          ],
        },
        <String, dynamic>{
          'key': 'cards',
          'total': 1,
          'rows': <Map<String, dynamic>>[
            <String, dynamic>{'kind': 'card', 'id': 'c1', 'title': 'بطاقة للمراجعة', 'byName': 'خالد عمر'},
          ],
        },
        <String, dynamic>{'key': 'tickets', 'total': 0, 'rows': <Object?>[]},
      ],
    };

Map<String, dynamic> mineJson() => <String, dynamic>{
      'total': 1,
      'sections': <Map<String, dynamic>>[
        <String, dynamic>{
          'key': 'assignments',
          'total': 1,
          'rows': <Map<String, dynamic>>[
            <String, dynamic>{'kind': 'assign', 'id': 'r1', 'taskId': 't9', 'title': 'تجهيز التقرير', 'waitingOn': 'سارة'},
          ],
        },
      ],
    };

class FakeRequestsServer {
  FakeRequestsServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      if (path == '/api/work/requests') {
        calls.add(query['tab'] ?? '');
        if (refuse != null) return Err<Map<String, dynamic>>(refuse!);
        return Ok(query['tab'] == 'mine' ? mine : waiting);
      }
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  ApiFailure? refuse;
  final List<String> calls = <String>[];
  Map<String, dynamic> waiting = waitingJson();
  Map<String, dynamic> mine = mineJson();
}

Future<({FakeApi api, FakeRequestsServer server})> openApp(WidgetTester tester) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  final server = FakeRequestsServer(api);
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

Future<void> openRequests(WidgetTester tester) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, 'home-requests');
}

void main() {
  test('each kind of row points at the phone\'s own screen, and a card at none', () {
    expect(RequestRow(<String, dynamic>{'kind': 'approval', 'id': 'a1'}).route, '/approval/a1');
    expect(RequestRow(<String, dynamic>{'kind': 'assign', 'id': 'r1', 'taskId': 't9'}).route, '/task/t9');
    expect(RequestRow(<String, dynamic>{'kind': 'ticket', 'id': 'k1'}).route, '/ticket/k1');
    expect(RequestRow(<String, dynamic>{'kind': 'sheet', 'id': 's1'}).route, '/product/s1');
    expect(RequestRow(<String, dynamic>{'kind': 'card', 'id': 'c1'}).route, isNull);
    expect(appRouteOf('/requests'), '/requests');
  });

  group('«الطلبات»', () {
    testWidgets('waiting for me: sections with rows, an empty section is not shown, a row opens nothing for a card', (tester) async {
      final app = await openApp(tester);
      await openRequests(tester);
      expect(app.server.calls, <String>['waiting']);
      expect(find.byKey(const Key('request-approval-a1')), findsOneWidget);
      expect(find.text('شراء شاشة'), findsOneWidget);
      expect(find.byKey(const Key('request-card-c1')), findsOneWidget);
      expect(find.textContaining(tr('workreq.section.tickets')), findsNothing);
      expect(find.text(tr('workreq.more', <String, Object?>{'n': 1})), findsOneWidget);
      await tester.tap(find.byKey(const Key('request-card-c1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('requests-list')), findsOneWidget);
    });

    testWidgets('«طلباتي» asks the site for the other tab and uses the «mine» headings', (tester) async {
      final app = await openApp(tester);
      await openRequests(tester);
      await tapKey(tester, 'requests-tab-mine');
      expect(app.server.calls, <String>['waiting', 'mine']);
      expect(find.byKey(const Key('request-assign-r1')), findsOneWidget);
      expect(find.textContaining(tr('workreq.section.assignments.mine')), findsOneWidget);
    });

    testWidgets('nothing waiting says so; a person refused by the site gets its note and no list', (tester) async {
      await openApp(tester).then((a) => a.server.waiting = <String, dynamic>{'total': 0, 'sections': <Object?>[]});
      await openRequests(tester);
      expect(find.text(tr('workreq.empty.waiting.title')), findsOneWidget);
    });

    testWidgets('a person the site refuses (external partner or switch off) gets the «not here» note', (tester) async {
      await openApp(tester).then((a) => a.server.refuse = failureOf(403, '{"error":"forbidden","message":"section.view_denied"}'));
      await openRequests(tester);
      expect(find.text(tr('section.view_denied')), findsOneWidget);
      expect(find.byKey(const Key('requests-list')), findsNothing);
    });
  });
}
