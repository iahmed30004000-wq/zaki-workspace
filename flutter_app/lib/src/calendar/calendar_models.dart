import '../chat/json.dart';

/// «التقويم» as the site's phone door answers it (`GET /api/calendar?month=&mine=1`): the open tasks due in the month inside the person's scope. Read-only here; moving a task to
/// another day is the task's own screen.
class CalendarTask {
  CalendarTask(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get key => strOr(json, 'key');
  String get title => strOr(json, 'title');
  DateTime? get due => DateTime.tryParse(strOr(json, 'dueDate'))?.toLocal();
}

class CalendarAnswer {
  CalendarAnswer(this.json);
  final Map<String, dynamic> json;

  String get month => strOr(json, 'month');
  String get todayIso => strOr(json, 'todayIso');

  /// The company's time zone (IANA name): the day of a task is cut in it.
  String? get timeZone => strOf(json, 'timeZone');
  String? get spaceName => strOf(mapOf(json, 'space') ?? const <String, dynamic>{}, 'name');
  bool get hasSpace => mapOf(json, 'space') != null;
  bool get mine => boolOf(json, 'mine');
  List<CalendarTask> get tasks => listOfMaps(json, 'tasks').map(CalendarTask.new).toList(growable: false);
}
