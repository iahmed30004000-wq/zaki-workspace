import '../chat/json.dart';

/// «التسجيل اليومي» as the site's door answers it (`GET /api/checkins/today`): today's round of the person's space, the person's own answer, who answered, and — only once the person has answered — the teammates' answers.

const List<String> rosterStatuses = <String>['answered', 'excused', 'pending', 'missed'];

class TaskChip {
  TaskChip(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
}

class RosterEntry {
  RosterEntry(this.json);
  final Map<String, dynamic> json;
  String get userId => strOr(json, 'userId');
  String get name => strOr(json, 'name');
  String get status => strOr(json, 'status', 'pending');
}

class TeamAnswer {
  TeamAnswer(this.json);
  final Map<String, dynamic> json;
  String get userName => strOr(json, 'userName');
  List<String> get answers => listOfStrings(json, 'answers');
  List<TaskChip> get tasks => listOfMaps(json, 'tasks').map(TaskChip.new).toList(growable: false);
  bool get edited => strOf(json, 'editedAt') != null;
}

class CheckinsToday {
  CheckinsToday(this.json);
  final Map<String, dynamic> json;

  bool get enabled => boolOf(json, 'enabled');
  bool get canManage => boolOf(json, 'canManage');
  String get timeZone => strOr(json, 'timeZone');
  String get day => strOr(json, 'day');
  String? get timeOfDay => strOf(mapOf(json, 'schedule') ?? const <String, dynamic>{}, 'timeOfDay');
  List<int> get weekdays => <int>[for (final d in (mapOf(json, 'schedule')?['weekdays'] as List?) ?? const <Object?>[]) if (d is int) d];
  bool get hasSchedule => mapOf(json, 'schedule') != null;

  Map<String, dynamic>? get _round => mapOf(json, 'round');
  bool get hasRound => _round != null;
  List<String> get questions => _round == null ? const <String>[] : listOfStrings(_round!, 'questions');
  bool get roundOpen => _round != null && boolOf(_round!, 'open');

  Map<String, dynamic>? get _me => mapOf(json, 'me');
  bool get participant => _me != null && boolOf(_me!, 'participant');
  bool get answered => _me != null && boolOf(_me!, 'answered');
  bool get excused => _me != null && boolOf(_me!, 'excused');
  bool get canEdit => _me != null && boolOf(_me!, 'canEdit');
  List<String> get myAnswers => _me == null ? const <String>[] : listOfStrings(_me!, 'answers');
  List<String> get myTaskIds => _me == null ? const <String>[] : listOfStrings(_me!, 'taskIds');
  List<TaskChip> get myTasks => listOfMaps(json, 'myTasks').map(TaskChip.new).toList(growable: false);

  List<RosterEntry> get roster => listOfMaps(json, 'roster').map(RosterEntry.new).toList(growable: false);
  int count(String status) => intOr(mapOf(json, 'counts') ?? const <String, dynamic>{}, status);

  /// Null until the person has the right to read them (they answered, or they manage the space).
  List<TeamAnswer>? get team => json['team'] is List ? listOfMaps(json, 'team').map(TeamAnswer.new).toList(growable: false) : null;
}

class HistoryRound {
  HistoryRound(this.json);
  final Map<String, dynamic> json;
  Map<String, dynamic> get _round => mapOf(json, 'round') ?? const <String, dynamic>{};
  String get day => strOr(_round, 'day');
  List<String> get questions => listOfStrings(_round, 'questions');
  bool get canSee => boolOf(json, 'canSee');
  int count(String status) => intOr(mapOf(json, 'counts') ?? const <String, dynamic>{}, status);
  List<TeamAnswer> get answers => listOfMaps(json, 'answers').map(TeamAnswer.new).toList(growable: false);
}
