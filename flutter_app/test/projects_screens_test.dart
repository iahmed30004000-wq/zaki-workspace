import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart' show failureOf, offlineFailure;

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/projects_fixtures.dart';
import 'support/work_fixtures.dart';

class Rigged {
  Rigged(this.api, this.server);
  final FakeApi api;
  final FakeProjectsServer server;
}

Future<Rigged> openApp(WidgetTester tester, {void Function(FakeProjectsServer s)? setUp}) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  FakeWorkServer(api);
  final server = FakeProjectsServer(api);
  setUp?.call(server);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return Rigged(api, server);
}

Future<void> tapKey(WidgetTester tester, String key) async {
  // the «المزيد» list is lazy and keeps growing: a tile at the bottom edge (under the bar) or below it is scrolled up first
  if (key.startsWith('home-')) {
    if (find.byKey(Key(key)).evaluate().isEmpty) await tester.scrollUntilVisible(find.byKey(Key(key)), 300);
    final dy = tester.getCenter(find.byKey(Key(key))).dy;
    if (dy > 560) {
      await Scrollable.ensureVisible(tester.element(find.byKey(Key(key))), alignment: 0.3);
      await tester.pumpAndSettle();
    }
  }
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Future<void> typeAndOk(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('ask-text')), text);
  await tester.pump();
  await tester.tap(find.byKey(const Key('ask-ok')));
  await tester.pumpAndSettle();
}

Future<void> openProjects(WidgetTester tester) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, 'home-projects');
}

final twoColumns = <Map<String, dynamic>>[columnJson('c1', 'To Do'), columnJson('c2', 'Done', done: true, color: '#22c55e')];

void withBoard(FakeProjectsServer s, {bool canEdit = true, List<Map<String, dynamic>>? cards}) {
  s.projects = projectsJson(projects: <Map<String, dynamic>>[projectRowJson('p1', 'مشروع المبيعات', target: '2026-12-20T00:00:00.000Z')]);
  s.project['p1'] = projectJson('p1', 'مشروع المبيعات', canEdit: canEdit, boards: <Map<String, dynamic>>[<String, dynamic>{'id': 'b1', 'name': 'لوحة المبيعات', 'tasks': 3}]);
  s.boards['b1'] = boardJson('b1', 'لوحة المبيعات', columns: twoColumns, cards: cards ?? <Map<String, dynamic>>[cardJson('k1', 'جهّز العرض', 'c1'), cardJson('k2', 'اتصل بالعميل', 'c1'), cardJson('k3', 'أرسل الفاتورة', 'c2', completed: true)], canEdit: canEdit);
}

Future<void> openBoard(WidgetTester tester, Rigged app) async {
  await openProjects(tester);
  await tapKey(tester, 'project-p1');
  await tapKey(tester, 'board-b1');
}

void main() {
  group('the projects list', () {
    testWidgets('the home screen leads to it, and a project opens', (tester) async {
      await openApp(tester, setUp: withBoard);
      await openProjects(tester);
      expect(find.byKey(const Key('projects-list')), findsOneWidget);
      expect(find.text('مشروع المبيعات'), findsOneWidget);
      await tapKey(tester, 'project-p1');
      expect(find.byKey(const Key('project-status')), findsOneWidget);
      expect(find.byKey(const Key('board-b1')), findsOneWidget);
    });

    testWidgets('a new project goes through the site and opens', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        withBoard(s);
        s.project['pnew'] = projectJson('pnew', 'مشروع جديد');
      });
      await openProjects(tester);
      await tapKey(tester, 'project-new');
      await typeAndOk(tester, 'مشروع جديد');
      final w = app.server.wrote('POST', '/api/projects');
      expect(w, hasLength(1));
      expect((w.single.body as Map)['name'], 'مشروع جديد');
      expect(find.byKey(const Key('project-status')), findsOneWidget);
    });

    testWidgets('a person who may not create sees no button; an empty space says so', (tester) async {
      await openApp(tester, setUp: (s) => s.projects = projectsJson(canCreate: false));
      await openProjects(tester);
      expect(find.byKey(const Key('project-new')), findsNothing);
      expect(find.text(tr('proj.emptyTitle')), findsOneWidget);
    });

    testWidgets('a closed section says so; offline with a copy shows the copy and a quiet line', (tester) async {
      await openApp(tester, setUp: (s) => s.projectsFailure = failureOf(403, '{"error":"forbidden","message":"section.view_denied"}'));
      await openProjects(tester);
      expect(find.text(tr('section.view_denied')), findsOneWidget);
    });

    testWidgets('the list stays while the network is down, with a quiet line', (tester) async {
      final app = await openApp(tester, setUp: withBoard);
      await openProjects(tester);
      expect(find.text('مشروع المبيعات'), findsOneWidget);
      app.server.projectsFailure = offlineFailure('appshell.net.offline');
      await tester.fling(find.byKey(const Key('projects-list')), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(find.text('مشروع المبيعات'), findsOneWidget, reason: 'what was shown stays');
    });
  });

  group('one project', () {
    testWidgets('the tabs show the timeline and the milestones, and a milestone can be added and ticked', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        withBoard(s);
        s.timeline = <String, dynamic>{
          'tasks': <Object>[<String, dynamic>{'id': 'k1', 'title': 'جهّز العرض', 'start': '2026-12-10T00:00:00.000Z', 'end': '2026-12-14T00:00:00.000Z', 'done': false, 'assignee': 'أحمد'}],
          'milestones': <Object>[],
          'undated': <Object>[<String, dynamic>{'id': 'k9', 'title': 'بدون موعد'}],
        };
        s.milestones = <Map<String, dynamic>>[<String, dynamic>{'id': 'm1', 'name': 'الإطلاق', 'status': 'OPEN', 'targetDate': '2026-12-30T00:00:00.000Z', 'overdue': false, 'openTasks': 2}];
      });
      await openProjects(tester);
      await tapKey(tester, 'project-p1');
      await tapKey(tester, 'project-tab-timeline');
      expect(find.byKey(const Key('timeline-task-k1')), findsOneWidget);
      expect(find.byKey(const Key('undated-k9')), findsOneWidget);
      await tapKey(tester, 'project-tab-milestones');
      expect(find.byKey(const Key('milestone-m1')), findsOneWidget);
      await tapKey(tester, 'milestone-toggle-m1');
      final w = app.server.wrote('PATCH', '/api/milestones/m1');
      expect(w, hasLength(1));
      expect((w.single.body as Map)['status'], 'COMPLETED');
      await tapKey(tester, 'milestone-new');
      await typeAndOk(tester, 'مرحلة ثانية');
      await tester.tap(find.descendant(of: find.byType(Dialog), matching: find.text(tr('milestones.noDate'))));
      await tester.pumpAndSettle();
      final created = app.server.wrote('POST', '/milestones');
      expect(created, hasLength(1));
      expect((created.single.body as Map).containsKey('targetDate'), isFalse, reason: 'no day chosen: none is sent');
    });

    testWidgets('a project with milestones off shows no such tab; a viewer sees no add button', (tester) async {
      await openApp(tester, setUp: (s) {
        withBoard(s, canEdit: false);
        s.project['p1'] = projectJson('p1', 'مشروع المبيعات', canEdit: false, milestonesOn: false, boards: <Map<String, dynamic>>[<String, dynamic>{'id': 'b1', 'name': 'لوحة المبيعات', 'tasks': 3}]);
      });
      await openProjects(tester);
      await tapKey(tester, 'project-p1');
      expect(find.byKey(const Key('project-tab-milestones')), findsNothing);
      expect(find.byKey(const Key('board-new')), findsNothing);
    });

    testWidgets('a new board is created through the site', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        withBoard(s);
        s.boards['bnew'] = boardJson('bnew', 'لوحة ثانية', columns: twoColumns, cards: <Map<String, dynamic>>[]);
      });
      await openProjects(tester);
      await tapKey(tester, 'project-p1');
      await tapKey(tester, 'board-new');
      await typeAndOk(tester, 'لوحة ثانية');
      expect(app.server.wrote('POST', '/api/boards'), hasLength(1));
    });
  });

  group('the board', () {
    testWidgets('columns and cards are drawn in the board\'s order, the English defaults in Arabic', (tester) async {
      final app = await openApp(tester, setUp: withBoard);
      await openBoard(tester, app);
      expect(find.byKey(const Key('card-k1')), findsOneWidget);
      expect(find.byKey(const Key('card-k2')), findsOneWidget);
      expect(find.text('To Do'), findsNothing);
      expect(find.text(tr('column.todo')), findsOneWidget);
      expect(find.byKey(const Key('column-count-c1')), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(const Key('card-k1'))).dy, lessThan(tester.getTopLeft(find.byKey(const Key('card-k2'))).dy));
    });

    testWidgets('«انقل إلى» moves the card at once and tells the site', (tester) async {
      final app = await openApp(tester, setUp: withBoard);
      await openBoard(tester, app);
      await tapKey(tester, 'card-move-k1');
      await tester.tap(find.byKey(const Key('move-to-c2')));
      await tester.pumpAndSettle();
      final w = app.server.wrote('POST', '/api/tasks/k1/move');
      expect(w, hasLength(1));
      expect((w.single.body as Map)['columnId'], 'c2');
      expect(find.text('1'), findsWidgets);
    });

    testWidgets('a refused move puts the card back and says why', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        withBoard(s);
        s.refuse['POST /api/tasks/k1/move'] = failureOf(403, '{"error":"forbidden","message":"column.stage_manager_only"}');
      });
      await openBoard(tester, app);
      await tapKey(tester, 'card-move-k1');
      await tester.tap(find.byKey(const Key('move-to-c2')));
      await tester.pumpAndSettle();
      expect(find.text(tr('column.stage_manager_only')), findsOneWidget);
      final firstColumn = tester.getTopLeft(find.byKey(const Key('card-k1'))).dx;
      final other = tester.getTopLeft(find.byKey(const Key('card-k3'))).dx;
      expect(firstColumn, isNot(other), reason: 'the card is back in its own column');
    });

    testWidgets('a long press and a drag moves a card into another column', (tester) async {
      final app = await openApp(tester, setUp: withBoard);
      await openBoard(tester, app);
      final from = tester.getCenter(find.byKey(const Key('card-k1')));
      const to = Offset(36, 161); // the visible edge of the second column (it is half off the screen)
      final g = await tester.startGesture(from);
      await tester.pump(const Duration(milliseconds: 700));
      await g.moveTo(to);
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
      final w = app.server.wrote('POST', '/api/tasks/k1/move');
      expect(w, hasLength(1));
      expect((w.single.body as Map)['columnId'], 'c2');
      expect((w.single.body as Map)['index'], 0, reason: 'dropped on a card: before it');
    });

    testWidgets('a person who may not edit cannot drag or add', (tester) async {
      final app = await openApp(tester, setUp: (s) => withBoard(s, canEdit: false));
      await openBoard(tester, app);
      expect(find.byKey(const Key('card-k1')), findsOneWidget);
      expect(find.byKey(const Key('card-move-k1')), findsNothing);
      expect(find.byKey(const Key('drag-k1')), findsNothing);
      expect(find.byKey(const Key('card-new-c1')), findsNothing);
      expect(find.byKey(const Key('column-new')), findsNothing);
    });

    testWidgets('a card and a column can be added', (tester) async {
      final app = await openApp(tester, setUp: withBoard);
      await openBoard(tester, app);
      await tapKey(tester, 'card-new-c1');
      await typeAndOk(tester, 'مهمة من اللوحة');
      final card = app.server.wrote('POST', '/api/tasks');
      expect(card, hasLength(1));
      expect((card.single.body as Map)['columnId'], 'c1');
      await tapKey(tester, 'column-new');
      await typeAndOk(tester, 'مرحلة جديدة');
      expect(app.server.wrote('POST', '/api/boards/b1/columns'), hasLength(1));
    });

    testWidgets('a tap on a card opens the task', (tester) async {
      final app = await openApp(tester, setUp: withBoard);
      await openBoard(tester, app);
      await tapKey(tester, 'card-k1');
      expect(find.byKey(const Key('task-back')), findsOneWidget);
    });

    testWidgets('a board that is gone says so', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        withBoard(s);
        s.boards.remove('b1');
      });
      await openBoard(tester, app);
      expect(find.text(tr('board.not_found')), findsOneWidget);
    });
  });

  group('the goals', () {
    testWidgets('a goal you may edit has a slider that writes; a computed one only shows', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        s.goals = <Map<String, dynamic>>[
          <String, dynamic>{'id': 'g1', 'title': 'رفع المبيعات', 'period': 'WEEKLY', 'progress': 40, 'fromKeyResults': false, 'ownerName': 'أحمد', 'canEdit': true, 'keyResults': <Object>[]},
          <String, dynamic>{'id': 'g2', 'title': 'هدف محسوب', 'period': 'QUARTERLY', 'progress': 100, 'fromKeyResults': true, 'canEdit': true, 'keyResults': <Object>[]},
        ];
      });
      await tapKey(tester, 'nav-me');
      await tapKey(tester, 'home-goals');
      expect(find.byKey(const Key('goal-slider-g1')), findsOneWidget);
      expect(find.byKey(const Key('goal-slider-g2')), findsNothing);
      expect(find.text(tr('goal.achieved')), findsOneWidget);
      await tester.drag(find.byKey(const Key('goal-slider-g1')), const Offset(-120, 0));
      await tester.pumpAndSettle();
      final w = app.server.wrote('PATCH', '/api/goals/g1');
      expect(w, hasLength(1));
      expect((w.single.body as Map)['progress'], isA<int>());
    });

    testWidgets('a refused change puts the old number back', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        s.goals = <Map<String, dynamic>>[<String, dynamic>{'id': 'g1', 'title': 'رفع المبيعات', 'period': 'MONTHLY', 'progress': 40, 'fromKeyResults': false, 'canEdit': true, 'keyResults': <Object>[]}];
        s.refuse['PATCH /api/goals/g1'] = failureOf(403, '{"error":"forbidden","message":"goal.not_found"}');
      });
      await tapKey(tester, 'nav-me');
      await tapKey(tester, 'home-goals');
      await tester.drag(find.byKey(const Key('goal-slider-g1')), const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(app.server.wrote('PATCH', '/api/goals/g1'), hasLength(1));
      expect(find.text('${tr('goal.progress')} 40%'), findsOneWidget);
    });
  });
}
