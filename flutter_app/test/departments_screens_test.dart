import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/filters/filter_state.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/work/work_text.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

Map<String, dynamic> deptJson(String id, String name, {String? emoji, String? lead, int open = 3, int overdue = 1, List<Map<String, dynamic>>? members}) => <String, dynamic>{
      'id': id,
      'name': name,
      'emoji': emoji,
      'color': null,
      'leadId': lead,
      'members': members ?? <Map<String, dynamic>>[<String, dynamic>{'id': 'u2', 'name': 'سارة خليل', 'jobTitle': 'مبيعات', 'role': 'LEAD'}, <String, dynamic>{'id': 'u3', 'name': 'خالد عمر', 'jobTitle': null, 'role': 'MEMBER'}],
      'projectsCount': 2,
      'openTasks': open,
      'overdueTasks': overdue,
      'openTickets': 4,
    };

class FakeDepartmentsServer {
  FakeDepartmentsServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      if (path == '/api/departments') {
        calls.add(path);
        if (refuse != null) return Err<Map<String, dynamic>>(refuse!);
        return Ok(<String, dynamic>{'departments': departments});
      }
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  ApiFailure? refuse;
  final List<String> calls = <String>[];
  List<Map<String, dynamic>> departments = <Map<String, dynamic>>[
    deptJson('d1', 'المبيعات', emoji: '💼', lead: 'u2'),
    deptJson('d2', 'الدعم', overdue: 0, members: <Map<String, dynamic>>[]),
  ];
}

Future<({FakeApi api, FakeDepartmentsServer server})> openApp(WidgetTester tester) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  final server = FakeDepartmentsServer(api);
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

Future<void> openDepartments(WidgetTester tester) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, 'home-departments');
}

void main() {
  test('the site\'s address is the phone\'s, and what is typed is never kept (a department lists people)', () {
    expect(appRouteOf('/departments'), '/departments');
    expect(keepsQuery('departments'), isFalse);
  });

  group('«الأقسام»', () {
    testWidgets('each department with the site\'s numbers, and a tap lists its people with the lead marked', (tester) async {
      final app = await openApp(tester);
      await openDepartments(tester);
      expect(app.server.calls, <String>['/api/departments']);
      expect(find.byKey(const Key('department-d1')), findsOneWidget);
      expect(find.textContaining(tr('dept.stat.overdue', <String, Object?>{'n': 1})), findsOneWidget);
      await tapKey(tester, 'department-d1');
      expect(find.byKey(const Key('dept-member-u2')), findsOneWidget);
      expect(find.text('مبيعات · ${tr('dept.lead')}'), findsOneWidget);
      expect(find.byKey(const Key('dept-member-u3')), findsOneWidget);
    });

    testWidgets('a department with nobody says so; the search narrows the list', (tester) async {
      await openApp(tester);
      await openDepartments(tester);
      await tapKey(tester, 'department-d2');
      expect(find.text(tr('dept.noMembers')), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('filter-search-departments')), 'سارة');
      await tester.pump();
      expect(find.byKey(const Key('department-d1')), findsOneWidget);
      expect(find.byKey(const Key('department-d2')), findsNothing);
    });

    testWidgets('somebody without the directory switch gets the site\'s «not here» note and no names', (tester) async {
      await openApp(tester).then((a) => a.server.refuse = failureOf(403, '{"error":"forbidden","message":"directory.denied"}'));
      await openDepartments(tester);
      expect(find.text(tr('section.view_denied')), findsOneWidget);
      expect(find.byKey(const Key('department-d1')), findsNothing);
    });

    testWidgets('no departments yet says so', (tester) async {
      await openApp(tester).then((a) => a.server.departments = <Map<String, dynamic>>[]);
      await openDepartments(tester);
      expect(find.text(tr('dept.noDepartments')), findsOneWidget);
    });
  });
}
