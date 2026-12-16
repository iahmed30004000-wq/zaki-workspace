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

  group('when something was made, as the site says it (fmtStamp)', () {
    test('«25 تشرين الثاني 14:30»: the day, the month and the 24-hour clock on this phone; the year only when it is not this one', () {
      expect(fmtStamp(DateTime(2026, 11, 25, 14, 30).toUtc().toIso8601String(), now: now), '25 ${tr('format.month.10')} 14:30');
      expect(fmtStamp(DateTime(2026, 12, 12, 9, 5).toUtc().toIso8601String(), now: now), '12 ${tr('format.month.11')} 09:05');
      expect(fmtStamp(DateTime(2025, 1, 5, 0, 0).toUtc().toIso8601String(), now: now), '5 ${tr('format.month.0')} 2025 00:00');
    });
    test('nothing, an empty word or an unreadable time is no words at all (the line falls back)', () {
      expect(fmtStamp(null, now: now), '');
      expect(fmtStamp('', now: now), '');
      expect(fmtStamp('ليس وقتاً', now: now), '');
    });
    test('a comment three days old is a day, never «متأخرة» (the due-day words are for due days only)', () {
      final stamp = fmtStamp(iso(-3, 10), now: now);
      expect(stamp, '9 ${tr('format.month.11')} 10:00');
      expect(stamp, isNot(contains(tr('mytasks.due.overdue'))));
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

  test('the bar: the site\'s six places in its order, an unknown path is the first', () {
    expect(navPlaces.map((p) => p.path), <String>['/today', '/', '/tasks', '/files', '/watch', '/me']);
    expect(navIndexOf('/tasks'), 2);
    expect(navIndexOf('/today'), 0);
    expect(navIndexOf('/files'), 3);
    expect(navIndexOf('/documents'), 3, reason: 'the library\'s other tabs are the library');
    expect(navIndexOf('/knowledge'), 3);
    expect(navIndexOf('/watch'), 4);
    expect(navIndexOf('/me'), 5);
    expect(navIndexOf('/anything'), 0);
  });

  test('the bar leaves out a place the site does not offer the person; «المزيد» stays; no answer draws all six', () {
    List<String> paths(Set<String>? offered) => <String>[for (final p in visibleNavPlaces(offered)) p.path];
    expect(paths(null), <String>['/today', '/', '/tasks', '/files', '/watch', '/me'], reason: 'an older server or the line down: nothing is taken away');
    expect(paths(<String>{'today', 'chat', 'work', 'library', 'watch', 'admin'}), <String>['/today', '/', '/tasks', '/files', '/watch', '/me']);
    expect(paths(<String>{'today', 'chat', 'work'}), <String>['/today', '/', '/tasks', '/me']);
    expect(paths(<String>{}), <String>['/me'], reason: '«المزيد» is the app\'s own list: always there');
    expect(navIndexOf('/tasks', visibleNavPlaces(<String>{'today', 'chat', 'work'})), 2);
    expect(navIndexOf('/files', visibleNavPlaces(<String>{'today', 'chat', 'work'})), 0, reason: 'a place not drawn falls back to the first');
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

    test('the sheet says when the task was made, and nothing when the site did not send it', () {
      expect(TaskSheet(sheetJson('t1', createdAt: '2026-11-25T11:30:00.000Z')).createdAt, '2026-11-25T11:30:00.000Z');
      expect(TaskSheet(sheetJson('t1')).createdAt, isNull);
    });
  });
}
