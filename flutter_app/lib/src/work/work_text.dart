import '../i18n/dates.dart';
import '../i18n/i18n.dart';

/// A due day in words, from the phone's own day: «اليوم», «بكرا», «أمس», «متأخرة · 5 تشرين الأول», or the date. Pure (a test pins every row).
class DueChip {
  const DueChip(this.label, {this.late = false, this.today = false});
  final String label;
  final bool late;
  final bool today;
}

/// [iso] is what the site sent (an instant); the day counted is the one on this phone. Null for a task with no due day.
DueChip? dueChipOf(String? iso, {DateTime? now}) {
  if (iso == null || iso.isEmpty) return null;
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) return null;
  final due = parsed.toLocal();
  final clock = now ?? DateTime.now();
  final today = DateTime(clock.year, clock.month, clock.day);
  final day = DateTime(due.year, due.month, due.day);
  final diff = day.difference(today).inDays;
  if (diff == 0) return DueChip(tr('time.today'), today: true);
  if (diff == 1) return DueChip(tr('time.tomorrow'));
  if (diff == -1) return DueChip(tr('time.yesterday'), late: true);
  if (diff < 0) return DueChip('${tr('mytasks.due.overdue')} · ${fmtShort(due, now: clock)}', late: true);
  return DueChip(fmtShort(due, now: clock));
}

/// The three quick moments of «ذكّرني»: in an hour, this evening at six (tomorrow's when it is nearly past), tomorrow at nine. Pure.
List<({String label, DateTime at})> quickMoments(DateTime now) {
  final hour = now.add(const Duration(hours: 1));
  final evening = DateTime(now.year, now.month, now.day, 18);
  return <({String label, DateTime at})>[
    (label: tr('reminder.snooze_hour'), at: DateTime(hour.year, hour.month, hour.day, hour.hour, hour.minute)),
    (label: tr('appshell.work.tonight'), at: evening.isAfter(now.add(const Duration(minutes: 5))) ? evening : evening.add(const Duration(days: 1))),
    (label: tr('reminder.snooze_tomorrow'), at: DateTime(now.year, now.month, now.day + 1, 9)),
  ];
}

/// The greeting line of the Today screen: the site's «صباح الخير يا {name}» / «مساء الخير يا {name}»; with no name the person's own name.
String greetingOf(String period, String firstName, String fallbackName) =>
    tr(period == 'evening' ? 'today.greeting.evening' : 'today.greeting.morning', <String, Object?>{'name': firstName.isNotEmpty ? firstName : fallbackName});

/// The phone's own address for a link the site wrote (`/tasks/<id>`, `/chat/<id>`, `/chat/s/<id>`); null for a page the app does not have (yet): the row then stays a plain line.
String? appRouteOf(String? href) {
  if (href == null || href.isEmpty) return null;
  final path = href.split('?').first;
  final task = RegExp(r'^/tasks/([^/]+)$').firstMatch(path);
  if (task != null) return '/task/${task.group(1)}';
  final space = RegExp(r'^/chat/s/([^/]+)$').firstMatch(path);
  if (space != null) return '/space/${space.group(1)}';
  final approval = RegExp(r'^/approvals/([^/]+)$').firstMatch(path);
  if (approval != null && approval.group(1) != 'forms') return '/approval/${approval.group(1)}';
  final project = RegExp(r'^/projects/([^/]+)$').firstMatch(path);
  if (project != null) return '/project/${project.group(1)}';
  final board = RegExp(r'^/boards/([^/]+)$').firstMatch(path);
  if (board != null) return '/board/${board.group(1)}';
  if (path == '/goals' || path == '/projects' || path == '/files' || path == '/approvals' || path == '/tickets' || path == '/ideas' || path == '/calendar' || path == '/checkins' || path == '/crm' || path == '/documents' || path == '/knowledge' || path == '/campaigns' || path == '/time' || path == '/teams') return path == '/teams' ? '/people' : path;
  if (path == '/profile' || path == '/settings') return '/account';
  if (path == '/guide' || path == '/spaces' || path == '/production' || path == '/departments' || path == '/analytics' || path == '/requests' || path == '/watch') return path;
  if (path == '/development') return '/team-development';
  final guideArticle = RegExp(r'^/guide/([^/]+)$').firstMatch(path);
  if (guideArticle != null) return path;
  final sheet = RegExp(r'^/knowledge/([^/]+)$').firstMatch(path);
  if (sheet != null) return '/product/${sheet.group(1)}';
  final doc = RegExp(r'^/documents/([^/]+)$').firstMatch(path);
  if (doc != null) return '/document/${doc.group(1)}';
  final chat = RegExp(r'^/chat/([^/]+)$').firstMatch(path);
  if (chat != null) return '/chat/${chat.group(1)}';
  final call = RegExp(r'^/calls/([^/]+)$').firstMatch(path);
  if (call != null) return '/call/${call.group(1)}';
  return null;
}
