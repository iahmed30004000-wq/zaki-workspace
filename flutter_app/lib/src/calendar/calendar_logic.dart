import 'calendar_models.dart';

/// The month grid, pure: Sunday first, like the site's grid (`calendar-grid.tsx`). A cell is a day number or null (a blank before the 1st / after the last).
class CalendarLogic {
  const CalendarLogic._();

  /// "YYYY-MM" shifted by [delta] months.
  static String shift(String ym, int delta) {
    final p = ym.split('-');
    final y = int.tryParse(p.first);
    final m = p.length > 1 ? int.tryParse(p[1]) : null;
    if (y == null || m == null) return ym;
    final d = DateTime.utc(y, m + delta, 1);
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';
  }

  static int daysIn(String ym) {
    final p = ym.split('-');
    return DateTime.utc(int.parse(p.first), int.parse(p[1]) + 1, 0).day;
  }

  /// Day numbers laid out in rows of seven (blanks null); the last row is padded.
  static List<int?> cells(String ym) {
    final p = ym.split('-');
    final first = DateTime.utc(int.parse(p.first), int.parse(p[1]), 1);
    final lead = first.weekday % 7; // Sunday = 0
    final out = <int?>[for (var i = 0; i < lead; i++) null, for (var d = 1; d <= daysIn(ym); d++) d];
    while (out.length % 7 != 0) {
      out.add(null);
    }
    return out;
  }

  /// "YYYY-MM-DD" of a day of [ym].
  static String dayKey(String ym, int day) => '$ym-${day.toString().padLeft(2, '0')}';

  /// The tasks by day ("YYYY-MM-DD"). The day is cut in the phone's own zone (the company's zone is the same one for the team that carries the phone).
  static Map<String, List<CalendarTask>> byDay(List<CalendarTask> tasks) {
    final out = <String, List<CalendarTask>>{};
    for (final t in tasks) {
      final d = t.due;
      if (d == null) continue;
      final key = '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      (out[key] ??= <CalendarTask>[]).add(t);
    }
    return out;
  }
}
