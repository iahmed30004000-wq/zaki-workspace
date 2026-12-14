import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/chat/ui/avatar.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart';
import 'package:zaki_workspace/src/theme/zk_theme.dart';
import 'package:zaki_workspace/src/work/ui/task_screen.dart';
import 'package:zaki_workspace/src/work/ui/work_widgets.dart' show priorityColor;

import 'support/back_arrow.dart';
import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/work_fixtures.dart';

/// Step 7b: ONE task in glass (docs/flutter/REVIEW.md). Every test reads right to left, as the app does.

String inDays(int d) => DateTime.now().add(Duration(days: d)).toIso8601String();

/// [d] days ago at [hour]:[minute] on this phone's clock, and the words the page writes for it («11 كانون الأول 10:00»: the year only when it is not this one).
({String iso, String words}) daysAgo(int d, int hour, int minute) {
  final now = DateTime.now();
  final t = DateTime(now.year, now.month, now.day - d, hour, minute);
  final day = '${t.day} ${tr('format.month.${t.month - 1}')}${t.year == now.year ? '' : ' ${t.year}'}';
  return (iso: t.toUtc().toIso8601String(), words: '$day ${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}');
}

/// Comments from سارة, the newest first, as the site sends them: enough of them to make the page long.
List<Map<String, dynamic>> comments(int n) => <Map<String, dynamic>>[
      for (var i = n; i >= 1; i--) <String, dynamic>{'id': 'old$i', 'author': 'سارة', 'authorId': 'u2', 'body': 'تعليق رقم $i', 'createdAt': daysAgo(10 + n - i, 9, 0).iso},
    ];

/// Opens one task from «مهامي», as a person does. [clock] is the height of the phone's clock strip.
Future<FakeWorkServer> openTask(WidgetTester tester, {Map<String, dynamic>? sheet, double clock = 0}) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  chat.messages['dm1'] = <Map<String, dynamic>>[msg('m1', body: 'صباح الخير', at: '2026-12-12T07:00:00.000Z')];
  chat.header('dm1');
  final work = FakeWorkServer(api);
  work.myWork['today'] = myWorkJson('today', <Map<String, dynamic>>[workRow('t1', 'جهّز العرض')]);
  work.sheets['t1'] = sheet ?? sheetJson('t1');
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  if (clock > 0) {
    tester.view.padding = FakeViewPadding(top: clock * 2);
    tester.view.viewPadding = FakeViewPadding(top: clock * 2);
  }
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('nav-tasks')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey<String>('mywork-t1')));
  await tester.pumpAndSettle();
  return work;
}

/// The colours of the theme the page is drawn in.
ZkColors colorsOf(WidgetTester tester) => themeOf(ProviderScope.containerOf(tester.element(find.byType(TaskScreen))).read(themeKeyProvider)).colors;

Rect rectOf(WidgetTester tester, String key) => tester.getRect(find.byKey(Key(key)));

void main() {
  group('one task in glass', () {
    testWidgets('the head is glass with no bar: the way back at the right, ONE pill with the key and its board, «ذكّرني»', (tester) async {
      await openTask(tester);
      expect(find.byType(AppBar), findsNothing);
      final identity = find.byKey(const Key('task-identity'));
      expect(tester.widget(identity), isA<Glass>());
      expect(find.descendant(of: identity, matching: find.text('ZK-7')), findsOneWidget);
      expect(find.text('ZK-7'), findsOneWidget, reason: 'the key once, in the head');
      expect(find.descendant(of: identity, matching: find.text(tr('task.inBoard', <String, Object?>{'name': 'اللوحة'}))), findsOneWidget);
      expect(tester.widget(find.byKey(const Key('task-back'))), isA<GlassButton>());
      expect(tester.widget(find.byKey(const Key('task-remind'))), isA<GlassButton>());
      expectBackArrow(tester, 'task-back');
      expect(rectOf(tester, 'task-back').left, greaterThan(rectOf(tester, 'task-identity').left), reason: 'the way back at the right, where a reader starts');
      expect(rectOf(tester, 'task-remind').right, lessThan(rectOf(tester, 'task-identity').right));
    });

    testWidgets('the head stays at the top while the page runs under it, and a part brought into sight stops below it, never behind it', (tester) async {
      await openTask(tester, sheet: sheetJson('t1', comments: comments(12)));
      final head = rectOf(tester, 'task-identity');
      final title = rectOf(tester, 'task-title');
      expect(title.top, greaterThanOrEqualTo(head.bottom), reason: 'the page starts under the head');

      await tester.drag(find.byKey(const Key('task-body')), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(rectOf(tester, 'task-identity'), head, reason: 'the head stays where it was');
      expect(rectOf(tester, 'task-title').top, lessThan(title.top - 300), reason: 'the page ran under it');

      await tester.ensureVisible(find.byKey(const Key('task-description')));
      await tester.pumpAndSettle();
      expect(rectOf(tester, 'task-description').top, greaterThanOrEqualTo(head.bottom), reason: 'below the glass, where it can be read and tapped');
      expect(rectOf(tester, 'task-identity'), head);
    });

    testWidgets('the page starts under the phone\'s clock: nothing runs behind the clock, only behind the glass', (tester) async {
      await openTask(tester, clock: 24);
      expect(rectOf(tester, 'task-body').top, 24, reason: 'the scrolling page is cut at the clock');
      expect(rectOf(tester, 'task-identity').top, greaterThanOrEqualTo(24));
    });

    testWidgets('under the title: who made it and when, as the site says it; with no time only who', (tester) async {
      final made = daysAgo(40, 9, 30);
      await openTask(tester, sheet: sheetJson('t1', createdAt: made.iso));
      expect(find.text(tr('task.created_line', <String, Object?>{'name': 'سارة', 'when': made.words})), findsOneWidget);
    });

    testWidgets('an older site that sends no time: the line says only who made it', (tester) async {
      await openTask(tester);
      expect(find.text('${tr('mytasks.panel.creator')} سارة'), findsOneWidget);
    });

    testWidgets('the status, the priority and the day are words of their colour on solid capsules, never on glass', (tester) async {
      await openTask(tester, sheet: sheetJson('t1', priority: 'URGENT', due: inDays(-3)));
      final c = colorsOf(tester);
      Color ink(String key) => tester.widget<Text>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(Text))).style!.color!;
      BoxDecoration box(String key) => tester.widget<DecoratedBox>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(DecoratedBox)).first).decoration as BoxDecoration;
      expect(ink('task-pill-status'), c.info);
      expect(ink('task-pill-priority'), c.danger);
      expect(ink('task-pill-due'), c.danger, reason: 'three days late');
      for (final k in <String>['task-pill-status', 'task-pill-priority', 'task-pill-due']) {
        expect(box(k).color, c.surface2, reason: '$k: solid, never glass');
        expect(find.descendant(of: find.byKey(Key(k)), matching: find.byType(Glass)), findsNothing, reason: k);
      }
    });

    testWidgets('a done task: the status says it in the colour of done, and its day is no longer late', (tester) async {
      await openTask(tester, sheet: sheetJson('t1', done: true, due: inDays(-3)));
      final c = colorsOf(tester);
      Color ink(String key) => tester.widget<Text>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(Text))).style!.color!;
      expect(ink('task-pill-status'), c.ok);
      expect(ink('task-pill-due'), c.fgMuted);
    });

    testWidgets('done is the round button across the page: the accent and the tick while open, quiet with the way back once done', (tester) async {
      await openTask(tester);
      final c = colorsOf(tester);
      final done = find.byKey(const Key('task-done'));
      Color fill() => tester.widget<ButtonStyleButton>(done).style!.backgroundColor!.resolve(<WidgetState>{})!;
      expect(tester.getSize(done).height, 46);
      expect(tester.getSize(done).width, greaterThan(340));
      expect(find.descendant(of: done, matching: find.byIcon(Icons.check_circle_rounded)), findsOneWidget);
      expect(fill(), c.accent);

      await tester.tap(done);
      await tester.pumpAndSettle();
      expect(find.descendant(of: done, matching: find.text(tr('task.reopen'))), findsOneWidget);
      expect(find.descendant(of: done, matching: find.byIcon(Icons.replay_rounded)), findsOneWidget);
      expect(fill(), c.surface2);
    });

    testWidgets('the facts are a list with their icons, and the people with their pictures', (tester) async {
      await openTask(tester, sheet: sheetJson('t1', assignees: <String>['u1', 'u3']));
      for (final (key, icon) in <(String, IconData)>[
        ('task-status', Icons.view_column_rounded),
        ('task-priority', Icons.flag_rounded),
        ('task-due', Icons.event_rounded),
        ('task-people', Icons.person_rounded),
      ]) {
        expect(find.descendant(of: find.byKey(Key(key)), matching: find.byIcon(icon)), findsOneWidget, reason: key);
      }
      expect(find.descendant(of: find.byKey(const Key('task-people')), matching: find.byType(ZkAvatar)), findsNWidgets(2));
      expect(find.descendant(of: find.byKey(const Key('task-people')), matching: find.text('أحمد · ليلى')), findsOneWidget);
    });

    testWidgets('the steps say how far they are: a bar of the accent and «1 من 2», round ticks, a row to add one', (tester) async {
      await openTask(tester);
      final c = colorsOf(tester);
      await tester.dragUntilVisible(find.byKey(const Key('step-field')), find.byKey(const Key('task-body')), const Offset(0, -200));
      final bar = tester.widget<LinearProgressIndicator>(find.byKey(const Key('steps-progress')));
      expect(bar.value, 0.5);
      expect(bar.color, c.accent);
      expect(find.text(tr('steps.progress', <String, Object?>{'done': 1, 'total': 2})), findsOneWidget);
      expect(tester.widget<Checkbox>(find.byKey(const Key('step-tick-st1'))).shape, isA<CircleBorder>());
      expect(rectOf(tester, 'step-add').right, greaterThan(rectOf(tester, 'step-field').right), reason: '«+» where the ticks stand, at the right');
      final field = tester.widget<TextField>(find.byKey(const Key('step-field')));
      expect(field.decoration!.border, InputBorder.none, reason: 'a row of the list, never a second box like the comment one');
    });

    testWidgets('a comment is a bubble beside its author\'s picture, with the day it was written: an old one is never «متأخرة»', (tester) async {
      final written = daysAgo(3, 10, 0);
      await openTask(tester, sheet: sheetJson('t1', comments: <Map<String, dynamic>>[
        <String, dynamic>{'id': 'cm9', 'author': 'سارة', 'authorId': 'u2', 'body': 'تعليق سارة', 'createdAt': written.iso},
      ]));
      final c = colorsOf(tester);
      await tester.dragUntilVisible(find.byKey(const Key('comment-cm9')), find.byKey(const Key('task-body')), const Offset(0, -300));
      final comment = find.byKey(const Key('comment-cm9'));
      expect(find.descendant(of: comment, matching: find.byType(ZkAvatar)), findsOneWidget);
      final bubble = tester.widget<DecoratedBox>(find.byKey(const Key('comment-bubble-cm9')));
      expect((bubble.decoration as BoxDecoration).color, c.bubbleIn);
      expect(find.descendant(of: comment, matching: find.text(written.words)), findsOneWidget);
      expect(find.descendant(of: comment, matching: find.textContaining(tr('mytasks.due.overdue'))), findsNothing, reason: 'a comment is never late');
      expect(find.descendant(of: comment, matching: find.textContaining(tr('time.yesterday'))), findsNothing);
    });

    testWidgets('the comment box is glass at the bottom and rides on the keyboard; what is written is brought into sight, between the head and the box', (tester) async {
      final work = await openTask(tester, sheet: sheetJson('t1', comments: comments(8)));
      final pill = find.byKey(const Key('comment-pill'));
      expect(tester.widget(pill), isA<Glass>());
      expect(tester.widget<GlassButton>(find.byKey(const Key('comment-send'))).tone, GlassTone.accent);
      expect(tester.getRect(pill).bottom, greaterThan(800 - 70), reason: 'at the bottom of the page from the start');

      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      await tester.pumpAndSettle();
      expect(tester.getRect(pill).bottom, lessThanOrEqualTo(800 - 300), reason: 'above the keyboard');
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('comment-field')), 'تعليق جديد');
      await tester.tap(find.byKey(const Key('comment-send')));
      await tester.pumpAndSettle();
      expect(work.wrote('POST', '/comments').single.body, <String, Object?>{'body': 'تعليق جديد'});
      final added = tester.getRect(find.text('تعليق جديد'));
      expect(added.top, greaterThanOrEqualTo(rectOf(tester, 'task-identity').bottom));
      expect(added.bottom, lessThanOrEqualTo(tester.getRect(pill).top));
    });

    testWidgets('with less motion asked for, the page goes to what was written at once', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await openTask(tester, sheet: sheetJson('t1', comments: comments(8)));
      await tester.enterText(find.byKey(const Key('comment-field')), 'تعليق جديد');
      await tester.tap(find.byKey(const Key('comment-send')));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 1));
      }
      final added = tester.getRect(find.text('تعليق جديد'));
      expect(added.top, greaterThanOrEqualTo(rectOf(tester, 'task-identity').bottom), reason: 'there in a few milliseconds, not after a slide');
      expect(added.bottom, lessThanOrEqualTo(rectOf(tester, 'comment-pill').top));
    });

    testWidgets('a person who may only read sees no comment box and no done button', (tester) async {
      await openTask(tester, sheet: sheetJson('t1', canEdit: false));
      expect(find.byKey(const Key('comment-pill')), findsNothing);
      expect(find.byKey(const Key('task-done')), findsNothing);
      expect(find.byKey(const Key('task-readonly')), findsOneWidget);
    });
  });

  test('the words of the page read on what they sit on, in all eight themes (4.5:1)', () {
    double lum(Color x) => luminanceOf(x.r, x.g, x.b);
    double contrast(Color a, Color b) => contrastOf(lum(a), lum(b));
    for (final t in zkThemes) {
      final c = t.colors;
      // the capsules under the title, the read-only note, the request
      for (final (what, ink) in <(String, Color)>[
        ('the status', c.info),
        ('done', c.ok),
        ('late', c.danger),
        ('read only', c.warn),
        ('a day', c.fgMuted),
        for (final p in <String>['URGENT', 'HIGH', 'NORMAL', 'LOW']) ('priority $p', priorityColor(c, p)),
      ]) {
        expect(contrast(ink, c.surface2), greaterThanOrEqualTo(4.5), reason: '${t.key}: $what on its capsule');
      }
      expect(contrast(c.accentFg, c.accent), greaterThanOrEqualTo(4.5), reason: '${t.key}: «إكمال»');
      expect(contrast(c.fg, c.surface2), greaterThanOrEqualTo(4.5), reason: '${t.key}: «إعادة فتح»');
      expect(contrast(c.accent, c.surface), greaterThanOrEqualTo(4.5), reason: '${t.key}: «أضف خطوة…»');
      // a comment: its words, its day and its author's name on the bubble
      expect(contrast(c.bubbleInFg, c.bubbleIn), greaterThanOrEqualTo(4.5), reason: '${t.key}: a comment');
      expect(contrast(c.fgMuted, c.bubbleIn), greaterThanOrEqualTo(4.5), reason: '${t.key}: its day');
      for (final name in <String>['سارة', 'أحمد', 'ليلى', 'المدير', 'Sara', 'x']) {
        expect(contrast(avatarColor(c, name), c.bubbleIn), greaterThanOrEqualTo(4.5), reason: '${t.key}: the name $name');
      }
    }
  });
}
