import '../chat/json.dart';

/// «اليوم», «مهامي» AND ONE TASK — what the site's doors answer (`GET /api/today`, `/api/my-work`, `/api/tasks/[id]/sheet`). Every model keeps the server's JSON whole
/// (the phone keeps it as it came) and reads it through lenient getters: a field the site adds never breaks an old app, a missing one has a default.

/// One task of the Today strip: the site already wrote its due day in Arabic («اليوم», «متأخرة ٣ أيام»).
class TodayTask {
  TodayTask(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  String get projectName => strOr(json, 'projectName');
  String get priority => strOr(json, 'priority', 'NORMAL');
  String get priorityLabel => strOr(json, 'priorityLabel');
  String? get dueLabel => strOf(json, 'dueLabel');
  bool get editable => boolOf(json, 'editable');
}

class TodayCounts {
  TodayCounts(this.json);
  final Map<String, dynamic> json;

  int get open => intOr(json, 'open');
  int get overdue => intOr(json, 'overdue');
  int get today => intOr(json, 'today');
  int get later => intOr(json, 'later');
  int get doneToday => intOr(json, 'doneToday');
}

/// One place a quick add may land: a project with a board (the site picked the board).
class QuickTarget {
  QuickTarget(this.json);
  final Map<String, dynamic> json;

  String get projectId => strOr(json, 'projectId');
  String get projectName => strOr(json, 'projectName');
  String get workspaceId => strOr(json, 'workspaceId');
  String get workspaceName => strOr(json, 'workspaceName');
  String get boardId => strOr(json, 'boardId');
}

class QuickAdd {
  QuickAdd(this.json);
  final Map<String, dynamic> json;

  String? get assigneeId => strOf(json, 'assigneeId');
  List<QuickTarget> get targets => listOfMaps(json, 'targets').map(QuickTarget.new).toList(growable: false);

  /// «today» and «tomorrow» as the site's noon of the company's day (an instant): no clock maths on the phone.
  String? get dueToday => strOf(json, 'dueToday');
  String? get dueTomorrow => strOf(json, 'dueTomorrow');
}

/// A row of the «waiting for your decision» / «mentioned you» boxes.
class InboxRow {
  InboxRow(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get kind => strOr(json, 'kind');
  String get title => strOr(json, 'title');
  String? get href => strOf(json, 'href');
  String? get place => strOf(json, 'place');
  int get count => intOr(json, 'count');
}

class InboxCard {
  InboxCard(this.json);
  final Map<String, dynamic> json;

  int get total => intOr(json, 'total');
  List<InboxRow> get rows => listOfMaps(json, 'rows').map(InboxRow.new).toList(growable: false);
}

class FollowUp {
  FollowUp(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  String get dueLabel => strOr(json, 'dueLabel');
  bool get late => boolOf(json, 'late');
}

class PinnedCard {
  PinnedCard(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get key => strOr(json, 'key');
  String get title => strOr(json, 'title');
  bool get completed => boolOf(json, 'completed');
  String get projectName => strOr(json, 'projectName');
}

class TodayProject {
  TodayProject(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  String get statusLabel => strOr(json, 'statusLabel');
  int get openTasks => intOr(json, 'openTasks');
}

class SpaceSummary {
  SpaceSummary(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  String? get emoji => strOf(json, 'emoji');
  int get open => intOr(json, 'open');
  int get overdue => intOr(json, 'overdue');
  int get unread => intOr(json, 'unread');
}

/// `GET /api/today`: the person's day in the space they are in.
class TodayAnswer {
  TodayAnswer(this.json);
  final Map<String, dynamic> json;

  Map<String, dynamic> get _today => mapOf(json, 'today') ?? const <String, dynamic>{};
  Map<String, dynamic> get _tasks => mapOf(_today, 'tasks') ?? const <String, dynamic>{};

  String? get spaceName => mapOf(json, 'space') == null ? null : strOf(mapOf(json, 'space')!, 'name');
  String get period => strOr(mapOf(_today, 'greeting') ?? const <String, dynamic>{}, 'period', 'morning');
  String get firstName => strOr(mapOf(_today, 'greeting') ?? const <String, dynamic>{}, 'firstName');
  String get dateLabel => strOr(_today, 'dateLabel');
  bool get hasSpaces => boolOf(_today, 'hasSpaces', true);
  bool get isExternal => boolOf(_today, 'isExternal');

  List<TodayTask> get overdue => listOfMaps(_tasks, 'overdue').map(TodayTask.new).toList(growable: false);
  List<TodayTask> get today => listOfMaps(_tasks, 'today').map(TodayTask.new).toList(growable: false);
  List<TodayTask> get later => listOfMaps(_tasks, 'later').map(TodayTask.new).toList(growable: false);
  TodayCounts get counts => TodayCounts(mapOf(_tasks, 'counts') ?? const <String, dynamic>{});
  TodayTask? get mission => mapOf(json, 'mission') == null ? null : TodayTask(mapOf(json, 'mission')!);

  List<TodayProject> get projects => listOfMaps(_today, 'projects').map(TodayProject.new).toList(growable: false);
  QuickAdd? get quickAdd => mapOf(_today, 'quickAdd') == null ? null : QuickAdd(mapOf(_today, 'quickAdd')!);

  Map<String, dynamic>? get _mine => mapOf(mapOf(json, 'dashboard') ?? const <String, dynamic>{}, 'mine');
  int get weekDone => _mine == null ? 0 : intOr(_mine!, 'doneWeek');
  int get weekTotal => _mine == null ? 0 : intOr(_mine!, 'weekTotal');
  bool get hasWeek => _mine != null && weekTotal > 0;
  int get unreadChat => intOr(mapOf(json, 'dashboard') ?? const <String, dynamic>{}, 'unreadChat');

  InboxCard? get waiting => mapOf(json, 'waiting') == null ? null : InboxCard(mapOf(json, 'waiting')!);
  InboxCard? get mentions => mapOf(json, 'mentions') == null ? null : InboxCard(mapOf(json, 'mentions')!);
  List<FollowUp> get followUps => listOfMaps(json, 'followUps').map(FollowUp.new).toList(growable: false);
  List<PinnedCard> get pinned => listOfMaps(json, 'pinned').map(PinnedCard.new).toList(growable: false);
  List<SpaceSummary> get bySpace => listOfMaps(json, 'bySpace').map(SpaceSummary.new).toList(growable: false);
  bool get remindersOn => boolOf(mapOf(json, 'cards') ?? const <String, dynamic>{}, 'reminders');

  /// The same answer without one task (a tick the person made, drawn before the site answers).
  TodayAnswer without(String taskId) {
    Map<String, dynamic> cut(Map<String, dynamic> tasks) => <String, dynamic>{
          ...tasks,
          for (final k in <String>['overdue', 'today', 'later']) k: <Object?>[for (final t in listOfMaps(tasks, k)) if (strOf(t, 'id') != taskId) t],
        };
    final mission = mapOf(json, 'mission');
    return TodayAnswer(<String, dynamic>{
      ...json,
      'today': <String, dynamic>{..._today, 'tasks': cut(_tasks)},
      'mission': mission != null && strOf(mission, 'id') == taskId ? null : mission,
    });
  }
}

/// One row of «مهامي».
class WorkTask {
  WorkTask(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get key => strOr(json, 'key');
  String get title => strOr(json, 'title');
  String get priority => strOr(json, 'priority', 'NORMAL');
  String? get dueDate => strOf(json, 'dueDate');
  String? get completedAt => strOf(json, 'completedAt');
  bool get done => completedAt != null || boolOf(json, 'columnDone');
  String get columnName => strOr(json, 'columnName');
  String get projectName => strOr(json, 'projectName');
  List<String> get assigneeNames => listOfStrings(json, 'assigneeNames');
  bool get pinned => boolOf(json, 'pinned');
  bool get private => strOr(json, 'visibility', 'SPACE') != 'SPACE';
}

class WorkRow {
  WorkRow(this.json);
  final Map<String, dynamic> json;

  bool get editable => boolOf(json, 'editable');

  /// The first line of the task's description, for the short line under its title (nothing when there is none).
  String get summary {
    final d = json['description'];
    if (d is! String) return '';
    for (final line in d.split('\n')) {
      if (line.trim().isNotEmpty) return line.trim();
    }
    return '';
  }

  WorkTask get task => WorkTask(mapOf(json, 'task') ?? const <String, dynamic>{});
}

/// `GET /api/my-work?tab=`: one tab's rows and the count of every tab.
class MyWorkAnswer {
  MyWorkAnswer(this.json);
  final Map<String, dynamic> json;

  String get tab => strOr(json, 'tab', 'today');
  Map<String, int> get counts {
    final c = mapOf(json, 'counts') ?? const <String, dynamic>{};
    return <String, int>{for (final e in c.entries) if (e.value is num) e.key: (e.value as num).toInt()};
  }

  List<WorkRow> get rows => listOfMaps(json, 'rows').map(WorkRow.new).toList(growable: false);

  /// The same answer with one task's done mark changed (my own tick, drawn at once).
  MyWorkAnswer withDone(String taskId, bool done) => MyWorkAnswer(<String, dynamic>{
        ...json,
        'rows': <Object?>[
          for (final r in listOfMaps(json, 'rows'))
            if (strOf(mapOf(r, 'task') ?? const <String, dynamic>{}, 'id') == taskId)
              <String, dynamic>{
                ...r,
                'task': <String, dynamic>{...mapOf(r, 'task')!, 'completedAt': done ? DateTime.now().toUtc().toIso8601String() : null, 'columnDone': done},
              }
            else
              r,
        ],
      });
}

class SheetComment {
  SheetComment(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get author => strOr(json, 'author');
  String get authorId => strOr(json, 'authorId');
  String get body => strOr(json, 'body');
  String get createdAt => strOr(json, 'createdAt');
}

class SheetPerson {
  SheetPerson(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');

  /// The person is of a higher rank: giving them the task is only a request.
  bool get request => boolOf(json, 'request');
}

class AssignRequest {
  AssignRequest(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');

  /// `addressee` (answers it), `owner` (may answer it too), `waiting` (the asker).
  String get mode => strOr(json, 'mode');
  String get fromName => strOr(json, 'fromName');
  String get toName => strOr(json, 'toName');
}

class SheetColumn {
  SheetColumn(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  bool get done => boolOf(json, 'done');
}

class Step {
  Step(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  bool get done => boolOf(json, 'done');
}

/// `GET /api/tasks/[id]/sheet`: the task as its page draws it.
class TaskSheet {
  TaskSheet(this.json);
  final Map<String, dynamic> json;

  Map<String, dynamic> get task => mapOf(json, 'task') ?? const <String, dynamic>{};
  String get id => strOr(task, 'id');
  String get key => strOr(task, 'key');
  String get title => strOr(task, 'title');
  String? get description => strOf(task, 'description');
  String get priority => strOr(task, 'priority', 'NORMAL');
  String get boardName => strOr(task, 'boardName');
  String get columnId => strOr(task, 'columnId');
  String get status => strOr(task, 'status');
  bool get done => strOf(task, 'completedAt') != null || boolOf(task, 'columnDone');
  String? get dueDate => strOf(task, 'dueDate');
  String get creatorName => strOr(task, 'creatorName');

  /// When the task was made (an instant): the line under the title says it, as the site's page does.
  String? get createdAt => strOf(task, 'createdAt');
  List<String> get assigneeIds => listOfStrings(task, 'assigneeIds');
  bool get private => strOr(task, 'visibility', 'SPACE') != 'SPACE';

  /// Pinned by the owner or a space's admin: it comes first in lists (a pin never changes who may open it).
  bool get pinned => boolOf(task, 'pinned');
  List<SheetComment> get comments => listOfMaps(task, 'comments').map(SheetComment.new).toList(growable: false);

  bool get canEdit => boolOf(json, 'canEdit');
  String get viewerId => strOr(json, 'viewerId');
  List<SheetPerson> get members => listOfMaps(json, 'members').map(SheetPerson.new).toList(growable: false);
  List<AssignRequest> get requests => listOfMaps(json, 'assignRequests').map(AssignRequest.new).toList(growable: false);
  List<SheetColumn> get columns => listOfMaps(json, 'columns').map(SheetColumn.new).toList(growable: false);
  bool get remind => boolOf(json, 'remind');
  bool get lockedFields => boolOf(json, 'lockedFields');

  Map<String, dynamic>? get _steps => mapOf(json, 'steps');
  bool get hasSteps => _steps != null;
  List<Step> get steps => _steps == null ? const <Step>[] : listOfMaps(_steps!, 'steps').map(Step.new).toList(growable: false);
  bool get canEditSteps => _steps != null && boolOf(_steps!, 'canEdit');

  /// The names of the people holding the task, in the order the site gave their ids.
  List<String> get assigneeNames {
    final byId = <String, String>{for (final m in members) m.id: m.name};
    return <String>[for (final id in assigneeIds) if (byId[id] != null) byId[id]!];
  }
}

class Reminder {
  Reminder(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  String get dueAt => strOr(json, 'dueAt');
  String get status => strOr(json, 'status', 'PENDING');
  bool get fired => boolOf(json, 'fired');
  String? get taskId => strOf(json, 'taskId');
}

/// `GET /api/instant`: what «مهمة فورية» may offer this person — whether it is on for them (the owner's switch and the person's right), the people of the
/// space they are in to hand it to, and the day the date box starts with (the company's own default, on its clock; `YYYY-MM-DDTHH:mm`). Nothing for a guest.
class InstantInfo {
  const InstantInfo(this.json);
  final Map<String, dynamic> json;

  bool get task => boolOf(json, 'task');
  List<SheetPerson> get people => listOfMaps(json, 'people').map(SheetPerson.new).toList(growable: false);

  /// The company's default due as its wall clock, or null when it chose none.
  String? get defaultDue => strOf(json, 'defaultDue');
}
