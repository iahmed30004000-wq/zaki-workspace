import 'i18n.dart';

String _two(int n) => n < 10 ? '0$n' : '$n';

/// «6:49 م»: the twelve-hour clock of the chat (Arabic letters, Western digits), the site's `fmtTime12`.
String fmtTime12(DateTime t) {
  final local = t.toLocal();
  return '${local.hour % 12 == 0 ? 12 : local.hour % 12}:${_two(local.minute)} ${tr(local.hour < 12 ? 'format.am' : 'format.pm')}';
}

/// «5 تشرين الأول» (the year only when it is not this one).
String fmtShort(DateTime t, {DateTime? now}) {
  final local = t.toLocal();
  final base = '${local.day} ${tr('format.month.${local.month - 1}')}';
  return local.year == (now ?? DateTime.now()).year ? base : '$base ${local.year}';
}

/// «25 تشرين الثاني 14:30»: when something was made, as the site's `fmtStamp` (src/lib/work/stamp.ts) says it — the year only when it is not this one —
/// on this phone's clock. Empty for nothing or an unreadable time. Pure.
String fmtStamp(String? iso, {DateTime? now}) {
  final t = iso == null ? null : DateTime.tryParse(iso);
  if (t == null) return '';
  final local = t.toLocal();
  return '${fmtShort(local, now: now)} ${_two(local.hour)}:${_two(local.minute)}';
}

/// «الخميس 22 تشرين الأول» for the heading of a day in a conversation.
String fmtDayHeading(DateTime t, {DateTime? now}) {
  final local = t.toLocal();
  final today = now ?? DateTime.now();
  final diff = DateTime(today.year, today.month, today.day).difference(DateTime(local.year, local.month, local.day)).inDays;
  if (diff == 0) return tr('time.today');
  if (diff == 1) return tr('time.yesterday');
  return '${tr('format.weekday_long.${local.weekday % 7}')} ${fmtShort(local, now: today)}';
}

/// The time on a chat-list row: today the clock, within the week the weekday, otherwise the date (the Android client's `stringForMessageListDate`).
String fmtListTime(DateTime t, {DateTime? now}) {
  final local = t.toLocal();
  final today = now ?? DateTime.now();
  final diff = DateTime(today.year, today.month, today.day).difference(DateTime(local.year, local.month, local.day)).inDays;
  if (diff <= 0) return fmtTime12(local);
  if (diff < 7) return tr('format.weekday_short.${local.weekday % 7}');
  return fmtShort(local, now: today);
}

/// A person's last seen, as the site says it (`lastSeenText`, src/lib/last-seen.ts), on this phone's clock: «متصل الآن» · «آخر ظهور الآن» (under a minute)
/// · «آخر ظهور قبل 5 دقايق» · «آخر ظهور قبل ساعتين» (under six hours) · «آخر ظهور اليوم 9:41 ص» · «آخر ظهور أمس 9:41 ص» · «آخر ظهور الخميس» (within six
/// days) · «آخر ظهور 5 تشرين الأول». Nothing or an unreadable time is «غير معروف»; a clock that runs ahead is «الآن». Pure.
String lastSeenText(String? at, {bool online = false, DateTime? now}) {
  if (online) return tr('lastSeen.online');
  final t = at == null ? null : DateTime.tryParse(at);
  if (t == null) return tr('lastSeen.unknown');
  final today = (now ?? DateTime.now()).toLocal();
  final elapsed = today.difference(t).inMilliseconds;
  final ms = elapsed < 0 ? 0 : elapsed;
  const minute = 60000;
  const hour = 3600000;
  if (ms < minute) return tr('lastSeen.now');
  if (ms < hour) return trPlural('lastSeen.minute', ms ~/ minute < 1 ? 1 : ms ~/ minute);
  if (ms < 6 * hour) return trPlural('lastSeen.hour', ms ~/ hour);
  final local = t.toLocal();
  final daysBack = DateTime(today.year, today.month, today.day).difference(DateTime(local.year, local.month, local.day)).inDays;
  final clock = tr(local.hour < 12 ? 'lastSeen.time.am' : 'lastSeen.time.pm', <String, Object?>{'h': local.hour % 12 == 0 ? 12 : local.hour % 12, 'm': _two(local.minute)});
  if (daysBack <= 0) return tr('lastSeen.today', <String, Object?>{'time': clock});
  if (daysBack == 1) return tr('lastSeen.yesterday', <String, Object?>{'time': clock});
  if (daysBack <= 6) return tr('lastSeen.weekday', <String, Object?>{'day': tr('format.weekday_long.${local.weekday % 7}')});
  return tr('lastSeen.date', <String, Object?>{'date': fmtShort(local, now: today)});
}

/// Are these two moments on the same calendar day (on this phone)?
bool sameDay(DateTime a, DateTime b) {
  final x = a.toLocal();
  final y = b.toLocal();
  return x.year == y.year && x.month == y.month && x.day == y.day;
}

/// A file size in the site's units: «512 بايت» · «340 كيلوبايت» · «1.5 ميغابايت» (`fmtSize` of src/lib/format.ts). Empty for a size nobody knows.
String fmtSize(int? bytes) {
  if (bytes == null || bytes < 0) return '';
  if (bytes < 1024) return '$bytes ${tr('unit.byte')}';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} ${tr('unit.kilobyte')}';
  return '${(bytes / 1024 / 1024).toStringAsFixed(1)} ${tr('unit.megabyte')}';
}
