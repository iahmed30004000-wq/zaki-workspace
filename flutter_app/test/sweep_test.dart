import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/net/api_result.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/projects_fixtures.dart';
import 'support/work_fixtures.dart' hide todayJson;

/// «Nothing hangs», swept over the rest of the places (the first five are in `polish_test.dart`): for each one, an answer that never comes shows the loading note and the back
/// button still leaves, and a lost connection says so with a retry. The sweep finds a screen that would sit on a blank page.
enum Mode { slow, offline }

const sections = <({String tile, String back, String path})>[
  (tile: 'home-files', back: 'files-back', path: '/api/files'),
  (tile: 'home-calendar', back: 'calendar-back', path: '/api/calendar'),
  (tile: 'home-documents', back: 'documents-back', path: '/api/workspaces'),
  (tile: 'home-knowledge', back: 'knowledge-back', path: '/api/knowledge'),
  (tile: 'home-campaigns', back: 'campaigns-back', path: '/api/campaigns/mine'),
  (tile: 'home-people', back: 'people-back', path: '/api/people'),
  (tile: 'home-spaces', back: 'spaces-back', path: '/api/spaces/overview'),
  (tile: 'home-teamdev', back: 'teamdev-back', path: '/api/team-development/people'),
  (tile: 'home-goals', back: 'goals-back', path: '/api/goals'),
  (tile: 'home-checkins', back: 'checkins-back', path: '/api/checkins/today'),
  (tile: 'home-time', back: 'time-back', path: '/api/time/me'),
  (tile: 'home-guide', back: 'guide-back', path: '/api/guide'),
  (tile: 'home-production', back: 'production-back', path: '/api/production'),
  (tile: 'home-departments', back: 'departments-back', path: '/api/departments'),
  (tile: 'home-analytics', back: 'analytics-back', path: '/api/analytics'),
  (tile: 'home-requests', back: 'requests-back', path: '/api/work/requests'),
  (tile: 'home-watch', back: 'watch-back', path: '/api/watch/home'),
];

Future<void> openApp(WidgetTester tester, String gated, Mode mode) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  final projects = FakeProjectsServer(api);
  projects.projects = projectsJson();
  FakeWorkServer(api);
  final inner = api.server!;
  final never = Completer<void>();
  api.server = (method, path, query, body) async {
    if (path == gated || path.startsWith('$gated/') || path.startsWith('$gated?')) {
      if (mode == Mode.slow) await never.future;
      return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
    }
    return inner(method, path, query, body);
  };
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 4400);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, String key, {bool settle = true}) async {
  final finder = find.byKey(Key(key));
  if (key.startsWith('home-') && finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 300, scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first);
  }
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 400));
  }
}

void main() {
  for (final s in sections) {
    testWidgets('${s.tile}: an answer that never comes shows the loading note and the back button still leaves', (tester) async {
      await openApp(tester, s.path, Mode.slow);
      await tapKey(tester, 'nav-me');
      await tapKey(tester, s.tile, settle: false);
      await tester.pump(const Duration(seconds: 2));
      expect(find.byKey(const Key('loading-note')), findsWidgets, reason: 'a blank page is a hang');
      await tester.tap(find.byKey(Key(s.back)));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(Key(s.back)), findsNothing);
      expect(find.byKey(Key(s.tile)), findsOneWidget);
    });

    testWidgets('${s.tile}: a lost connection says so, with a retry', (tester) async {
      await openApp(tester, s.path, Mode.offline);
      await tapKey(tester, 'nav-me');
      await tapKey(tester, s.tile);
      expect(find.byKey(const Key('work-retry')), findsOneWidget, reason: 'a failure without a way out is a hang');
    });
  }
}
