import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/work/work_text.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

Map<String, dynamic> personJson(String id, String name, {String role = 'MEMBER', String? job, String? email}) => <String, dynamic>{'id': id, 'name': name, 'jobTitle': job, 'role': role, 'email': email, 'avatarUrl': null};

class FakePeopleServer {
  FakePeopleServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      if (path == '/api/people') {
        calls.add(path);
        if (refuse != null) return Err<Map<String, dynamic>>(refuse!);
        return Ok(<String, dynamic>{'people': people});
      }
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  ApiFailure? refuse;
  final List<String> calls = <String>[];
  List<Map<String, dynamic>> people = <Map<String, dynamic>>[
    personJson('u1', 'أحمد الصباغ', role: 'OWNER', job: 'المالك'),
    personJson('u2', 'سارة خليل', role: 'LEAD', job: 'مسؤولة المبيعات', email: 'sara@example.test'),
    personJson('u3', 'خالد عمر', job: 'مصمم'),
  ];
}

Future<({FakeApi api, FakePeopleServer server, FakeChatServer chat})> openApp(WidgetTester tester) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  final server = FakePeopleServer(api);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return (api: api, server: server, chat: chat);
}

Future<void> tapKey(WidgetTester tester, String key) async {
  if (key.startsWith('home-') && find.byKey(Key(key)).evaluate().isEmpty) {
    await tester.scrollUntilVisible(find.byKey(Key(key)), 300, scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first);
  }
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Future<void> openPeople(WidgetTester tester) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, 'home-people');
}

void main() {
  test('the site\'s address for the directory is the phone\'s', () {
    expect(appRouteOf('/teams'), '/people');
  });

  group('«الناس»', () {
    testWidgets('the colleagues with their title and rank, read live', (tester) async {
      final app = await openApp(tester);
      await openPeople(tester);
      expect(app.server.calls, <String>['/api/people']);
      expect(find.byKey(const Key('person-u1')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('person-u1')), matching: find.text(tr('role.owner'))), findsOneWidget);
      expect(find.text('مسؤولة المبيعات · sara@example.test'), findsOneWidget);
    });

    testWidgets('search and rank narrow the list', (tester) async {
      await openApp(tester);
      await openPeople(tester);
      await tester.enterText(find.byKey(const Key('filter-search-people')), 'ساره');
      await tester.pump();
      expect(find.byKey(const Key('person-u2')), findsOneWidget);
      expect(find.byKey(const Key('person-u3')), findsNothing);
      await tester.enterText(find.byKey(const Key('filter-search-people')), '');
      await tester.pump();
      await tapKey(tester, 'filter-button-people');
      await tapKey(tester, 'filter-state-member');
      await tapKey(tester, 'filter-sheet-done');
      expect(find.byKey(const Key('person-u3')), findsOneWidget);
      expect(find.byKey(const Key('person-u1')), findsNothing);
      expect(find.byKey(const Key('filter-on-people')), findsOneWidget);
    });

    testWidgets('a person without the directory switch gets the site\'s «not here» note and no names', (tester) async {
      await openApp(tester).then((a) => a.server.refuse = failureOf(403, '{"error":"forbidden","message":"directory.denied"}'));
      await openPeople(tester);
      expect(find.text(tr('section.view_denied')), findsOneWidget);
      expect(find.byKey(const Key('person-u1')), findsNothing);
    });

    testWidgets('a tap opens the private chat with that person', (tester) async {
      final app = await openApp(tester);
      await openPeople(tester);
      await tapKey(tester, 'person-u2');
      expect(app.api.calls, contains('POST /api/chat/dm'));
      expect(find.byKey(const Key('person-u2')), findsNothing, reason: 'the conversation covers the list');
    });
  });
}
