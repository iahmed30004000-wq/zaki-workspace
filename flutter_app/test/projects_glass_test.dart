import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/dates.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/projects/ui/board_screen.dart';
import 'package:zaki_workspace/src/projects/ui/project_screen.dart';
import 'package:zaki_workspace/src/projects/ui/projects_screen.dart';
import 'package:zaki_workspace/src/projects/ui/projects_widgets.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/glass_tabs.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart';
import 'package:zaki_workspace/src/theme/zk_theme.dart';
import 'package:zaki_workspace/src/work/ui/work_widgets.dart' show StateCapsule, priorityColor;

import 'support/back_arrow.dart';
import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/projects_fixtures.dart';
import 'support/work_fixtures.dart';

/// Step 7c: «المشاريع», one project and one board in glass (docs/flutter/REVIEW.md). Every test reads right to left, as the app does.

/// A moment [d] days from today at [hour]:[minute] on this phone's clock, as the site sends it.
String dayAt(int d, int hour, int minute) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + d, hour, minute).toUtc().toIso8601String();
}

/// The person opens the app, then «المزيد» › «المشاريع», as a person does.
Future<FakeProjectsServer> openProjects(WidgetTester tester, {required void Function(FakeProjectsServer s) setUp}) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  FakeWorkServer(api);
  final server = FakeProjectsServer(api);
  setUp(server);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('nav-me')));
  await tester.pumpAndSettle();
  // the «المزيد» list is lazy: the tile is scrolled into sight, then up from under the floating bar, as the other suites do
  await tester.scrollUntilVisible(find.byKey(const Key('home-projects')), 300);
  final dy = tester.getCenter(find.byKey(const Key('home-projects'))).dy;
  if (dy > 560) {
    await Scrollable.ensureVisible(tester.element(find.byKey(const Key('home-projects'))), alignment: 0.3);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const Key('home-projects')));
  await tester.pumpAndSettle();
  return server;
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

/// The colours of the theme the app is drawn in.
ZkColors colorsOf(WidgetTester tester) => themeOf(ProviderScope.containerOf(tester.element(find.byType(Scaffold).last)).read(themeKeyProvider)).colors;
ZkTheme themeNow(WidgetTester tester) => themeOf(ProviderScope.containerOf(tester.element(find.byType(Scaffold).last)).read(themeKeyProvider));

Rect rectOf(WidgetTester tester, String key) => tester.getRect(find.byKey(Key(key)));

/// Where the project page is scrolled to.
ScrollPosition bodyPosition(WidgetTester tester) => tester.state<ScrollableState>(find.descendant(of: find.byKey(const Key('project-body')), matching: find.byType(Scrollable)).first).position;

/// The capsule a key names: its words and the colour they are written in.
({String text, Color color}) capsule(WidgetTester tester, String key) {
  final w = tester.widget<StateCapsule>(find.byKey(Key(key)));
  return (text: w.text, color: w.color);
}

/// A sign that opens a page points the way the reading goes: Material's `chevron_right` turned by the right-to-left page («‹»).
void expectForwardChevron(WidgetTester tester, Finder row) {
  final icon = tester.widget<Icon>(find.descendant(of: row, matching: find.byType(Icon)).last);
  expect(icon.icon, Icons.chevron_right_rounded, reason: 'drawn «‹» in a right-to-left page: towards where the reader goes');
  expect(icon.icon!.matchTextDirection, isTrue);
  expect(Directionality.of(tester.element(row)), TextDirection.rtl);
}

void withProjects(FakeProjectsServer s, {bool canCreate = true}) {
  s.projects = projectsJson(
    canCreate: canCreate,
    inboxes: <Map<String, dynamic>>[projectRowJson('in1', 'صندوق المهام', tasks: 3)],
    projects: <Map<String, dynamic>>[
      projectRowJson('p1', 'مشروع المبيعات', tasks: 12, boards: 2, description: 'خطة البيع للربع الجاي.', createdAt: dayAt(-3, 9, 30), createdByName: 'سارة'),
      projectRowJson('p2', 'إطلاق المنتج', status: 'AT_RISK', createdAt: dayAt(-2, 11, 0)),
      projectRowJson('p3', 'تجديد المستودع', status: 'ON_HOLD', createdByName: 'ليلى'),
      projectRowJson('p4', 'حملة قديمة', status: 'COMPLETED'),
    ],
  );
  s.project['p1'] = projectJson('p1', 'مشروع المبيعات', description: 'خطة البيع للربع الجاي.', target: dayAt(10, 0, 0), boards: <Map<String, dynamic>>[
    for (var i = 1; i <= 14; i++) <String, dynamic>{'id': 'b$i', 'name': 'لوحة $i', 'tasks': i},
  ]);
  s.boards['b1'] = boardJson('b1', 'لوحة المبيعات', columns: <Map<String, dynamic>>[columnJson('c1', 'To Do'), columnJson('c2', 'Done', done: true, color: '#22c55e')], cards: <Map<String, dynamic>>[
    cardJson('k1', 'اتصل بالزبائن', 'c1', priority: 'URGENT', due: dayAt(0, 15, 0), comments: 3, stepsDone: 1, stepsTotal: 3, createdBy: 'سارة', createdText: '5 كانون الثاني 09:30', pinned: true),
    cardJson('k2', 'جهّز العرض', 'c1', priority: 'HIGH', due: dayAt(1, 12, 0), assignees: <String>['أحمد', 'ليلى'], createdText: '8 كانون الثاني 11:00'),
    cardJson('k3', 'راجع العقد', 'c1', due: dayAt(-3, 12, 0)),
    cardJson('k4', 'أرسل الفاتورة', 'c2', completed: true, priority: 'LOW', due: dayAt(-3, 12, 0)),
  ]);
}

void main() {
  group('«المشاريع» in glass', () {
    testWidgets('the head is the chat list\'s: the way back, the title with the space, the filter and the search in ONE glass pill — no bar', (tester) async {
      await openProjects(tester, setUp: withProjects);
      expect(find.descendant(of: find.byType(ProjectsScreen), matching: find.byType(AppBar)), findsNothing, reason: 'no bar: the head is glass');
      expect(tester.widget(find.byKey(const Key('projects-back'))), isA<GlassButton>());
      expectBackArrow(tester, 'projects-back');
      final title = tester.widget<Text>(find.byKey(const Key('projects-title')));
      expect(title.textSpan!.toPlainText(), '${tr('nav.projects')} · المبيعات', reason: 'the site\'s «المشاريع · <space>»');
      final pill = find.ancestor(of: find.byKey(const Key('projects-search-toggle')), matching: find.byType(GlassPill));
      expect(pill, findsOneWidget);
      expect(find.descendant(of: pill, matching: find.byKey(const Key('filter-button-projects'))), findsOneWidget, reason: 'the filter shares the pill');
      expect(rectOf(tester, 'projects-back').left, greaterThan(rectOf(tester, 'projects-title').left), reason: 'the way back at the right, where a reader starts');
      expect(rectOf(tester, 'projects-search-toggle').right, lessThan(rectOf(tester, 'projects-title').left + 1), reason: 'the pill at the end of the line');
    });

    testWidgets('the search opens as a glass field in the title\'s place, filters the rows, and its way out clears the words', (tester) async {
      await openProjects(tester, setUp: withProjects);
      await tapKey(tester, 'projects-search-toggle');
      expect(tester.widget(find.byKey(const Key('projects-search-pill'))), isA<Glass>(), reason: 'a field of glass');
      expect(find.byKey(const Key('projects-title')), findsNothing);
      await tester.enterText(find.byKey(const Key('filter-search-projects')), 'المستودع');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('project-p3')), findsOneWidget);
      expect(find.byKey(const Key('project-p1')), findsNothing);
      await tapKey(tester, 'projects-search-toggle');
      expect(find.byKey(const Key('projects-title')), findsOneWidget);
      expect(find.byKey(const Key('project-p1')), findsOneWidget, reason: 'the words went with the field');
    });

    testWidgets('while searching, the way back stays where it was, before the field, and still leaves', (tester) async {
      await openProjects(tester, setUp: withProjects);
      final back = rectOf(tester, 'projects-back');
      await tapKey(tester, 'projects-search-toggle');
      expect(find.byKey(const Key('projects-back')), findsOneWidget, reason: 'a page opened from «المزيد» keeps its way out while it is searched');
      expect(rectOf(tester, 'projects-back'), back, reason: 'in the same place');
      expect(rectOf(tester, 'projects-search-pill').right, lessThan(back.left), reason: 'the field after it, in the title\'s place');
      await tapKey(tester, 'projects-back');
      expect(find.byType(ProjectsScreen), findsNothing);
      expect(find.byKey(const Key('home-projects')), findsOneWidget, reason: 'back on «المزيد»');
    });

    testWidgets('every row opens a page and says so: «‹» at its end, where the reading goes — the projects and the pinned inbox', (tester) async {
      await openProjects(tester, setUp: withProjects);
      for (final id in <String>['in1', 'p1', 'p2', 'p3', 'p4']) {
        final row = find.byKey(Key('project-$id'));
        expect(find.descendant(of: row, matching: find.byType(RowChevron)), findsOneWidget, reason: id);
        expectForwardChevron(tester, row);
        final mark = tester.getRect(find.descendant(of: row, matching: find.byType(RowChevron)));
        expect(mark.right, lessThan(tester.getRect(row).left + 40), reason: '$id: at the end of the row, the left in Arabic');
      }
    });

    testWidgets('«مشروع جديد» is the round accent glass button at the bottom, at the end of the line; nobody else sees it', (tester) async {
      await openProjects(tester, setUp: withProjects);
      final button = tester.widget<GlassButton>(find.byKey(const Key('project-new')));
      expect(button.tone, GlassTone.accent);
      expect(button.size, 56);
      expect(button.icon, Icons.add_rounded);
      expect(find.byType(FloatingActionButton), findsNothing);
      final r = rectOf(tester, 'project-new');
      expect(r.left, lessThan(40), reason: 'the end of an Arabic line is the left');
      expect(r.bottom, greaterThan(800 - 90), reason: 'at the bottom of the screen');
      expect(rectOf(tester, 'projects-list').bottom, greaterThanOrEqualTo(r.bottom - 1), reason: 'the list runs under it');
    });

    testWidgets('nobody who may not create sees «مشروع جديد»', (tester) async {
      await openProjects(tester, setUp: (s) => withProjects(s, canCreate: false));
      expect(find.byKey(const Key('project-new')), findsNothing);
    });

    testWidgets('each project row is the site\'s card: a quiet mark, its state in the site\'s colour, what it is about, its numbers, who made it when', (tester) async {
      await openProjects(tester, setUp: withProjects);
      final c = colorsOf(tester);
      final row = find.byKey(const Key('project-p1'));
      final mark = tester.widget<RowMark>(find.descendant(of: row, matching: find.byType(RowMark)));
      expect((mark.icon, mark.color), (Icons.folder_rounded, c.fgMuted), reason: 'grey, as every row\'s mark: the accent is for the button, the links and the selection (D1)');
      expect(capsule(tester, 'project-state-p1'), (text: tr('enum.ProjectStatus.ACTIVE'), color: c.accent));
      expect(capsule(tester, 'project-state-p2'), (text: tr('enum.ProjectStatus.AT_RISK'), color: c.danger));
      expect(capsule(tester, 'project-state-p3'), (text: tr('enum.ProjectStatus.ON_HOLD'), color: c.warn));
      expect(capsule(tester, 'project-state-p4'), (text: tr('enum.ProjectStatus.COMPLETED'), color: c.ok));
      expect(tester.widget<Text>(find.byKey(const Key('project-about-p1'))).data, 'خطة البيع للربع الجاي.');
      expect(find.descendant(of: row, matching: find.text(tr('proj.cardLine', <String, Object?>{'tasks': 12, 'boards': 2}))), findsOneWidget);
      // who made it and when, as the site says it: «أنشأها سارة · 11 كانون الأول 09:30»
      expect(tester.widget<Text>(find.byKey(const Key('project-created-p1'))).data, tr('task.created_line', <String, Object?>{'name': 'سارة', 'when': fmtStamp(dayAt(-3, 9, 30))}));
      expect(tester.widget<Text>(find.byKey(const Key('project-created-p2'))).data, tr('task.created_at', <String, Object?>{'when': fmtStamp(dayAt(-2, 11, 0))}), reason: 'no name: when alone');
      expect(tester.widget<Text>(find.byKey(const Key('project-created-p3'))).data, '${tr('mytasks.panel.creator')} ليلى', reason: 'no time: the name alone');
      expect(find.byKey(const Key('project-created-p4')), findsNothing, reason: 'an older site sends neither: no empty line');
      expect(find.byKey(const Key('project-about-p2')), findsNothing);
    });

    testWidgets('the space\'s inbox is pinned on top with its tray, what it is for, «مثبّت» and its count', (tester) async {
      await openProjects(tester, setUp: withProjects);
      final c = colorsOf(tester);
      final inbox = find.byKey(const Key('project-in1'));
      expect(rectOf(tester, 'project-in1').top, lessThan(rectOf(tester, 'project-p1').top));
      expect(find.descendant(of: inbox, matching: find.text(tr('work.inbox.name'))), findsOneWidget);
      expect(find.descendant(of: inbox, matching: find.text(tr('work.inbox.hint'))), findsOneWidget);
      expect(find.descendant(of: inbox, matching: find.text(tr('work.inbox.line', <String, Object?>{'tasks': 3}))), findsOneWidget);
      expect(capsule(tester, 'inbox-pinned-in1'), (text: tr('work.inbox.pinned'), color: c.accent));
      expect(tester.widget<Icon>(find.descendant(of: inbox, matching: find.byIcon(Icons.inbox_rounded))).color, c.accent);
    });
  });

  group('one project in glass', () {
    testWidgets('the head is glass with no bar: the way back, ONE pill with the name and its space', (tester) async {
      await openProjects(tester, setUp: withProjects);
      await tapKey(tester, 'project-p1');
      expect(find.descendant(of: find.byType(ProjectScreen), matching: find.byType(AppBar)), findsNothing, reason: 'no bar: the head is glass');
      final identity = find.byKey(const Key('project-identity'));
      expect(tester.widget(identity), isA<Glass>());
      expect(find.descendant(of: identity, matching: find.text('مشروع المبيعات')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('project-space'))).data, 'المبيعات');
      expect(tester.widget(find.byKey(const Key('project-back'))), isA<GlassButton>());
      expectBackArrow(tester, 'project-back');
    });

    testWidgets('its state and day are capsules, what it is about is written out, and its progress is a bar in the ok colour', (tester) async {
      await openProjects(tester, setUp: withProjects);
      await tapKey(tester, 'project-p1');
      final c = colorsOf(tester);
      expect(capsule(tester, 'project-status'), (text: tr('enum.ProjectStatus.ACTIVE'), color: c.accent));
      expect(capsule(tester, 'project-due').text, tr('proj.dueLine', <String, Object?>{'date': dayWords(dayAt(10, 0, 0))}));
      expect(tester.widget<Text>(find.byKey(const Key('project-about'))).data, 'خطة البيع للربع الجاي.');
      final bar = tester.widget<LinearProgressIndicator>(find.byKey(const Key('project-bar')));
      expect(bar.value, 0.25);
      expect(bar.color, c.ok);
      expect(bar.backgroundColor, c.surface2);
      expect(tester.widget<Text>(find.byKey(const Key('project-progress'))).data, tr('proj.progressLine', <String, Object?>{'open': 3, 'done': 1, 'pct': 25}));
    });

    testWidgets('the tabs are one glass strip, the boards tab with its count; each board a row with its mark and «‹»; «لوحة جديدة» the last row', (tester) async {
      await openProjects(tester, setUp: withProjects);
      await tapKey(tester, 'project-p1');
      final c = colorsOf(tester);
      expect(find.ancestor(of: find.byKey(const Key('project-tab-boards')), matching: find.byType(GlassTabStrip)), findsOneWidget);
      final boards = tester.widget<GlassTab>(find.byKey(const Key('project-tab-boards')));
      expect(boards.selected, isTrue);
      expect(boards.count, 14);
      expect(tester.widget<GlassTab>(find.byKey(const Key('project-tab-timeline'))).selected, isFalse);
      final row = find.byKey(const Key('board-b1'));
      final mark = tester.widget<RowMark>(find.descendant(of: row, matching: find.byType(RowMark)));
      expect((mark.icon, mark.color), (Icons.view_kanban_rounded, c.fgMuted));
      expectForwardChevron(tester, row);
      await tester.scrollUntilVisible(find.byKey(const Key('board-new')), 300, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(tester.widget(find.byKey(const Key('board-new'))), isA<AddRow>());
      expect(find.byType(OutlinedButton), findsNothing, reason: 'a row of the list, not a button of its own');
      expect(rectOf(tester, 'board-new').top, greaterThan(rectOf(tester, 'board-b14').top));
    });

    testWidgets('a project opened before it arrives lands below the head on its very first frame, never under it for a frame', (tester) async {
      final server = await openProjects(tester, setUp: withProjects);
      final arrival = Completer<void>();
      server.holdProject = arrival;
      await tester.tap(find.byKey(const Key('project-p1')));
      // the loading note turns until the project arrives: no waiting for it to settle
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const Key('project-status')), findsNothing, reason: 'still on its way');
      arrival.complete();
      var frames = 0;
      while (find.byKey(const Key('project-status')).evaluate().isEmpty && frames < 10) {
        await tester.pump();
        frames++;
      }
      expect(find.byKey(const Key('project-status')), findsOneWidget);
      // the frame that first draws the project: the head was measured while it was on its way, so its room is already kept
      expect(rectOf(tester, 'project-status').top, greaterThanOrEqualTo(rectOf(tester, 'project-identity').bottom), reason: 'nothing is drawn under the glass, not even for one frame');
      await tester.pumpAndSettle();
    });

    testWidgets('the head floats at the top while the boards run under it, even pulled past the end; a board brought into sight stops below it', (tester) async {
      await openProjects(tester, setUp: withProjects);
      await tapKey(tester, 'project-p1');
      final head = rectOf(tester, 'project-identity');
      await tester.drag(find.byKey(const Key('project-body')), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(rectOf(tester, 'project-identity'), head, reason: 'it stays while the page runs');
      // a board that ran under the glass is brought back into sight below it, not behind it
      final pos = bodyPosition(tester);
      pos.jumpTo(0);
      await tester.pumpAndSettle();
      pos.jumpTo(rectOf(tester, 'board-b2').top - (head.top + 10));
      await tester.pumpAndSettle();
      expect(rectOf(tester, 'board-b2').top, lessThan(head.bottom), reason: 'under the glass now');
      await tester.ensureVisible(find.byKey(const Key('board-b2')));
      await tester.pumpAndSettle();
      expect(rectOf(tester, 'board-b2').top, greaterThanOrEqualTo(head.bottom - 0.5), reason: 'never behind the glass');
      // pulled past the end, the page stretches and its head stays where it is
      await tester.fling(find.byKey(const Key('project-body')), const Offset(0, -3000), 3000);
      await tester.pumpAndSettle();
      final pull = await tester.startGesture(tester.getCenter(find.byKey(const Key('project-body'))));
      await pull.moveBy(const Offset(0, -150));
      await tester.pump();
      await pull.moveBy(const Offset(0, -150));
      await tester.pump();
      expect(rectOf(tester, 'project-identity'), head, reason: 'the stretch moves the page, never its head');
      await pull.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a timeline with only tasks without a day says it is empty, and lists those tasks under it, as the site', (tester) async {
      await openProjects(tester, setUp: (s) {
        withProjects(s);
        s.timeline = <String, dynamic>{
          'tasks': <Object>[],
          'milestones': <Object>[],
          'undated': <Object>[<String, dynamic>{'id': 'u1', 'title': 'مهمة بلا موعد'}],
        };
      });
      await tapKey(tester, 'project-p1');
      await tapKey(tester, 'project-tab-timeline');
      expect(find.text(tr('timeline.empty')), findsOneWidget, reason: 'nothing dated: the site\'s empty note');
      expect(find.text(tr('timeline.undated')), findsOneWidget);
      expect(find.byKey(const Key('undated-u1')), findsOneWidget, reason: 'the tasks without a day are not hidden');
      expect(rectOf(tester, 'timeline-empty').bottom, lessThanOrEqualTo(rectOf(tester, 'undated-u1').top), reason: 'the note first, the list under it');
    });

    testWidgets('with letters twice as large on a narrow phone, the timeline\'s note grows with its words instead of spilling', (tester) async {
      await openProjects(tester, setUp: (s) {
        withProjects(s);
        s.timeline = <String, dynamic>{
          'tasks': <Object>[],
          'milestones': <Object>[],
          'undated': <Object>[<String, dynamic>{'id': 'u1', 'title': 'مهمة بلا موعد'}],
        };
      });
      await tapKey(tester, 'project-p1');
      await tapKey(tester, 'project-tab-timeline');
      // a phone 320 wide with the letters at 2: the note's words take more lines than a fixed 120 holds (the independent review's last look)
      tester.view.physicalSize = const Size(640, 1600);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'nothing spills');
      final note = find.byKey(const Key('timeline-empty'));
      final words = find.descendant(of: note, matching: find.text(tr('timeline.empty')));
      expect(tester.getRect(words).bottom, lessThanOrEqualTo(tester.getRect(note).bottom), reason: 'the words inside their note');
    });

    testWidgets('a late milestone says so in a danger capsule; «معلم جديد» is the last row', (tester) async {
      await openProjects(tester, setUp: (s) {
        withProjects(s);
        s.milestones = <Map<String, dynamic>>[
          <String, dynamic>{'id': 'm1', 'name': 'الإطلاق', 'status': 'OPEN', 'targetDate': dayAt(-2, 0, 0), 'overdue': true, 'openTasks': 2},
        ];
      });
      await tapKey(tester, 'project-p1');
      await tapKey(tester, 'project-tab-milestones');
      final c = colorsOf(tester);
      expect(capsule(tester, 'milestone-late-m1'), (text: tr('milestones.overdue'), color: c.danger));
      expect(tester.widget(find.byKey(const Key('milestone-new'))), isA<AddRow>());
    });
  });

  group('one board in glass', () {
    Future<void> openBoard(WidgetTester tester) async {
      await openProjects(tester, setUp: withProjects);
      await tapKey(tester, 'project-p1');
      await tapKey(tester, 'board-b1');
    }

    testWidgets('the head is glass: the way back, ONE pill with the board and its project, «إضافة عمود» in round glass', (tester) async {
      await openBoard(tester);
      expect(find.descendant(of: find.byType(BoardScreen), matching: find.byType(AppBar)), findsNothing, reason: 'no bar: the head is glass');
      final identity = find.byKey(const Key('board-identity'));
      expect(tester.widget(identity), isA<Glass>());
      expect(find.descendant(of: identity, matching: find.text('لوحة المبيعات')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('board-project'))).data, 'مشروع المبيعات');
      expect(tester.widget(find.byKey(const Key('board-back'))), isA<GlassButton>());
      expectBackArrow(tester, 'board-back');
      final add = tester.widget<GlassButton>(find.byKey(const Key('column-new')));
      expect(add.label, tr('board.addColumn'));
      expect(rectOf(tester, 'column-new').right, lessThan(rectOf(tester, 'board-identity').left + 1), reason: 'after the pill: at the end of the line');
    });

    testWidgets('a lane is a rounded surface-2 lane with its count; a card is a raised surface-1 card with the theme\'s one soft shadow', (tester) async {
      await openBoard(tester);
      final theme = themeNow(tester);
      final c = theme.colors;
      final lane = tester.widget<Container>(find.descendant(of: find.byKey(const Key('column-c1')), matching: find.byType(Container)).first);
      final look = lane.decoration! as BoxDecoration;
      expect(look.color, c.surface2);
      expect(look.borderRadius, BorderRadius.circular(18));
      final count = tester.widget<CountBadge>(find.byKey(const Key('column-count-c1')));
      expect(count.count, 3);
      final card = find.byKey(const Key('card-k1'));
      final material = tester.widget<Material>(find.ancestor(of: card, matching: find.byType(Material)).first);
      expect(material.color, c.surface1);
      final raised = tester.widget<DecoratedBox>(find.ancestor(of: card, matching: find.byType(DecoratedBox)).first);
      final shadow = (raised.decoration as BoxDecoration).boxShadow!;
      expect(shadow, hasLength(theme.cardShadow.length));
      expect(shadow.first.color, theme.cardShadow.first.color);
    });

    testWidgets('a card held over a lane rings that lane in the accent, as the site\'s, and the ring goes when it is let go', (tester) async {
      await openBoard(tester);
      final c = colorsOf(tester);
      Color ring(String id) => ((tester.widget<Container>(find.descendant(of: find.byKey(Key('column-$id')), matching: find.byType(Container)).first).decoration! as BoxDecoration).border! as Border).top.color;
      expect(ring('c2'), c.surface2, reason: 'no ring while nothing is held over it');
      final lane = tester.getRect(find.byKey(const Key('column-c2')));
      final over = Offset(math.max(lane.left, 0) + 16, lane.bottom - 60); // the visible edge of the second lane, under its cards
      final hold = await tester.startGesture(tester.getCenter(find.byKey(const Key('card-k1'))));
      await tester.pump(const Duration(milliseconds: 700));
      await hold.moveTo(over);
      await tester.pump();
      expect(ring('c2'), c.accent.withValues(alpha: 0.6));
      expect(ring('c1'), c.surface2, reason: 'only the lane under the card');
      await hold.up();
      await tester.pumpAndSettle();
      expect(ring('c2'), c.surface2);
    });

    testWidgets('a lane\'s name takes the room it has: a long name and «قيد التنفيذ» in large letters are written out, not cut', (tester) async {
      Future<void> lanes(WidgetTester tester) async {
        await openProjects(tester, setUp: (s) {
          withProjects(s);
          s.boards['b1'] = boardJson('b1', 'لوحة المبيعات', columns: <Map<String, dynamic>>[columnJson('c1', 'In Progress'), columnJson('c2', 'بانتظار موافقة')], cards: <Map<String, dynamic>>[cardJson('k1', 'اتصل بالزبائن', 'c1')]);
        });
        await tapKey(tester, 'project-p1');
        await tapKey(tester, 'board-b1');
      }

      bool cut(WidgetTester tester, String id) => tester.renderObject<RenderParagraph>(find.descendant(of: find.byKey(Key('column-name-$id')), matching: find.byType(RichText))).didExceedMaxLines;
      await lanes(tester);
      expect(tester.widget<Text>(find.byKey(const Key('column-name-c1'))).data, tr('column.in_progress'));
      expect(cut(tester, 'c1'), isFalse);
      await tester.drag(find.byKey(const Key('board-columns')), const Offset(400, 0));
      await tester.pumpAndSettle();
      expect(cut(tester, 'c2'), isFalse, reason: 'a long name of its own: on two lines, whole');
      final name = tester.getRect(find.byKey(const Key('column-name-c2')));
      final lane = tester.getRect(find.byKey(const Key('column-c2')));
      expect(name.width, greaterThan(lane.width / 2), reason: 'more than half the lane: the free room is the name\'s, not shared with an empty gap');
    });

    testWidgets('in large letters «قيد التنفيذ» is still written out', (tester) async {
      await openProjects(tester, setUp: (s) {
        withProjects(s);
        s.boards['b1'] = boardJson('b1', 'لوحة المبيعات', columns: <Map<String, dynamic>>[columnJson('c1', 'In Progress')], cards: <Map<String, dynamic>>[cardJson('k1', 'اتصل بالزبائن', 'c1')]);
      });
      await tapKey(tester, 'project-p1');
      await tapKey(tester, 'board-b1');
      // the letters grow on the board itself (the bar of the four places is under the board, not on the way)
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      final p = tester.renderObject<RenderParagraph>(find.descendant(of: find.byKey(const Key('column-name-c1')), matching: find.byType(RichText)));
      expect(p.didExceedMaxLines, isFalse);
    });

    testWidgets('a lane\'s count is the site\'s accent capsule, seen on the lane; its «+» is quiet, as the site\'s', (tester) async {
      await openBoard(tester);
      final c = colorsOf(tester);
      final badge = tester.widget<CountBadge>(find.byKey(const Key('column-count-c1')));
      expect(badge.muted, isFalse, reason: 'the site\'s `CountBadge tone="accent"`');
      final fill = (tester.widget<Container>(find.descendant(of: find.byKey(const Key('column-count-c1')), matching: find.byType(Container)).first).decoration! as BoxDecoration).color;
      expect(fill, c.accent);
      expect(fill, isNot(c.surface2), reason: 'a capsule that differs from its lane');
      final plus = tester.widget<Icon>(find.descendant(of: find.byKey(const Key('card-new-c1')), matching: find.byType(Icon)));
      expect(plus.color, c.fgMuted, reason: 'the site\'s `text-muted`: one accent (D1)');
    });

    testWidgets('the «⋯» that moves a card without dragging is a finger\'s size', (tester) async {
      await openBoard(tester);
      final size = tester.getSize(find.byKey(const Key('card-move-k1')));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      await tester.tap(find.byKey(const Key('card-move-k1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('move-to-c2')), findsOneWidget, reason: 'it still opens the move menu');
    });

    testWidgets('a card shows three labels at most, as the site\'s card', (tester) async {
      await openProjects(tester, setUp: (s) {
        withProjects(s);
        s.boards['b1'] = boardJson('b1', 'لوحة المبيعات', columns: <Map<String, dynamic>>[columnJson('c1', 'To Do')], cards: <Map<String, dynamic>>[
          cardJson('k1', 'اتصل بالزبائن', 'c1', labels: <Map<String, dynamic>>[
            for (final n in <String>['عاجل', 'زبون', 'عرض', 'رابعة']) <String, dynamic>{'id': n, 'name': n, 'color': '#3b82f6'},
          ]),
        ]);
      });
      await tapKey(tester, 'project-p1');
      await tapKey(tester, 'board-b1');
      final card = find.byKey(const Key('card-k1'));
      for (final n in <String>['عاجل', 'زبون', 'عرض']) {
        expect(find.descendant(of: card, matching: find.text(n)), findsOneWidget, reason: n);
      }
      expect(find.descendant(of: card, matching: find.text('رابعة')), findsNothing, reason: 'the fourth is not drawn, as on the site');
    });

    testWidgets('a card says what the site\'s card says: its key, its priority, who, its day in the day\'s colour, comments, steps, who made it when', (tester) async {
      await openBoard(tester);
      final c = colorsOf(tester);
      final key = tester.widget<Text>(find.byKey(const Key('card-key-k1')));
      expect((key.data, key.textDirection), ('T-k1', TextDirection.ltr));
      final dot = tester.widget<Container>(find.byKey(const Key('card-priority-k1')));
      expect((dot.decoration! as BoxDecoration).color, priorityColor(c, 'URGENT'));
      Color dayColour(String id) => tester.widget<Text>(find.descendant(of: find.byKey(Key('card-due-$id')), matching: find.byType(Text))).style!.color!;
      expect(find.descendant(of: find.byKey(const Key('card-due-k1')), matching: find.text(tr('time.today'))), findsOneWidget);
      expect(dayColour('k1'), c.warn, reason: 'due today: the site\'s warn');
      expect(dayColour('k2'), c.fgMuted, reason: 'tomorrow: quiet');
      expect(dayColour('k3'), c.danger, reason: 'late: danger');
      expect(find.byKey(const Key('card-due-k4')), findsNothing, reason: 'a done card has no day to keep');
      expect(find.descendant(of: find.byKey(const Key('card-comments-k1')), matching: find.text('3')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('card-steps-k1')), matching: find.text('1/3')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('card-k2')), matching: find.text('أحمد · ليلى')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('card-created-k1'))).data, tr('task.created_line', <String, Object?>{'name': 'سارة', 'when': '5 كانون الثاني 09:30'}));
      expect(tester.widget<Text>(find.byKey(const Key('card-created-k2'))).data, tr('task.created_at', <String, Object?>{'when': '8 كانون الثاني 11:00'}));
      expect(find.byKey(const Key('card-created-k3')), findsNothing, reason: 'an older site: no empty line');
      expect(find.descendant(of: find.byKey(const Key('card-k1')), matching: find.byIcon(Icons.push_pin_rounded)), findsOneWidget);
    });
  });

  group('the colours keep their contrast', () {
    test('in every theme: a state on its capsule, a mark on its circle, a card\'s words and its priority dot, «لوحة جديدة»', () {
      double lum(Color x) => luminanceOf(x.r, x.g, x.b);
      double contrast(Color a, Color b) => contrastOf(lum(a), lum(b));
      for (final t in zkThemes) {
        final c = t.colors;
        for (final s in const <String>['PLANNING', 'ACTIVE', 'AT_RISK', 'ON_HOLD', 'COMPLETED', 'ARCHIVED']) {
          expect(contrast(statusColor(c, s), c.surface2), greaterThanOrEqualTo(4.5), reason: '${t.key}: the state $s on its capsule');
        }
        expect(contrast(c.fgMuted, c.surface2), greaterThanOrEqualTo(3), reason: '${t.key}: a row\'s quiet mark');
        expect(contrast(c.accent, c.surface2), greaterThanOrEqualTo(3), reason: '${t.key}: the inbox\'s mark');
        expect(contrast(c.fg, c.surface1), greaterThanOrEqualTo(4.5), reason: '${t.key}: a card\'s title');
        expect(contrast(c.fgMuted, c.surface1), greaterThanOrEqualTo(4.5), reason: '${t.key}: a card\'s facts');
        expect(contrast(c.danger, c.surface1), greaterThanOrEqualTo(4.5), reason: '${t.key}: a late day');
        expect(contrast(c.warn, c.surface1), greaterThanOrEqualTo(4.5), reason: '${t.key}: today');
        for (final p in const <String>['URGENT', 'HIGH', 'NORMAL']) {
          expect(contrast(priorityColor(c, p), c.surface1), greaterThanOrEqualTo(3), reason: '${t.key}: the priority dot $p');
        }
        expect(contrast(c.fg, c.surface2), greaterThanOrEqualTo(4.5), reason: '${t.key}: a lane\'s name');
        expect(contrast(c.fgMuted, c.surface2), greaterThanOrEqualTo(4.5), reason: '${t.key}: a lane\'s «+»');
        expect(contrast(c.accent, c.surface), greaterThanOrEqualTo(4.5), reason: '${t.key}: «لوحة جديدة»');
      }
    });
  });
}
