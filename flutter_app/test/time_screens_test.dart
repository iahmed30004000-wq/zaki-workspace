import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/company_day.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/time/time_models.dart';
import 'package:zaki_workspace/src/time/time_state.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/projects_fixtures.dart';
import 'support/time_fixtures.dart';
import 'support/work_fixtures.dart';

class Rigged {
  Rigged(this.api, this.time, this.work);
  final FakeApi api;
  final FakeTimeServer time;
  final FakeWorkServer work;
}

Future<Rigged> openApp(WidgetTester tester, {void Function(FakeTimeServer s)? setUp}) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  final projects = FakeProjectsServer(api);
  projects.projects = projectsJson();
  final work = FakeWorkServer(api);
  work.myWork['today'] = myWorkJson('today', <Map<String, dynamic>>[workRow('t1', 'جهّز العرض')]);
  work.sheets['t1'] = sheetJson('t1');
  final time = FakeTimeServer(api);
  setUp?.call(time);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return Rigged(api, time, work);
}

Future<void> tapKey(WidgetTester tester, String key) async {
  if (key.startsWith('home-')) {
    if (find.byKey(Key(key)).evaluate().isEmpty) {
      await tester.drag(find.byType(ListView).first, const Offset(0, 4000));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.byKey(Key(key)), 300);
    }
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

Future<void> openTime(WidgetTester tester) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, 'home-time');
}

void main() {
  group('the numbers', () {
    test('hours and minutes are the site\'s own reading: the minute rounds half up from whole seconds', () {
      expect(formatHm(0), '00:00');
      expect(formatHm(29), '00:00');
      expect(formatHm(30), '00:01');
      expect(formatHm(3599), '01:00');
      expect(formatHm(5400), '01:30');
      expect(formatHm(-5), '00:00');
      expect(formatHm(double.nan), '00:00');
    });

    test('the clock is mm:ss under an hour and h:mm:ss from one', () {
      expect(formatClock(65), '01:05');
      expect(formatClock(3600), '1:00:00');
      expect(formatClock(3725), '1:02:05');
    });

    test('the running number comes from the SERVER\'s clock and moves only by the time that passed on the phone', () {
      final entry = TimeEntry(<String, dynamic>{'startedAt': '2026-12-13T09:00:00.000Z'});
      final got = DateTime.utc(2026, 1, 1, 12);
      final t = RunningTimer(entry, DateTime.utc(2026, 12, 13, 9, 5), got);
      expect(t.elapsed(got), 300, reason: 'whatever the phone\'s own date says');
      expect(t.elapsed(got.add(const Duration(seconds: 7))), 307);
    });

    test('the month is the company\'s whole month', () {
      expect(monthRange('2026-12-13'), (from: '2026-12-01', to: '2026-12-31'));
      expect(monthRange('2028-02-29'), (from: '2028-02-01', to: '2028-02-29'));
      expect(monthRange('2026-02-03'), (from: '2026-02-01', to: '2026-02-28'));
    });
  });

  group('«وقتي اليوم»', () {
    testWidgets('the timer that runs, today\'s total and the week\'s report', (tester) async {
      await openApp(tester, setUp: (s) {
        s.running = entryJson('e1', 'جهّز العرض', running: true);
        s.todaySeconds = 5400;
        s.rows = <Map<String, dynamic>>[reportRowJson('r1', 'جهّز العرض', 3600), reportRowJson('r2', 'راجع الفواتير', 1800, auto: true, day: '2026-12-12')];
      });
      await openTime(tester);
      expect(find.byKey(const Key('time-running-task')), findsOneWidget);
      expect(find.text('جهّز العرض'), findsWidgets);
      expect(find.byKey(const Key('time-clock')), findsOneWidget);
      expect(find.text('05:00'), findsOneWidget, reason: 'five minutes since the start, by the server\'s clock');
      expect(find.text(tr('tt.today.total_aria', <String, Object?>{'hm': '01:30'})), findsOneWidget);
      expect(find.text('01:30   2026-12-06 → 2026-12-12'), findsOneWidget, reason: 'the week the site chose');
      expect(find.byKey(const Key('time-row-r2')), findsOneWidget);
      expect(find.textContaining(tr('tt.auto_stopped')), findsOneWidget, reason: 'the entry the site closed after 12 hours is marked');
      expect(find.textContaining(tr('tt.report.warn')), findsOneWidget);
      expect(find.textContaining(tr('tt.report.fix')), findsOneWidget);
    });

    testWidgets('stopping goes through the site and the clock is gone', (tester) async {
      final app = await openApp(tester, setUp: (s) => s.running = entryJson('e1', 'جهّز العرض', running: true));
      await openTime(tester);
      await tapKey(tester, 'time-stop');
      expect(app.time.wrote('POST', '/api/time/stop'), hasLength(1));
      expect(find.byKey(const Key('time-clock')), findsNothing);
      expect(find.byKey(const Key('time-none')), findsOneWidget);
      expect(find.text(tr('tt.today.total_aria', <String, Object?>{'hm': '00:05'})), findsOneWidget);
    });

    testWidgets('the month asks for the company\'s first and last day', (tester) async {
      final app = await openApp(tester, setUp: (s) => s.rows = <Map<String, dynamic>>[reportRowJson('r1', 'جهّز العرض', 3600)]);
      await openTime(tester);
      await tapKey(tester, 'time-month');
      final q = app.time.calls.last.query;
      final expected = monthRange(dayInCompanyZone(DateTime.now(), 'Asia/Amman'));
      expect(q['from'], expected.from);
      expect(q['to'], expected.to);
      expect(app.time.wrote('GET', '/api/time/report').first.query, isEmpty, reason: 'the week is the site\'s own default');
    });

    testWidgets('an entry is deleted only after a question', (tester) async {
      final app = await openApp(tester, setUp: (s) => s.rows = <Map<String, dynamic>>[reportRowJson('r1', 'جهّز العرض', 3600)]);
      await openTime(tester);
      await tapKey(tester, 'time-delete-r1');
      await tapKey(tester, 'confirm-cancel');
      expect(app.time.wrote('DELETE', '/api/time/r1'), isEmpty);
      expect(find.byKey(const Key('time-row-r1')), findsOneWidget);
      await tapKey(tester, 'time-delete-r1');
      await tapKey(tester, 'confirm-ok');
      expect(app.time.wrote('DELETE', '/api/time/r1'), hasLength(1));
      expect(find.byKey(const Key('time-row-r1')), findsNothing);
      expect(find.byKey(const Key('time-empty')), findsOneWidget);
    });

    testWidgets('a company that switched the feature off gets the site\'s «not here» note', (tester) async {
      await openApp(tester, setUp: (s) => s.featureOff = true);
      await openTime(tester);
      expect(find.text(tr('section.view_denied')), findsOneWidget);
    });
  });

  group('the card on a task', () {
    Future<void> openTask(WidgetTester tester) async {
      await tapKey(tester, 'nav-tasks');
      await tester.tap(find.byKey(const ValueKey<String>('mywork-t1')));
      await tester.pumpAndSettle();
    }

    testWidgets('«ابدأ» starts the timer on this task and «وقّف» closes it', (tester) async {
      final app = await openApp(tester);
      await openTask(tester);
      expect(find.text('${tr('tt.total')}: 01:30'), findsOneWidget);
      await tapKey(tester, 'task-time-start');
      expect(app.time.wrote('POST', '/api/tasks/t1/time/start'), hasLength(1));
      expect(find.byKey(const Key('task-time-stop')), findsOneWidget);
      expect(find.byKey(const Key('time-clock')), findsOneWidget);
      await tapKey(tester, 'task-time-stop');
      expect(app.time.wrote('POST', '/api/time/stop'), hasLength(1));
      expect(find.byKey(const Key('task-time-start')), findsOneWidget);
    });

    testWidgets('a timer running on another task is named before it is replaced, and the replacement says so', (tester) async {
      await openApp(tester, setUp: (s) => s.running = entryJson('e9', 'مهمة ثانية', running: true, taskId: 't9'));
      await openTask(tester);
      expect(find.byKey(const Key('task-time-elsewhere')), findsOneWidget);
      expect(find.textContaining('مهمة ثانية'), findsWidgets);
      await tapKey(tester, 'task-time-start');
      expect(find.byKey(const Key('task-time-elsewhere')), findsNothing, reason: 'the timer moved to this task');
      expect(find.text(tr('tt.toast.stopped_other', <String, Object?>{'title': 'مهمة ثانية', 'hm': '00:00'})), findsOneWidget, reason: 'and the person is told the other one was closed');
      expect(find.byKey(const Key('task-time-stop')), findsOneWidget);
    });

    testWidgets('no card where the person cannot track or the company has no timer', (tester) async {
      await openApp(tester, setUp: (s) => s.canTrack = false);
      await openTask(tester);
      expect(find.byKey(const Key('task-time')), findsNothing);
      expect(find.byKey(const Key('task-body')), findsOneWidget);
    });
  });
}
