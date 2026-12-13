import '../chat/json.dart';

/// «الوقت» as the site's doors answer it (`GET /api/time/me`, `GET /api/time/report`, `GET /api/tasks/[id]/time`). The numbers are the server's: whole seconds, never summed or rounded here except for the one reading the site itself uses (`formatHM`).

String _two(int n) => n < 10 ? '0$n' : '$n';

int _whole(num s) => s.isFinite && s > 0 ? s.floor() : 0;

/// `hh:mm`, the minute rounded half up from whole seconds, exactly as the site's `formatHM`.
String formatHm(num seconds) {
  final minutes = (_whole(seconds) + 30) ~/ 60;
  return '${_two(minutes ~/ 60)}:${_two(minutes % 60)}';
}

/// The running clock as the site's `formatClock`: `mm:ss` under an hour, `h:mm:ss` from one hour.
String formatClock(num seconds) {
  final s = _whole(seconds);
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  return h > 0 ? '$h:${_two(m)}:${_two(s % 60)}' : '${_two(m)}:${_two(s % 60)}';
}

class TimeEntry {
  TimeEntry(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String? get taskId => strOf(json, 'taskId');
  String get taskTitle => strOr(json, 'taskTitle');
  String get userName => strOr(json, 'userName');
  DateTime? get startedAt => DateTime.tryParse(strOr(json, 'startedAt'));
  int get seconds => intOr(json, 'seconds');
  String get note => strOr(json, 'note');
  bool get autoStopped => boolOf(json, 'autoStopped');
  bool get running => boolOf(json, 'running');
  String get day => strOr(json, 'day');
  bool get canEdit => boolOf(json, 'canEdit');
}

/// A running timer with the server's clock: the live number is drawn from `startedAt` and `serverNow` (never from the phone's date), moved on by the time that passed on the phone since the answer arrived.
class RunningTimer {
  RunningTimer(this.entry, this.serverNow, this.receivedAt);
  final TimeEntry entry;
  final DateTime serverNow;
  final DateTime receivedAt;

  int elapsed(DateTime now) {
    final start = entry.startedAt;
    if (start == null) return 0;
    return serverNow.difference(start).inSeconds + now.difference(receivedAt).inSeconds;
  }
}

/// `GET /api/time/me`: «وقتي اليوم».
class MyTime {
  MyTime(this.json, this.receivedAt);
  final Map<String, dynamic> json;
  final DateTime receivedAt;

  int get todaySeconds => intOr(json, 'todaySeconds');
  String get timeZone => strOr(json, 'timeZone');
  DateTime get serverNow => DateTime.tryParse(strOr(json, 'serverNow')) ?? receivedAt;
  TimeEntry? get running => mapOf(json, 'running') == null ? null : TimeEntry(mapOf(json, 'running')!);
  RunningTimer? get timer => running == null ? null : RunningTimer(running!, serverNow, receivedAt);
}

class TimeGroup {
  TimeGroup(this.json);
  final Map<String, dynamic> json;
  String get key => strOr(json, 'key');
  String get label => strOr(json, 'label');
  int get seconds => intOr(json, 'seconds');
}

class ReportRow {
  ReportRow(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get day => strOr(json, 'day');
  String get userName => strOr(json, 'userName');
  String? get projectName => strOf(json, 'projectName');
  String get taskTitle => strOr(json, 'taskTitle');
  String? get taskKey => strOf(json, 'taskKey');
  int get seconds => intOr(json, 'seconds');
  String get note => strOr(json, 'note');
  bool get autoStopped => boolOf(json, 'autoStopped');
}

/// `GET /api/time/report`.
class TimeReportAnswer {
  TimeReportAnswer(this.json);
  final Map<String, dynamic> json;

  String get from => strOr(json, 'from');
  String get to => strOr(json, 'to');
  int get totalSeconds => intOr(json, 'totalSeconds');
  List<ReportRow> get rows => listOfMaps(json, 'rows').map(ReportRow.new).toList(growable: false);
  List<TimeGroup> get byDay => listOfMaps(json, 'byDay').map(TimeGroup.new).toList(growable: false);
  List<TimeGroup> get byProject => listOfMaps(json, 'byProject').map(TimeGroup.new).toList(growable: false);
}

/// `GET /api/tasks/[id]/time`: one task's card.
class TaskTime {
  TaskTime(this.json, this.receivedAt);
  final Map<String, dynamic> json;
  final DateTime receivedAt;

  List<TimeEntry> get entries => listOfMaps(json, 'entries').map(TimeEntry.new).toList(growable: false);
  int get totalSeconds => intOr(json, 'totalSeconds');
  bool get canTrack => boolOf(json, 'canTrack');
  DateTime get serverNow => DateTime.tryParse(strOr(json, 'serverNow')) ?? receivedAt;
  TimeEntry? get running => mapOf(json, 'running') == null ? null : TimeEntry(mapOf(json, 'running')!);
  RunningTimer? get timer => running == null ? null : RunningTimer(running!, serverNow, receivedAt);

  /// My timer is running on THIS task.
  bool runningOn(String taskId) => running?.taskId == taskId;
}

/// What «ابدأ» answered: the new entry, and the timer on another task that was closed by it.
class StartAnswer {
  StartAnswer(this.json);
  final Map<String, dynamic> json;
  TimeEntry? get stopped => mapOf(json, 'stopped') == null ? null : TimeEntry(mapOf(json, 'stopped')!);
  bool get already => boolOf(json, 'already');
}
