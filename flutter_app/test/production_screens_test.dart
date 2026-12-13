import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/production/production_state.dart';
import 'package:zaki_workspace/src/work/work_text.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

Map<String, dynamic> routineJson(String id, String title, {String? assignee = 'سارة', String? department = 'المبيعات', String? doneAt, bool archived = false}) =>
    <String, dynamic>{'id': id, 'title': title, 'description': null, 'departmentName': department, 'assigneeId': null, 'assigneeName': assignee, 'doneAt': doneAt, if (archived) 'archived': true};

class FakeProductionServer {
  FakeProductionServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      if (path == '/api/production') {
        calls.add('GET ${query['day']}');
        if (refuse != null) return Err<Map<String, dynamic>>(refuse!);
        final day = query['day'] ?? '2026-12-13';
        return Ok(<String, dynamic>{'day': day, 'items': items.map((m) => <String, dynamic>{...m, if (ticked.contains('$day/${m['id']}')) 'doneAt': '2026-12-13T08:00:00.000Z'}).toList()});
      }
      if (path == '/api/production/checklist') {
        final b = body! as Map;
        calls.add('POST ${b['day']} ${b['routineId']} ${b['done']}');
        if (b['done'] == true) {
          ticked.add('${b['day']}/${b['routineId']}');
        } else {
          ticked.remove('${b['day']}/${b['routineId']}');
        }
        return Ok(<String, dynamic>{'ok': true});
      }
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  ApiFailure? refuse;
  final List<String> calls = <String>[];
  final Set<String> ticked = <String>{};
  List<Map<String, dynamic>> items = <Map<String, dynamic>>[
    routineJson('r1', 'جرد الصندوق'),
    routineJson('r2', 'تنظيف المستودع', assignee: null, department: null),
    routineJson('r3', 'روتين قديم', archived: true, doneAt: '2026-12-12T08:00:00.000Z'),
  ];
}

Future<({FakeApi api, FakeProductionServer server})> openApp(WidgetTester tester) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  final server = FakeProductionServer(api);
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

Future<void> openProduction(WidgetTester tester) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, 'home-production');
}

void main() {
  test('a day is moved by the calendar alone, across a month and a year', () {
    expect(shiftDay('2026-12-31', 1), '2027-01-01');
    expect(shiftDay('2026-03-01', -1), '2026-02-28');
    expect(shiftDay('2028-03-01', -1), '2028-02-29');
    expect(shiftDay('not a day', 1), 'not a day');
  });

  test('the site\'s address is the phone\'s', () {
    expect(appRouteOf('/production'), '/production');
  });

  group('«الروتين اليومي»', () {
    testWidgets('the company\'s today with who each job is for, and the old log of a converted routine cannot be ticked', (tester) async {
      final app = await openApp(tester);
      await openProduction(tester);
      expect(app.server.calls, <String>['GET null']);
      expect(find.text('${tr('prod.assignedTo')} سارة · المبيعات'), findsOneWidget);
      expect(find.text(tr('prod.unassigned')), findsOneWidget);
      expect(find.text('1/3 ${tr('prod.doneRatio')}'), findsOneWidget);
      expect(tester.widget<Checkbox>(find.byKey(const Key('routine-check-r3'))).onChanged, isNull, reason: 'archived: read only');
    });

    testWidgets('a tick is sent for the day shown and the list is read again', (tester) async {
      final app = await openApp(tester);
      await openProduction(tester);
      await tapKey(tester, 'routine-check-r1');
      expect(app.server.calls, contains('POST 2026-12-13 r1 true'));
      expect(find.text('2/3 ${tr('prod.doneRatio')}'), findsOneWidget);
      await tapKey(tester, 'routine-check-r1');
      expect(app.server.calls, contains('POST 2026-12-13 r1 false'));
      expect(find.text('1/3 ${tr('prod.doneRatio')}'), findsOneWidget);
    });

    testWidgets('the arrows go to the day before and after, and a tick there is for that day', (tester) async {
      final app = await openApp(tester);
      await openProduction(tester);
      await tapKey(tester, 'production-prev');
      expect(app.server.calls.last, 'GET 2026-12-12');
      await tapKey(tester, 'routine-check-r1');
      expect(app.server.calls, contains('POST 2026-12-12 r1 true'));
      await tapKey(tester, 'production-next');
      expect(app.server.calls.last, 'GET 2026-12-13');
    });

    testWidgets('a person without the section gets the site\'s «not here» note', (tester) async {
      await openApp(tester).then((a) => a.server.refuse = failureOf(403, '{"error":"forbidden","message":"section.view_denied"}'));
      await openProduction(tester);
      expect(find.text(tr('section.view_denied')), findsOneWidget);
      expect(find.byKey(const Key('routine-r1')), findsNothing);
    });

    testWidgets('a day with nothing scheduled says so', (tester) async {
      await openApp(tester).then((a) => a.server.items = <Map<String, dynamic>>[]);
      await openProduction(tester);
      expect(find.text(tr('prod.noSchedule')), findsWidgets);
    });
  });
}
