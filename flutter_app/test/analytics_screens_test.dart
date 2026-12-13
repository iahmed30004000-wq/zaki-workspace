import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/analytics/analytics_state.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/work/work_text.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

Map<String, dynamic> analyticsJson({int total = 20, int open = 12, int completed = 8, int overdue = 3, int ideas = 5}) => <String, dynamic>{
      'total': total,
      'open': open,
      'completed': completed,
      'overdue': overdue,
      'created30': 7,
      'completed30': 4,
      'upcoming7': 2,
      'ideas': ideas,
      'workspaces': 3,
      'projects': 6,
      'byPriority': <Map<String, dynamic>>[<String, dynamic>{'priority': 'URGENT', 'n': 2}, <String, dynamic>{'priority': 'NORMAL', 'n': 10}],
      'ideasByStatus': <Map<String, dynamic>>[<String, dynamic>{'status': 'NEW', 'n': 4}, <String, dynamic>{'status': 'LAUNCHED', 'n': 1}],
      'workload': <Map<String, dynamic>>[<String, dynamic>{'userId': 'u2', 'name': 'سارة خليل', 'n': 7}, <String, dynamic>{'userId': 'u3', 'name': 'خالد عمر', 'n': 5}],
    };

class FakeAnalyticsServer {
  FakeAnalyticsServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      if (path == '/api/analytics') {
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
  Map<String, dynamic> data = analyticsJson();
}

Future<({FakeApi api, FakeAnalyticsServer server})> openApp(WidgetTester tester) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  final server = FakeAnalyticsServer(api);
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

Future<void> openAnalytics(WidgetTester tester) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, 'home-analytics');
}

void main() {
  test('the completion rate is rounded like the site and absent while there is no task', () {
    expect(Analytics(analyticsJson()).completionRate, 40);
    expect(Analytics(analyticsJson(total: 0, completed: 0)).completionRate, isNull);
    expect(appRouteOf('/analytics'), '/analytics');
  });

  group('«التقارير»', () {
    testWidgets('the numbers the site counted, by priority, by person and by idea status', (tester) async {
      final app = await openApp(tester);
      await openAnalytics(tester);
      expect(app.server.calls, <String>['/api/analytics']);
      expect(tester.widget<Text>(find.byKey(const Key('stat-overdue'))).data, '3');
      expect(tester.widget<Text>(find.byKey(const Key('stat-open'))).data, '12');
      expect(find.text(tr('analytics.completionRate', <String, Object?>{'rate': 40})), findsOneWidget);
      expect(find.text(tr('analytics.overdueNote')), findsOneWidget);
      expect(find.byKey(const Key('prio-URGENT')), findsOneWidget);
      expect(find.text('سارة خليل'), findsOneWidget);
      expect(find.byKey(const Key('idea-NEW')), findsOneWidget);
    });

    testWidgets('nothing late says it is fine; no open tasks, workload or ideas say so', (tester) async {
      await openApp(tester).then((a) => a.server.data = <String, dynamic>{...analyticsJson(open: 0, overdue: 0, ideas: 0), 'workload': <Object?>[], 'byPriority': <Object?>[]});
      await openAnalytics(tester);
      expect(find.text(tr('analytics.allGood')), findsOneWidget);
      expect(find.text(tr('analytics.noOpen')), findsOneWidget);
      expect(find.text(tr('analytics.noWorkload')), findsOneWidget);
      expect(find.text(tr('analytics.noIdeas')), findsOneWidget);
    });

    testWidgets('a person without the reports box, or an external partner, gets the site\'s «not here» note and no numbers', (tester) async {
      await openApp(tester).then((a) => a.server.refuse = failureOf(403, '{"error":"forbidden","message":"section.view_denied"}'));
      await openAnalytics(tester);
      expect(find.text(tr('section.view_denied')), findsOneWidget);
      expect(find.byKey(const Key('stat-open')), findsNothing);
    });
  });
}
