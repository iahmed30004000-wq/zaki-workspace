import '../chat/json.dart';

/// «المشاريع», one project, one board, the timeline, the milestones and «الأهداف» — what the site's doors answer (`/api/work/projects`, `/api/work/projects/[id]`,
/// `/api/work/boards/[id]`, `/api/projects/[id]/timeline|milestones`, `/api/goals`). Every model keeps the server's JSON whole and reads it leniently.

class ProjectRow {
  ProjectRow(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  String? get systemKey => strOf(json, 'systemKey');
  String get status => strOr(json, 'status', 'PLANNING');
  String? get targetDate => strOf(json, 'targetDate');
  int get tasks => intOr(json, 'tasks');
  int get boards => intOr(json, 'boards');
  String? get description => strOf(json, 'description');

  /// When it was made and by whom (the site's card: «أنشأها أحمد · 25 تشرين الثاني 14:30»); an older site sends neither.
  String? get createdAt => strOf(json, 'createdAt');
  String? get createdByName => strOf(json, 'createdByName');
}

/// `GET /api/work/projects`: the projects of the space the person is in; the space's quick-task inbox apart.
class ProjectsAnswer {
  ProjectsAnswer(this.json);
  final Map<String, dynamic> json;

  Map<String, dynamic>? get _space => mapOf(json, 'space');
  String? get spaceId => _space == null ? null : strOf(_space!, 'id');
  String? get spaceName => _space == null ? null : strOf(_space!, 'name');
  List<ProjectRow> get inboxes => listOfMaps(json, 'inboxes').map(ProjectRow.new).toList(growable: false);
  List<ProjectRow> get projects => listOfMaps(json, 'projects').map(ProjectRow.new).toList(growable: false);
  bool get canCreate => boolOf(json, 'canCreate');
}

class BoardRef {
  BoardRef(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  int get tasks => intOr(json, 'tasks');
}

/// `GET /api/work/projects/[id]`: the head, the boards, the progress and what the person may do.
class ProjectAnswer {
  ProjectAnswer(this.json);
  final Map<String, dynamic> json;

  Map<String, dynamic> get _p => mapOf(json, 'project') ?? const <String, dynamic>{};
  String get id => strOr(_p, 'id');
  String get name => strOr(_p, 'name');
  String? get description => strOf(_p, 'description');
  String get status => strOr(_p, 'status', 'PLANNING');
  String? get targetDate => strOf(_p, 'targetDate');
  String get workspaceName => strOr(_p, 'workspaceName');
  List<BoardRef> get boards => listOfMaps(json, 'boards').map(BoardRef.new).toList(growable: false);
  int get open => intOr(mapOf(json, 'progress') ?? const <String, dynamic>{}, 'open');
  int get done => intOr(mapOf(json, 'progress') ?? const <String, dynamic>{}, 'done');
  int get pct => intOr(mapOf(json, 'progress') ?? const <String, dynamic>{}, 'pct');
  Map<String, dynamic> get _access => mapOf(json, 'access') ?? const <String, dynamic>{};
  bool get canEdit => boolOf(_access, 'canEdit');
  bool get milestonesOn => boolOf(_access, 'milestonesOn');
  bool get canEditMilestones => boolOf(_access, 'canEditMilestones');
}

class BoardColumn {
  BoardColumn(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');

  /// The site's hex («#3b82f6»); the screen turns it into a colour.
  String? get color => strOf(json, 'color');
  bool get done => boolOf(json, 'done');
}

class BoardCard {
  BoardCard(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get key => strOr(json, 'key');
  String get title => strOr(json, 'title');
  String get priority => strOr(json, 'priority', 'NORMAL');
  String get columnId => strOr(json, 'columnId');
  String? get dueDate => strOf(json, 'dueDate');
  bool get completed => boolOf(json, 'completed');
  bool get pinned => boolOf(json, 'pinned');
  int get commentCount => intOr(json, 'commentCount');
  List<String> get assigneeNames => listOfStrings(json, 'assigneeNames');
  String? get assigneeName => mapOf(json, 'assignee') == null ? null : strOf(mapOf(json, 'assignee')!, 'name');
  List<Map<String, dynamic>> get labels => listOfMaps(json, 'labels');

  /// Who made it and when, as the site says it in the company's time zone (`createdBy`, `createdText` — «25 تشرين الثاني 14:30»).
  String? get createdBy => strOf(json, 'createdBy');
  String? get createdText => strOf(json, 'createdText');
  int get stepsDone => intOr(mapOf(json, 'steps') ?? const <String, dynamic>{}, 'done');
  int get stepsTotal => intOr(mapOf(json, 'steps') ?? const <String, dynamic>{}, 'total');

  BoardCard copyWith({String? columnId, bool? completed}) => BoardCard(<String, dynamic>{...json, 'columnId': ?columnId, 'completed': ?completed});
}

/// `GET /api/work/boards/[id]`: the columns and the cards in the board's order (the order of the list IS the order on screen).
class BoardAnswer {
  BoardAnswer(this.json);
  final Map<String, dynamic> json;

  Map<String, dynamic> get _b => mapOf(json, 'board') ?? const <String, dynamic>{};
  String get id => strOr(_b, 'id');
  String get name => strOr(_b, 'name');
  String get workspaceId => strOr(_b, 'workspaceId');
  String get projectId => strOr(_b, 'projectId');
  String get projectName => strOr(_b, 'projectName');
  List<BoardColumn> get columns => listOfMaps(json, 'columns').map(BoardColumn.new).toList(growable: false);
  List<BoardCard> get cards => listOfMaps(json, 'tasks').map(BoardCard.new).toList(growable: false);
  bool get canEdit => boolOf(json, 'canEdit');

  /// The same board with other cards (a drag drawn before the site answers).
  BoardAnswer withCards(List<BoardCard> cards) => BoardAnswer(<String, dynamic>{...json, 'tasks': <Object?>[for (final c in cards) c.json]});
}

class TimelineTask {
  TimelineTask(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  String? get start => strOf(json, 'start');
  String? get end => strOf(json, 'end');
  bool get done => boolOf(json, 'done');
  String? get assignee => strOf(json, 'assignee');
}

class TimelineAnswer {
  TimelineAnswer(this.json);
  final Map<String, dynamic> json;

  List<TimelineTask> get tasks => listOfMaps(json, 'tasks').map(TimelineTask.new).toList(growable: false);
  List<Milestone> get milestones => listOfMaps(json, 'milestones').map(Milestone.new).toList(growable: false);
  List<Map<String, dynamic>> get undated => listOfMaps(json, 'undated');
}

class Milestone {
  Milestone(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  String get status => strOr(json, 'status', 'OPEN');
  bool get done => status == 'COMPLETED';
  String? get targetDate => strOf(json, 'targetDate') ?? strOf(json, 'date');
  bool get overdue => boolOf(json, 'overdue');
  int get openTasks => intOr(json, 'openTasks');
}

class KeyResult {
  KeyResult(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  double get percent => json['percent'] is num ? (json['percent'] as num).toDouble() : 0;
}

class Goal {
  Goal(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  String get period => strOr(json, 'period', 'WEEKLY');
  double get progress => json['progress'] is num ? (json['progress'] as num).toDouble() : 0;
  bool get fromKeyResults => boolOf(json, 'fromKeyResults');
  String? get ownerName => strOf(json, 'ownerName');
  bool get canEdit => boolOf(json, 'canEdit');
  List<KeyResult> get keyResults => listOfMaps(json, 'keyResults').map(KeyResult.new).toList(growable: false);
}

class GoalsAnswer {
  GoalsAnswer(this.json);
  final Map<String, dynamic> json;

  List<Goal> get goals => listOfMaps(json, 'goals').map(Goal.new).toList(growable: false);
}
