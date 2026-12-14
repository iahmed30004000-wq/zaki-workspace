import 'dart:async';

import 'package:zaki_workspace/src/net/api_result.dart';

import 'fakes.dart';

Map<String, dynamic> projectRowJson(String id, String name, {String status = 'ACTIVE', int tasks = 4, int boards = 1, String? target, String? description, String? createdAt, String? createdByName}) => <String, dynamic>{
      'id': id,
      'name': name,
      'systemKey': null,
      'status': status,
      'targetDate': target,
      'tasks': tasks,
      'boards': boards,
      'description': ?description,
      'createdAt': ?createdAt,
      'createdByName': ?createdByName,
    };

Map<String, dynamic> projectsJson({List<Map<String, dynamic>> projects = const <Map<String, dynamic>>[], List<Map<String, dynamic>> inboxes = const <Map<String, dynamic>>[], bool canCreate = true, bool hasSpace = true}) => <String, dynamic>{
      'space': hasSpace ? <String, dynamic>{'id': 's1', 'name': 'المبيعات'} : null,
      'inboxes': inboxes,
      'projects': projects,
      'canCreate': canCreate,
    };

Map<String, dynamic> projectJson(String id, String name, {String status = 'ACTIVE', bool canEdit = true, bool milestonesOn = true, List<Map<String, dynamic>> boards = const <Map<String, dynamic>>[], String? description, String? target}) => <String, dynamic>{
      'project': <String, dynamic>{'id': id, 'name': name, 'description': description, 'status': status, 'targetDate': target, 'workspaceName': 'المبيعات'},
      'boards': boards,
      'progress': <String, dynamic>{'open': 3, 'done': 1, 'pct': 25},
      'access': <String, dynamic>{'canEdit': canEdit, 'milestonesOn': milestonesOn, 'canEditMilestones': canEdit},
    };

Map<String, dynamic> columnJson(String id, String name, {bool done = false, String color = '#3b82f6'}) => <String, dynamic>{'id': id, 'name': name, 'color': color, 'done': done};

Map<String, dynamic> cardJson(
  String id,
  String title,
  String columnId, {
  bool completed = false,
  String priority = 'NORMAL',
  String? due,
  bool pinned = false,
  int comments = 0,
  int stepsDone = 0,
  int stepsTotal = 0,
  List<String> assignees = const <String>['أحمد'],
  List<Map<String, dynamic>> labels = const <Map<String, dynamic>>[],
  String? createdBy,
  String? createdText,
}) =>
    <String, dynamic>{
      'id': id,
      'key': 'T-$id',
      'title': title,
      'priority': priority,
      'columnId': columnId,
      'dueDate': due,
      'completed': completed,
      'pinned': pinned,
      'commentCount': comments,
      'assigneeNames': assignees,
      'labels': labels,
      'steps': <String, dynamic>{'done': stepsDone, 'total': stepsTotal},
      'createdBy': ?createdBy,
      'createdText': ?createdText,
    };

Map<String, dynamic> boardJson(String id, String name, {required List<Map<String, dynamic>> columns, required List<Map<String, dynamic>> cards, bool canEdit = true}) => <String, dynamic>{
      'board': <String, dynamic>{'id': id, 'name': name, 'workspaceId': 's1', 'projectId': 'p1', 'projectName': 'مشروع المبيعات'},
      'columns': columns,
      'tasks': cards,
      'canEdit': canEdit,
    };

/// «المشاريع», one project, one board and «الأهداف» as the site answers them. Built AFTER the work server so it answers the board's own `/api/tasks` calls first.
class FakeProjectsServer {
  FakeProjectsServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      final r = await _handle(method, path, query, body);
      if (r != null) return r;
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  Map<String, dynamic> projects = projectsJson();
  final Map<String, Map<String, dynamic>> project = <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> boards = <String, Map<String, dynamic>>{};
  Map<String, dynamic> timeline = <String, dynamic>{'tasks': <Object>[], 'milestones': <Object>[], 'undated': <Object>[]};
  List<Map<String, dynamic>> milestones = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> goals = <Map<String, dynamic>>[];
  ApiFailure? projectsFailure;

  /// A slow first read: while set, a project's page waits for it before the site answers (the page shows its loading note meanwhile).
  Completer<void>? holdProject;
  final Map<String, ApiFailure> refuse = <String, ApiFailure>{};
  final List<({String method, String path, Object? body})> writes = <({String method, String path, Object? body})>[];

  List<({String method, String path, Object? body})> wrote(String method, String part) => writes.where((w) => w.method == method && w.path.contains(part)).toList(growable: false);

  Future<ApiResult<Map<String, dynamic>>?> _handle(String method, String path, Map<String, String> query, Object? body) async {
    if (method != 'GET') {
      final mine = path == '/api/projects' || path == '/api/boards' || path.startsWith('/api/boards/') || path.startsWith('/api/milestones/') || path.startsWith('/api/goals/') || (path.startsWith('/api/projects/') && path.endsWith('/milestones')) || (path.startsWith('/api/tasks/') && path.endsWith('/move')) || (path == '/api/tasks' && body is Map && body['columnId'] != null);
      if (!mine) return null;
      writes.add((method: method, path: path, body: body));
      final refusal = refuse['$method $path'];
      if (refusal != null) return Err<Map<String, dynamic>>(refusal);
    }
    final p = path.split('/');
    if (method == 'GET' && path == '/api/work/projects') return projectsFailure != null ? Err<Map<String, dynamic>>(projectsFailure!) : Ok(projects);
    if (method == 'GET' && p.length == 5 && p[3] == 'projects' && p[2] == 'work') {
      final slow = holdProject;
      if (slow != null) await slow.future;
    }
    if (method == 'GET' && p.length == 5 && p[3] == 'projects' && p[2] == 'work') return project[p[4]] == null ? Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"project.not_found"}')) : Ok(project[p[4]]!);
    if (method == 'GET' && p.length == 5 && p[2] == 'work' && p[3] == 'boards') return boards[p[4]] == null ? Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"board.not_found"}')) : Ok(boards[p[4]]!);
    if (method == 'GET' && path.endsWith('/timeline')) return Ok(timeline);
    if (method == 'GET' && path.endsWith('/milestones')) return Ok(<String, dynamic>{'milestones': milestones});
    if (method == 'GET' && path == '/api/goals') return Ok(<String, dynamic>{'goals': goals});
    if (method == 'POST' && path == '/api/projects') return const Ok(<String, dynamic>{'project': <String, dynamic>{'id': 'pnew'}});
    if (method == 'POST' && path == '/api/boards') return const Ok(<String, dynamic>{'board': <String, dynamic>{'id': 'bnew'}});
    if (method == 'POST' && path.endsWith('/move')) {
      final id = p[3];
      final b = body! as Map;
      for (final entry in boards.values) {
        final cards = <Map<String, dynamic>>[...(entry['tasks'] as List).cast<Map<String, dynamic>>()];
        final i = cards.indexWhere((c) => c['id'] == id);
        if (i < 0) continue;
        final card = <String, dynamic>{...cards.removeAt(i), 'columnId': b['columnId']};
        final inColumn = <int>[for (var k = 0; k < cards.length; k++) if (cards[k]['columnId'] == b['columnId']) k];
        final at = b['index'] is int && (b['index'] as int) < inColumn.length ? inColumn[b['index'] as int] : cards.length;
        cards.insert(at, card);
        entry['tasks'] = cards;
      }
      return const Ok(<String, dynamic>{'ok': true});
    }
    if (method == 'POST' && path == '/api/tasks') return const Ok(<String, dynamic>{'task': <String, dynamic>{'id': 'newcard'}});
    return const Ok(<String, dynamic>{'ok': true});
  }
}
