import 'package:zaki_workspace/src/net/api_result.dart';

import 'fakes.dart';

Map<String, dynamic> fileJson(String id, String name, {String mime = 'application/pdf', int size = 2048, int version = 1, int versions = 1, String uploader = 'سارة', String uploaderId = 'u2'}) => <String, dynamic>{
      'id': id,
      'familyId': 'fam-$id',
      'name': name,
      'mimeType': mime,
      'size': size,
      'version': version,
      'versions': versions,
      'previewable': mime == 'application/pdf' || mime.startsWith('image/'),
      'uploader': uploader,
      'uploaderId': uploaderId,
      'createdAt': '2026-12-10T10:00:00.000Z',
    };

Map<String, dynamic> notificationJson(String id, String title, {String? body, String? link, String? taskId, bool read = false, String type = 'task_assigned'}) => <String, dynamic>{
      'id': id,
      'type': type,
      'title': title,
      'body': body,
      'linkUrl': link,
      'taskId': taskId,
      'readAt': read ? '2026-12-11T10:00:00.000Z' : null,
      'createdAt': '2026-12-12T08:00:00.000Z',
    };

/// The library and the bell as the site answers them. Built AFTER the others so it answers its own paths first.
class FakeFilesServer {
  FakeFilesServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      final r = await _handle(method, path, query, body);
      if (r != null) return r;
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  List<Map<String, dynamic>> files = <Map<String, dynamic>>[];
  Map<String, dynamic>? storage; // null: Drive takes new files
  ApiFailure? filesFailure;
  final Map<String, Map<String, dynamic>> meta = <String, Map<String, dynamic>>{};
  List<Map<String, dynamic>> notifications = <Map<String, dynamic>>[];
  ApiFailure? notificationsFailure;
  final Map<String, ApiFailure> refuse = <String, ApiFailure>{};
  final List<({String method, String path, Object? body})> writes = <({String method, String path, Object? body})>[];

  List<({String method, String path, Object? body})> wrote(String method, String part) => writes.where((w) => w.method == method && w.path.contains(part)).toList(growable: false);

  Future<ApiResult<Map<String, dynamic>>?> _handle(String method, String path, Map<String, String> query, Object? body) async {
    final mine = path.startsWith('/api/files') || path.startsWith('/api/notifications');
    if (!mine) return null;
    if (method != 'GET') {
      writes.add((method: method, path: path, body: method == 'UPLOAD' ? body : body));
      final refusal = refuse['$method $path'];
      if (refusal != null) return Err<Map<String, dynamic>>(refusal);
    }
    final p = path.split('/');
    if (method == 'GET' && path == '/api/files') {
      if (filesFailure != null) return Err<Map<String, dynamic>>(filesFailure!);
      return Ok(<String, dynamic>{'files': files, 'onDrive': storage == null, 'storage': storage ?? <String, dynamic>{'target': 'drive', 'reason': null}, 'ocr': false, 'space': <String, dynamic>{'id': 's1', 'name': 'المبيعات'}});
    }
    if (method == 'UPLOAD' && path == '/api/files') {
      final name = (body! as Map)['fileName'] as String;
      files = <Map<String, dynamic>>[fileJson('up-${files.length}', name), ...files];
      return const Ok(<String, dynamic>{'ok': true});
    }
    if (method == 'GET' && p.length == 4 && p[2] == 'files') return meta[p[3]] == null ? Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"files.not_found"}')) : Ok(meta[p[3]]!);
    if (method == 'DELETE' && p.length == 4 && p[2] == 'files') {
      files = <Map<String, dynamic>>[for (final f in files) if (f['id'] != p[3]) f];
      return const Ok(<String, dynamic>{'ok': true});
    }
    if (method == 'GET' && path == '/api/notifications') {
      if (notificationsFailure != null) return Err<Map<String, dynamic>>(notificationsFailure!);
      return Ok(<String, dynamic>{'items': notifications, 'unreadCount': notifications.where((n) => n['readAt'] == null).length});
    }
    if (method == 'POST' && path == '/api/notifications/read') {
      final b = body! as Map;
      final ids = b['ids'] is List ? (b['ids'] as List).cast<String>() : null;
      notifications = <Map<String, dynamic>>[for (final n in notifications) b['all'] == true || (ids?.contains(n['id']) ?? false) ? <String, dynamic>{...n, 'readAt': '2026-12-12T09:00:00.000Z'} : n];
      return const Ok(<String, dynamic>{'updated': 1});
    }
    if (method == 'DELETE' && p.length == 4 && p[2] == 'notifications') {
      notifications = <Map<String, dynamic>>[for (final n in notifications) if (n['id'] != p[3]) n];
      return const Ok(<String, dynamic>{'ok': true});
    }
    return null;
  }
}
