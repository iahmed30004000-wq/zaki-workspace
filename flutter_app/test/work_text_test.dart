import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/i18n/dates.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/shell/nav_shell.dart';
import 'package:zaki_workspace/src/work/work_models.dart';
import 'package:zaki_workspace/src/work/work_state.dart';
import 'package:zaki_workspace/src/work/work_text.dart';

import 'support/work_fixtures.dart';

void main() {
  final now = DateTime(2026, 12, 12, 10);
  String iso(int days, [int hour = 12]) => DateTime(2026, 12, 12 + days, hour).toIso8601String();

  group('a due day in words (the phone\'s own day)', () {
    test('today, tomorrow and yesterday; yesterday is late', () {
      expect(dueChipOf(iso(0), now: now)!.label, tr('time.today'));
      expect(dueChipOf(iso(0), now: now)!.today, isTrue);
      expect(dueChipOf(iso(1), now: now)!.label, tr('time.tomorrow'));
      final yesterday = dueChipOf(iso(-1), now: now)!;
      expect(yesterday.label, tr('time.yesterday'));
      expect(yesterday.late, isTrue);
    });

    test('earlier is «متأخرة» with the date, later is only the date', () {
      final late = dueChipOf(iso(-5), now: now)!;
      expect(late.label, '${tr('mytasks.due.overdue')} · ${fmtShort(DateTime(2026, 12, 7), now: now)}');
      expect(late.late, isTrue);
      final soon = dueChipOf(iso(3), now: now)!;
      expect(soon.label, fmtShort(DateTime(2026, 12, 15), now: now));
      expect(soon.late, isFalse);
    });

    test('no day, an empty one or a garbled one is no chip', () {
      expect(dueChipOf(null, now: now), isNull);
      expect(dueChipOf('', now: now), isNull);
      expect(dueChipOf('not a date', now: now), isNull);
    });

    test('the same hour of the night counts as the day it is on the phone, not the instant\'s', () {
      // 23:30 tonight is today, 00:30 is tomorrow
      expect(dueChipOf(iso(0, 23), now: now)!.label, tr('time.today'));
      expect(dueChipOf(iso(1, 0), now: now)!.label, tr('time.tomorrow'));
    });
  });

  group('«ذكّرني» quick moments', () {
    test('in an hour, six this evening, nine tomorrow', () {
      final m = quickMoments(DateTime(2026, 12, 12, 10, 20));
      expect(m[0].at, DateTime(2026, 12, 12, 11, 20));
      expect(m[1].at, DateTime(2026, 12, 12, 18));
      expect(m[2].at, DateTime(2026, 12, 13, 9));
      expect(m[1].label, tr('appshell.work.tonight'));
    });

    test('with less than five minutes to six, the evening is tomorrow\'s; late at night «in an hour» crosses midnight', () {
      expect(quickMoments(DateTime(2026, 12, 12, 17, 58))[1].at, DateTime(2026, 12, 13, 18));
      expect(quickMoments(DateTime(2026, 12, 12, 23, 30))[0].at, DateTime(2026, 12, 13, 0, 30));
    });
  });

  test('the phone\'s address for a link of the site', () {
    expect(appRouteOf('/tasks/abc'), '/task/abc');
    expect(appRouteOf('/chat/c1'), '/chat/c1');
    expect(appRouteOf('/chat/s/sp1'), '/space/sp1');
    expect(appRouteOf('/chat/c1?m=2'), '/chat/c1');
    expect(appRouteOf('/approvals/forms'), isNull);
    expect(appRouteOf('/crm'), '/crm');
    expect(appRouteOf('/manufacturing'), isNull);
    expect(appRouteOf(null), isNull);
  });

  test('the bar: four places, an unknown path is the first', () {
    expect(navPlaces.map((p) => p.path), <String>['/', '/today', '/tasks', '/me']);
    expect(navIndexOf('/tasks'), 2);
    expect(navIndexOf('/today'), 1);
    expect(navIndexOf('/anything'), 0);
  });

  test('a day text is the shape of the site\'s date box', () {
    expect(dayText(DateTime(2026, 3, 4)), '2026-03-04');
    expect(dayText(DateTime(2026, 12, 31, 23)), '2026-12-31');
  });

  group('the answers, read leniently', () {
    test('an empty answer has defaults and breaks nothing', () {
      final a = TodayAnswer(<String, dynamic>{});
      expect(a.overdue, isEmpty);
      expect(a.mission, isNull);
      expect(a.hasSpaces, isTrue);
      expect(a.quickAdd, isNull);
      expect(a.counts.doneToday, 0);
      expect(MyWorkAnswer(<String, dynamic>{}).rows, isEmpty);
      expect(TaskSheet(<String, dynamic>{}).title, '');
    });

    test('a tick takes the task out of every list and out of the mission', () {
      final a = TodayAnswer(todayJson(overdue: <Map<String, dynamic>>[todayTask('a', 'قديمة')], today: <Map<String, dynamic>>[todayTask('b', 'اليوم')]));
      expect(a.mission!.id, 'a');
      final after = a.without('a');
      expect(after.overdue, isEmpty);
      expect(after.today.map((t) => t.id), <String>['b']);
      expect(after.mission, isNull);
      expect(a.overdue, hasLength(1), reason: 'the answer it came from is not changed');
    });

    test('a tick of mine marks a row done, a second one reopens it', () {
      final a = MyWorkAnswer(myWorkJson('today', <Map<String, dynamic>>[workRow('t1', 'مهمة')]));
      expect(a.rows.single.task.done, isFalse);
      final done = a.withDone('t1', true);
      expect(done.rows.single.task.done, isTrue);
      expect(done.withDone('t1', false).rows.single.task.done, isFalse);
    });

    test('the people of a task are named in the order of its ids', () {
      final s = TaskSheet(sheetJson('t1', assignees: <String>['u3', 'u1']));
      expect(s.assigneeNames, <String>['ليلى', 'أحمد']);
    });
  });
}
