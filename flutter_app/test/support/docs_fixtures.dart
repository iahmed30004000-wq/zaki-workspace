import 'package:zaki_workspace/src/net/api_result.dart';

import 'fakes.dart';

Map<String, dynamic> docListJson(String id, String title, {String excerpt = 'مقدمة', bool shared = false, String updatedAt = '2026-12-12T10:00:00.000Z'}) => <String, dynamic>{'id': id, 'title': title, 'excerpt': excerpt, 'version': 1, 'sharedWithPartners': shared, 'updatedAt': updatedAt, 'authorName': 'سارة'};

Map<String, dynamic> docJson(String id, String title, String content, {int version = 1, bool canWrite = true, bool canManage = true, bool shared = false, String? editor}) => <String, dynamic>{'id': id, 'spaceId': 's1', 'title': title, 'content': content, 'version': version, 'sharedWithPartners': shared, 'archived': false, 'canWrite': canWrite, 'canManage': canManage, 'lastEditorName': editor};

/// The documents as the site answers them. Built last, so it answers its own paths first.
class FakeDocsServer {
  FakeDocsServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      final r = await _handle(method, path, query, body);
      if (r != null) return r;
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  String? currentSpaceId = 's1';
  bool canCreate = true;
  final Map<String, Map<String, dynamic>> docs = <String, Map<String, dynamic>>{};
  final Map<String, ApiFailure> refuse = <String, ApiFailure>{};
  final List<({String method, String path, Object? body})> writes = <({String method, String path, Object? body})>[];

  List<({String method, String path, Object? body})> wrote(String method, String part) => writes.where((w) => w.method == method && w.path.contains(part)).toList(growable: false);

  /// Somebody else saves first: the stored document moves on.
  void otherSaves(String id, String content, {String who = 'ليلى'}) {
    final d = docs[id]!;
    docs[id] = <String, dynamic>{...d, 'content': content, 'version': (d['version'] as int) + 1, 'lastEditorName': who};
  }

  Future<ApiResult<Map<String, dynamic>>?> _handle(String method, String path, Map<String, String> query, Object? body) async {
    if (!(path.startsWith('/api/documents') || path == '/api/workspaces')) return null;
    if (method != 'GET') {
      writes.add((method: method, path: path, body: body));
      final refusal = refuse['$method $path'];
      if (refusal != null) return Err<Map<String, dynamic>>(refusal);
    }
    if (path == '/api/workspaces') {
      return Ok(<String, dynamic>{
        'currentSpaceId': currentSpaceId,
        'organizations': <Object>[
          <String, dynamic>{'id': 'o1', 'workspaces': <Object>[<String, dynamic>{'id': 's1', 'name': 'المبيعات'}]},
        ],
      });
    }
    final p = path.split('/');
    if (path == '/api/documents') {
      if (method == 'POST') {
        final b = body! as Map;
        docs['dnew'] = docJson('dnew', b['title'] as String, '');
        return Ok(<String, dynamic>{'document': docs['dnew']});
      }
      return Ok(<String, dynamic>{'documents': <Object>[for (final d in docs.values) docListJson(d['id'] as String, d['title'] as String, shared: d['sharedWithPartners'] == true, updatedAt: (d['updatedAt'] as String?) ?? '2026-12-12T10:00:00.000Z')], 'canCreate': canCreate, 'spaceId': query['spaceId']});
    }
    if (p.length >= 4) {
      final id = p[3];
      final d = docs[id];
      if (d == null) return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"docs.not_found"}'));
      if (p.length == 5 && p[4] == 'share') {
        docs[id] = <String, dynamic>{...d, 'sharedWithPartners': (body! as Map)['shared']};
        return Ok(<String, dynamic>{'document': docs[id]});
      }
      if (method == 'PATCH') {
        final b = body! as Map;
        if (b['version'] != d['version']) return Err<Map<String, dynamic>>(failureOf(409, '{"error":"conflict","message":"docs.conflict"}'));
        docs[id] = <String, dynamic>{...d, 'title': b['title'], 'content': b['content'], 'version': (d['version'] as int) + 1};
        return Ok(<String, dynamic>{'document': docs[id]});
      }
      if (method == 'DELETE') {
        docs.remove(id);
        return Ok(<String, dynamic>{'ok': true});
      }
      return Ok(<String, dynamic>{'document': d});
    }
    return null;
  }
}
