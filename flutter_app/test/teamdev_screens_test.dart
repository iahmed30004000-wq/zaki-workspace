import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/work/work_text.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

Map<String, dynamic> scoreJson(String id, String name, {num? score, String? band, String? light, String? suggested, String? job}) =>
    <String, dynamic>{'userId': id, 'name': name, 'jobTitle': job, 'score': score, 'band': band, 'light': light, 'suggestedLight': suggested, 'reviews': 0};

class FakeTeamDevServer {
  FakeTeamDevServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      if (path == '/api/team-development/people') {
        calls.add('$method $path');
        if (refuse != null) return Err<Map<String, dynamic>>(refuse!);
        return Ok(<String, dynamic>{'table': <String, dynamic>{'rows': rows}});
      }
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  ApiFailure? refuse;
  final List<String> calls = <String>[];
  List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
    scoreJson('u2', 'سارة خليل', score: 84.4, band: 'excellent', light: 'GREEN', job: 'مبيعات'),
    scoreJson('u3', 'خالد عمر', score: 40, band: 'support', suggested: 'RED'),
    scoreJson('u4', 'منى', score: null),
  ];
}

Future<({FakeApi api, FakeTeamDevServer server})> openApp(WidgetTester tester) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  final server = FakeTeamDevServer(api);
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

Future<void> openTeamDev(WidgetTester tester) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, 'home-teamdev');
}

void main() {
  test('the site\'s address for «الأداء والتطوير» is the phone\'s', () {
    expect(appRouteOf('/development'), '/team-development');
  });

  group('«الأداء والتطوير»', () {
    testWidgets('each person with the score, band and light the site computed, and the system\'s suggestion marked as such', (tester) async {
      final app = await openApp(tester);
      await openTeamDev(tester);
      expect(app.server.calls, <String>['GET /api/team-development/people']);
      expect(find.text('مبيعات · 84 ${tr('teamdev.score.value')} · ${tr('teamdev.band.excellent')}'), findsOneWidget);
      expect(find.text(tr('teamdev.light.GREEN')), findsOneWidget);
      expect(find.text('${tr('teamdev.light.system')}: ${tr('teamdev.light.RED')}'), findsOneWidget);
      expect(find.text(tr('teamdev.score.nothing')), findsOneWidget, reason: 'no number is invented for somebody without data');
    });

    testWidgets('somebody who may not read it gets the site\'s «not here» note and no names', (tester) async {
      await openApp(tester).then((a) => a.server.refuse = failureOf(404, '{"error":"not_found","message":"teamdev.not_found"}'));
      await openTeamDev(tester);
      expect(find.text(tr('section.view_denied')), findsOneWidget);
      expect(find.byKey(const Key('score-u2')), findsNothing);
    });

    testWidgets('a lost connection shows the failure with a retry that works', (tester) async {
      final app = await openApp(tester);
      app.server.refuse = offlineFailure('appshell.net.offline');
      await openTeamDev(tester);
      expect(find.byKey(const Key('work-retry')), findsOneWidget);
      app.server.refuse = null;
      await tapKey(tester, 'work-retry');
      expect(find.byKey(const Key('score-u2')), findsOneWidget);
    });
  });
}
