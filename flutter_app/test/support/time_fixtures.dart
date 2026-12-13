import 'package:zaki_workspace/src/net/api_result.dart';

import 'fakes.dart';

Map<String, dynamic> entryJson(String id, String taskTitle, {int seconds = 0, bool running = false, bool auto = false, String day = '2026-12-13', String? taskId = 't1'}) => <String, dynamic>{
      'id': id,
      'workspaceId': 's1',
      'userId': 'u1',
      'userName': 'أحمد',
      'taskId': taskId,
      'taskTitle': taskTitle,
      'startedAt': '2026-12-13T09:00:00.000Z',
      'stoppedAt': running ? null : '2026-12-13T10:00:00.000Z',
      'seconds': seconds,
      'note': '',
      'source': 'TIMER',
      'autoStopped': auto,
      'running': running,
      'day': day,
      'canEdit': true,
    };

Map<String, dynamic> reportRowJson(String id, String taskTitle, int seconds, {String day = '2026-12-13', bool auto = false}) => <String, dynamic>{'id': id, 'day': day, 'userId': 'u1', 'userName': 'أحمد', 'workspaceId': 's1', 'projectId': 'p1', 'projectName': 'مشروع الإطلاق', 'taskId': 't1', 'taskKey': 'T-1', 'taskTitle': taskTitle, 'seconds': seconds, 'note': '', 'source': 'TIMER', 'autoStopped': auto};

/// The time doors of the site. Built after the others, so it answers its own paths first.
class FakeTimeServer {
  FakeTimeServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      final r = await _handle(method, path, query, body);
      if (r != null) return r;
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  Map<String, dynamic>? running;
  int todaySeconds = 0;
  List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
  bool featureOff = false;
  bool canTrack = true;
  final List<({String method, String path, Map<String, String> query})> calls = <({String method, String path, Map<String, String> query})>[];

  List<({String method, String path, Map<String, String> query})> wrote(String method, String part) => calls.where((w) => w.method == method && w.path.contains(part)).toList(growable: false);

  Map<String, dynamic> _report(Map<String, String> query) => <String, dynamic>{
        'from': query['from'] ?? '2026-12-06',
        'to': query['to'] ?? '2026-12-12',
        'timeZone': 'Asia/Amman',
        'totalSeconds': rows.fold<int>(0, (a, r) => a + (r['seconds'] as int)),
        'rows': rows,
        'byDay': <Object>[for (final d in <String>{for (final r in rows) r['day'] as String}) <String, dynamic>{'key': d, 'label': d, 'seconds': rows.where((r) => r['day'] == d).fold<int>(0, (a, r) => a + (r['seconds'] as int))}],
        'byProject': <Object>[
          if (rows.isNotEmpty) <String, dynamic>{'key': 'p1', 'label': 'مشروع الإطلاق', 'seconds': rows.fold<int>(0, (a, r) => a + (r['seconds'] as int))},
        ],
      };

  Future<ApiResult<Map<String, dynamic>>?> _handle(String method, String path, Map<String, String> query, Object? body) async {
    final isTaskTime = RegExp(r'^/api/tasks/[^/]+/time(/start)?$').hasMatch(path);
    if (!(path.startsWith('/api/time') || isTaskTime)) return null;
    calls.add((method: method, path: path, query: query));
    if (featureOff) return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"tt.e.not_found"}'));
    final p = path.split('/');
    if (path == '/api/time/me') return Ok(<String, dynamic>{'running': running, 'todaySeconds': todaySeconds, 'serverNow': '2026-12-13T09:05:00.000Z', 'timeZone': 'Asia/Amman'});
    if (path == '/api/time/report') return Ok(_report(query));
    if (path == '/api/time/stop' && method == 'POST') {
      if (running == null) return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"tt.e.not_running"}'));
      todaySeconds += 300;
      running = null;
      return Ok(<String, dynamic>{'entry': <String, dynamic>{}});
    }
    if (p.length == 4 && p[2] == 'time' && method == 'DELETE') {
      rows = <Map<String, dynamic>>[for (final r in rows) if (r['id'] != p[3]) r];
      return Ok(<String, dynamic>{'ok': true});
    }
    if (isTaskTime && method == 'GET') {
      return Ok(<String, dynamic>{'entries': <Object>[], 'totalSeconds': 5400, 'running': running, 'serverNow': '2026-12-13T09:05:00.000Z', 'timeZone': 'Asia/Amman', 'canTrack': canTrack, 'manager': false});
    }
    if (isTaskTime && method == 'POST') {
      final other = running != null && running!['taskId'] != p[3] ? running : null;
      running = entryJson('e-new', 'مهمة ${p[3]}', running: true, taskId: p[3]);
      return Ok(<String, dynamic>{'entry': running, 'stopped': other, 'already': false});
    }
    return null;
  }
}
