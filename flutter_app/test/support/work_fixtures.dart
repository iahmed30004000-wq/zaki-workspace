import 'dart:async';

import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';

import 'fakes.dart';

Map<String, dynamic> todayTask(String id, String title, {String due = 'اليوم', String project = 'مشروع المبيعات', String priority = 'NORMAL', bool editable = true}) => <String, dynamic>{
      'id': id,
      'title': title,
      'projectId': 'p1',
      'projectName': project,
      'priority': priority,
      // the site's word for the priority (`enumLabel`), the same the app's dictionary holds
      'priorityLabel': tr('priority.$priority'),
      'dueLabel': due,
      'editable': editable,
    };

/// `GET /api/today` as the site answers it (the parts the phone draws).
Map<String, dynamic> todayJson({
  List<Map<String, dynamic>> overdue = const <Map<String, dynamic>>[],
  List<Map<String, dynamic>> today = const <Map<String, dynamic>>[],
  List<Map<String, dynamic>> later = const <Map<String, dynamic>>[],
  int doneToday = 0,
  Map<String, dynamic>? quickAdd,
  Map<String, dynamic>? waiting,
  Map<String, dynamic>? mentions,
  List<Map<String, dynamic>> followUps = const <Map<String, dynamic>>[],
  List<Map<String, dynamic>> pinned = const <Map<String, dynamic>>[],
  bool remindersOn = false,
  bool hasSpaces = true,
  String firstName = 'أحمد',
}) {
  final first = overdue.isNotEmpty ? overdue.first : (today.isNotEmpty ? today.first : null);
  return <String, dynamic>{
    'space': <String, dynamic>{'id': 's1', 'name': 'المبيعات', 'kind': 'STANDARD'},
    'today': <String, dynamic>{
      'greeting': <String, dynamic>{'period': 'morning', 'firstName': firstName},
      'dateLabel': 'السبت 12 كانون الأول',
      'hasSpaces': hasSpaces,
      'isExternal': false,
      'tasks': <String, dynamic>{
        'overdue': overdue,
        'today': today,
        'later': later,
        'counts': <String, dynamic>{'open': overdue.length + today.length + later.length, 'overdue': overdue.length, 'today': today.length, 'later': later.length, 'doneToday': doneToday},
      },
      'projects': <Object>[],
      'quickAdd': quickAdd,
    },
    'mission': first,
    'dashboard': <String, dynamic>{
      'mine': <String, dynamic>{'open': 3, 'overdue': 1, 'dueToday': 2, 'doneWeek': 4, 'weekTotal': 9, 'percent': 44},
      'unreadChat': 0,
    },
    'waiting': waiting,
    'mentions': mentions,
    'followUps': followUps,
    'pinned': pinned,
    'bySpace': null,
    'cards': <String, dynamic>{'reminders': remindersOn, 'time': false, 'checkins': false},
  };
}

Map<String, dynamic> quickAddJson({int targets = 1}) => <String, dynamic>{
      'assigneeId': 'u1',
      'targets': <Object>[
        for (var i = 1; i <= targets; i++) <String, dynamic>{'projectId': 'p$i', 'projectName': 'مشروع $i', 'workspaceId': 's1', 'workspaceName': 'المبيعات', 'boardId': 'b$i'},
      ],
      'dueToday': '2026-12-12T10:00:00.000Z',
      'dueTomorrow': '2026-12-13T10:00:00.000Z',
    };

Map<String, dynamic> workRow(String id, String title, {String? due, bool done = false, bool editable = true, String priority = 'NORMAL', List<String> names = const <String>['أحمد'], String? description}) => <String, dynamic>{
      'editable': editable,
      'description': ?description,
      'task': <String, dynamic>{
        'id': id,
        'key': 'T-$id',
        'title': title,
        'priority': priority,
        'dueDate': due,
        'completedAt': done ? '2026-12-11T10:00:00.000Z' : null,
        'columnId': 'c1',
        'columnName': 'قيد التنفيذ',
        'columnDone': done,
        'columnStage': 'DOING',
        'workspaceId': 's1',
        'projectId': 'p1',
        'projectName': 'مشروع المبيعات',
        'assigneeIds': <String>['u1'],
        'assigneeNames': names,
        'visibility': 'SPACE',
        'pinned': false,
      },
    };

Map<String, dynamic> myWorkJson(String tab, List<Map<String, dynamic>> rows, {Map<String, int>? counts}) => <String, dynamic>{
      'tab': tab,
      'space': <String, dynamic>{'id': 's1', 'name': 'المبيعات'},
      'counts': counts ?? <String, dynamic>{'today': 2, 'overdue': 1, 'upcoming': 0, 'mine': 3, 'created': 0, 'completed': 1},
      'rows': rows,
    };

Map<String, dynamic> sheetJson(
  String id, {
  String title = 'جهّز العرض',
  String priority = 'NORMAL',
  String? due,
  bool canEdit = true,
  bool done = false,
  List<Map<String, dynamic>> comments = const <Map<String, dynamic>>[],
  List<Map<String, dynamic>> requests = const <Map<String, dynamic>>[],
  bool steps = true,
  String? description = 'وصف قصير',
  List<String> assignees = const <String>['u1'],
  String? createdAt,
  String board = 'اللوحة',
}) =>
    <String, dynamic>{
      'task': <String, dynamic>{
        'id': id,
        'number': 7,
        'key': 'ZK-7',
        'title': title,
        'description': description,
        'priority': priority,
        'type': 'TASK',
        'workspaceId': 's1',
        'projectId': 'p1',
        'boardId': 'b1',
        'boardName': board,
        'columnId': 'c1',
        'status': 'قيد التنفيذ',
        'columnDone': done,
        'dueDate': due,
        'completedAt': done ? '2026-12-11T10:00:00.000Z' : null,
        'creatorId': 'u2',
        'creatorName': 'سارة',
        'createdAt': ?createdAt,
        'visibility': 'SPACE',
        'assigneeId': assignees.isEmpty ? null : assignees.first,
        'assigneeName': null,
        'assigneeIds': assignees,
        'pinned': false,
        'comments': <Object>[...comments],
      },
      'canEdit': canEdit,
      'viewerId': 'u1',
      'members': <Object>[
        <String, dynamic>{'id': 'u1', 'name': 'أحمد', 'request': false},
        <String, dynamic>{'id': 'u3', 'name': 'ليلى', 'request': false},
        <String, dynamic>{'id': 'u9', 'name': 'المدير', 'request': true},
      ],
      'assignRequests': <Object>[...requests],
      'columns': <Object>[
        <String, dynamic>{'id': 'c1', 'name': 'قيد التنفيذ', 'done': false, 'stage': 'DOING'},
        <String, dynamic>{'id': 'c2', 'name': 'منتهي', 'done': true, 'stage': 'DONE'},
      ],
      'steps': steps
          ? <String, dynamic>{
              'steps': <Object>[
                <String, dynamic>{'id': 'st1', 'title': 'اكتب المسودة', 'done': false},
                <String, dynamic>{'id': 'st2', 'title': 'راجعها', 'done': true},
              ],
              'progress': <String, dynamic>{'done': 1, 'total': 2},
              'canEdit': canEdit,
            }
          : null,
      'remind': true,
      'lockedFields': false,
    };

/// A scripted copy of the site's work doors, on top of the scripted chat: «اليوم», «مهامي», one task and its writes. Every write is recorded in [writes].
class FakeWorkServer {
  FakeWorkServer(this.api) {
    final chat = api.server;
    api.server = (method, path, query, body) async {
      final r = await _handle(method, path, query, body);
      if (r != null) return r;
      if (chat == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return chat(method, path, query, body);
    };
  }

  final FakeApi api;
  Map<String, dynamic> today = todayJson();
  ApiFailure? todayFailure;
  final Map<String, Map<String, dynamic>> myWork = <String, Map<String, dynamic>>{};
  ApiFailure? myWorkFailure;
  final Map<String, Map<String, dynamic>> sheets = <String, Map<String, dynamic>>{};
  List<Map<String, dynamic>> reminders = <Map<String, dynamic>>[];

  /// The owner's `control-panel/home` (null: the site answers «not found», as to anybody else) and the people dock's `presence` (null: closed).
  Map<String, dynamic>? companyHome;
  Map<String, dynamic>? presence;

  /// Refusals by `METHOD path`, answered once and kept until a test clears them.
  final Map<String, ApiFailure> refuse = <String, ApiFailure>{};

  /// A slow network: while set, every write waits for it before the site answers (the page shows that a write is on its way).
  Completer<void>? hold;

  /// A slow first read: while set, a task's sheet waits for it before the site answers (the page shows its loading note meanwhile).
  Completer<void>? holdSheet;

  /// `GET /api/instant` as the site answers it: nothing offered until a test says so.
  Map<String, dynamic> instant = <String, dynamic>{'task': false, 'ticket': false, 'space': null, 'people': <Object>[], 'defaultDue': null};

  /// A person of a higher rank: giving them the task answers with a request instead of an assignment.
  final Set<String> higher = <String>{'u9'};

  final List<({String method, String path, Object? body})> writes = <({String method, String path, Object? body})>[];
  final List<String> myWorkTabsAsked = <String>[];

  List<({String method, String path, Object? body})> wrote(String method, String pathPart) => writes.where((w) => w.method == method && w.path.contains(pathPart)).toList(growable: false);

  Map<String, dynamic> _task(String id) => (sheets[id]!['task'] as Map<String, dynamic>);

  Future<ApiResult<Map<String, dynamic>>?> _handle(String method, String path, Map<String, String> query, Object? body) async {
    if (!path.startsWith('/api/instant') && !path.startsWith('/api/today') && !path.startsWith('/api/my-work') && !path.startsWith('/api/tasks') && !path.startsWith('/api/reminders') && path != '/api/control-panel/home' && path != '/api/presence') return null;
    if (method != 'GET') {
      writes.add((method: method, path: path, body: body));
      final slow = hold;
      if (slow != null) await slow.future;
      final refusal = refuse['$method $path'];
      if (refusal != null) return Err<Map<String, dynamic>>(refusal);
    }
    final p = path.split('/'); // ['', 'api', 'tasks', id, rest...]
    if (method == 'GET' && path == '/api/instant') return Ok(instant);
    if (method == 'POST' && path == '/api/instant/task') {
      final ids = (body is Map ? body['assigneeIds'] : null) as List? ?? const <Object>[];
      return Ok(<String, dynamic>{'task': <String, dynamic>{'id': 'i1', if (ids.any((x) => higher.contains(x))) 'requested': true}});
    }
    if (method == 'GET' && path == '/api/today') return todayFailure != null ? Err<Map<String, dynamic>>(todayFailure!) : Ok(today);
    if (method == 'GET' && path == '/api/my-work') {
      final tab = query['tab'] ?? 'today';
      myWorkTabsAsked.add(tab);
      if (myWorkFailure != null) return Err<Map<String, dynamic>>(myWorkFailure!);
      return Ok(myWork[tab] ?? myWorkJson(tab, <Map<String, dynamic>>[]));
    }
    if (method == 'GET' && path == '/api/control-panel/home') return companyHome == null ? Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"error.not_found"}')) : Ok(companyHome!);
    if (method == 'GET' && path == '/api/presence') return presence == null ? Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"error.not_found"}')) : Ok(presence!);
    if (method == 'GET' && path == '/api/reminders') return Ok(<String, dynamic>{'reminders': reminders, 'timeZone': 'Asia/Amman'});
    if (method == 'POST' && path == '/api/reminders') {
      reminders = <Map<String, dynamic>>[...reminders, <String, dynamic>{'id': 'r-new', 'title': (body as Map)['title'], 'dueAt': body['dueAt'], 'status': 'PENDING', 'fired': false, 'taskId': body['taskId']}];
      return const Ok(<String, dynamic>{'reminder': <String, dynamic>{'id': 'r-new'}});
    }
    if (method == 'DELETE' && p.length == 4 && p[2] == 'reminders') {
      reminders = <Map<String, dynamic>>[for (final r in reminders) if (r['id'] != p[3]) r];
      return const Ok(<String, dynamic>{'ok': true});
    }
    if (method == 'POST' && path == '/api/tasks') return const Ok(<String, dynamic>{'task': <String, dynamic>{'id': 'new1'}});
    if (p.length < 4 || p[2] != 'tasks') return null;
    final id = p[3];
    if (method == 'GET' && p.length == 5 && p[4] == 'sheet') {
      final slow = holdSheet;
      if (slow != null) await slow.future;
      return sheets[id] == null ? Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"task.not_found"}')) : Ok(sheets[id]!);
    }
    if (sheets[id] == null && !(p.length == 5 && p[4] == 'complete')) return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"task.not_found"}'));
    final rest = p.length > 4 ? p.sublist(4).join('/') : '';
    final b = body is Map ? body : const <String, Object?>{};
    switch ('$method $rest') {
      case 'POST complete':
        final on = b['complete'] == true;
        if (sheets[id] != null) {
          _task(id)['completedAt'] = on ? '2026-12-12T09:00:00.000Z' : null;
          _task(id)['columnDone'] = on;
        }
        return const Ok(<String, dynamic>{'task': <String, dynamic>{'id': 't'}});
      case 'POST move':
        _task(id)['columnId'] = b['columnId'];
        _task(id)['status'] = b['columnId'] == 'c2' ? 'منتهي' : 'قيد التنفيذ';
        return const Ok(<String, dynamic>{'task': <String, dynamic>{'id': 't'}});
      case 'PATCH ':
        final ids = b['assigneeIds'];
        if (ids is List && ids.any((x) => higher.contains(x))) {
          return Ok(<String, dynamic>{'task': <String, dynamic>{'id': id, 'assignRequest': <String, dynamic>{'id': 'rq1', 'toUserId': 'u9'}, 'coRequests': <Object>[]}});
        }
        for (final k in <String>['title', 'description', 'priority', 'dueDate', 'assigneeIds', 'visibility']) {
          if (b.containsKey(k)) _task(id)[k] = b[k];
        }
        return Ok(<String, dynamic>{'task': <String, dynamic>{'id': id}});
      case 'POST pin':
        _task(id)['pinned'] = b['pinned'];
        return Ok(<String, dynamic>{'task': <String, dynamic>{'id': id}});
      case 'POST steps':
        final steps = (sheets[id]!['steps'] as Map<String, dynamic>)['steps'] as List;
        steps.add(<String, dynamic>{'id': 'st${steps.length + 1}', 'title': b['title'], 'done': false});
        return const Ok(<String, dynamic>{'step': <String, dynamic>{}});
      case 'POST comments':
        // the newest first, as the site's sheet orders them (src/server/services/task-sheet.ts: comments by createdAt desc)
        (_task(id)['comments'] as List).insert(0, <String, dynamic>{'id': 'cm${(_task(id)['comments'] as List).length + 1}', 'author': 'أحمد', 'authorId': 'u1', 'body': b['body'], 'createdAt': '2026-12-12T09:00:00.000Z'});
        return const Ok(<String, dynamic>{'comment': <String, dynamic>{}});
      case 'POST request/accept':
      case 'POST request/return':
        (sheets[id]!['assignRequests'] as List).clear();
        return const Ok(<String, dynamic>{'ok': true});
    }
    if (method == 'PATCH' && rest.startsWith('steps/')) {
      final steps = (sheets[id]!['steps'] as Map<String, dynamic>)['steps'] as List;
      for (final s in steps) {
        if (s is Map<String, dynamic> && s['id'] == rest.substring(6)) s['done'] = b['done'];
      }
      return const Ok(<String, dynamic>{'step': <String, dynamic>{}});
    }
    if (method == 'DELETE' && rest.startsWith('steps/')) {
      ((sheets[id]!['steps'] as Map<String, dynamic>)['steps'] as List).removeWhere((s) => s is Map && s['id'] == rest.substring(6));
      return const Ok(<String, dynamic>{'ok': true});
    }
    if (method == 'DELETE' && rest.startsWith('comments/')) {
      (_task(id)['comments'] as List).removeWhere((s) => s is Map && s['id'] == rest.substring(9));
      return const Ok(<String, dynamic>{'ok': true});
    }
    return null;
  }
}
