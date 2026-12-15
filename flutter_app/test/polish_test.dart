import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';

import 'support/back_arrow.dart';
import 'support/chat_fixtures.dart';
import 'support/desk_fixtures.dart';
import 'support/f6b_fixtures.dart';
import 'support/fakes.dart';
import 'support/projects_fixtures.dart';
import 'support/work_fixtures.dart' hide todayJson;

/// «Nothing hangs»: for every list, a first answer that is slow shows a clear loading note and the back button still works; a lost connection shows a clear failure with a retry that works once the site answers; an empty answer says so.
enum Mode { slow, offline, ok }

class Switch {
  Mode mode = Mode.ok;
  final Completer<void> never = Completer<void>();
}

Future<Switch> openApp(WidgetTester tester) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  FakeWorkServer(api);
  final projects = FakeProjectsServer(api);
  projects.projects = projectsJson();
  final desk = FakeDeskServer(api);
  desk.tickets = <Map<String, dynamic>>[ticketRowJson('t1', 7, 'الطلب ما وصل')];
  FakeF6bServer(api).customers = <Map<String, dynamic>>[customerJson('c1', 'شركة النور')];
  final sw = Switch();
  final inner = api.server!;
  api.server = (method, path, query, body) async {
    final section = path.startsWith('/api/tickets') || path.startsWith('/api/crm') || path.startsWith('/api/ideas') || path.startsWith('/api/approvals') || path == '/api/work/projects';
    if (section && sw.mode == Mode.slow) {
      await sw.never.future;
    }
    if (section && sw.mode == Mode.offline) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
    return inner(method, path, query, body);
  };
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return sw;
}

Future<void> tapKey(WidgetTester tester, String key, {bool settle = true}) async {
  final finder = find.byKey(Key(key));
  if (key.startsWith('home-') && finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 300, scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first);
  }
  await tester.ensureVisible(finder);
  final dy = tester.getCenter(finder).dy;
  // clear of the bar at the bottom, by the exact way: a plain drag of the row's own distance, settled (the list under the bar over the places is shorter)
  if (dy > 700) await tester.drag(find.byType(ListView).first, Offset(0, -(dy - 300)));
  await tester.pumpAndSettle();
  await tester.pump();
  await tester.tap(finder);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 400));
  }
}

const sections = <({String tile, String back, String list})>[
  (tile: 'home-tickets', back: 'tickets-back', list: 'tickets-list'),
  (tile: 'home-crm', back: 'crm-back', list: 'customers-list'),
  (tile: 'home-ideas', back: 'ideas-back', list: ''),
  (tile: 'home-approvals', back: 'approvals-back', list: ''),
  (tile: 'home-projects', back: 'projects-back', list: ''),
];

void main() {
  for (final s in sections) {
    testWidgets('${s.tile}: a slow first answer shows the loading note and the back button still works', (tester) async {
      final sw = await openApp(tester);
      sw.mode = Mode.slow;
      await tapKey(tester, 'nav-me');
      await tapKey(tester, s.tile, settle: false);
      await tester.pump(const Duration(seconds: 2));
      expect(find.byKey(const Key('loading-note')), findsOneWidget);
      expect(find.text(tr('chath.loading')), findsOneWidget);
      expectBackArrow(tester, s.back);
      await tester.tap(find.byKey(Key(s.back)));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(Key(s.back)), findsNothing, reason: 'the person is not stuck on a screen that waits');
      expect(find.byKey(Key(s.tile)), findsOneWidget);
    });

    testWidgets('${s.tile}: a lost connection says so with a retry that works when the site answers', (tester) async {
      final sw = await openApp(tester);
      sw.mode = Mode.offline;
      await tapKey(tester, 'nav-me');
      await tapKey(tester, s.tile);
      expect(find.byKey(const Key('work-retry')), findsOneWidget);
      expect(find.text(tr('mytasks.error.load')), findsOneWidget);
      sw.mode = Mode.ok;
      await tapKey(tester, 'work-retry');
      expect(find.byKey(const Key('work-retry')), findsNothing);
      expect(find.byKey(const Key('loading-note')), findsNothing);
      if (s.list.isNotEmpty) expect(find.byKey(Key(s.list)), findsOneWidget);
    });
  }
}
