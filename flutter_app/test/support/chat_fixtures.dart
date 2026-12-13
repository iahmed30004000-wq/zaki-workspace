import 'package:zaki_workspace/src/net/api_result.dart';

import 'fakes.dart';

Map<String, dynamic> msg(String id, {String body = 'مرحبا', String author = 'u2', String name = 'سارة', bool mine = false, String at = '2026-12-10T10:00:00.000Z', String? clientId, String? status, Map<String, dynamic>? extra}) =>
    <String, dynamic>{
      'id': id,
      'kind': 'TEXT',
      'body': body,
      'deleted': false,
      'edited': false,
      'pinned': false,
      'mine': mine,
      'authorId': mine ? 'u1' : author,
      'authorName': mine ? 'أحمد' : name,
      'createdAt': at,
      'clientId': clientId,
      'status': status,
      'attachments': <Object>[],
      'reactions': <Object>[],
      ...?extra,
    };

Map<String, dynamic> row(String id, {String kind = 'DM', String title = 'سارة', int unread = 0, String? lastBody = 'مرحبا', String at = '2026-12-10T10:00:00.000Z', bool mine = false, bool pinned = false, bool muted = false, bool archived = false, int mentions = 0, bool markedUnread = false, String? spaceId}) =>
    <String, dynamic>{
      'id': id,
      'kind': kind,
      'title': title,
      'unread': unread,
      'mentionsUnread': mentions,
      'muted': muted,
      'pinnedByMe': pinned,
      'archivedByMe': archived,
      'markedUnread': markedUnread,
      if (spaceId != null) 'space': <String, dynamic>{'id': spaceId, 'name': 'مساحة'},
      if (lastBody != null) 'lastMessage': <String, dynamic>{'id': 'last-$id', 'authorName': mine ? 'أحمد' : 'سارة', 'preview': lastBody, 'kind': 'TEXT', 'at': at, 'mine': mine},
    };

/// A scripted copy of the site's chat: the list, the headers, the messages of every conversation, sends that are idempotent by `clientId`, and a switch to cut the
/// network. Every call is recorded in `api.calls`.
class FakeChatServer {
  FakeChatServer(this.api) {
    api.server = _handle;
  }

  final FakeApi api;
  bool offline = false;

  /// Cut the connection AFTER the server took the message: the phone never hears the answer (the case idempotency exists for).
  bool dropAnswerOfNextSend = false;
  List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
  final Map<String, List<Map<String, dynamic>>> messages = <String, List<Map<String, dynamic>>>{};
  final Map<String, Map<String, dynamic>> headers = <String, Map<String, dynamic>>{};
  final Map<String, ApiFailure> sendRefusal = <String, ApiFailure>{};
  final List<Map<String, dynamic>> stored = <Map<String, dynamic>>[];
  final List<String> readMarks = <String>[];
  int syncCursor = 100;
  Map<String, dynamic>? gifsAnswer;
  ApiFailure? gifSendRefusal;
  final List<Map<String, Object?>> gifSends = <Map<String, Object?>>[];

  /// Uploads the server holds, by id (an upload nobody claimed yet).
  final Map<String, Map<String, dynamic>> uploadsHeld = <String, Map<String, dynamic>>{};
  int uploadCount = 0;

  /// Cut the connection during the next N uploads (they never reach the server).
  int failUploads = 0;
  ApiFailure? uploadRefusal;

  /// The ids that count as expired when a message claims them (the server's one-day rule).
  final Set<String> expiredUploads = <String>{};
  final List<Map<String, Object?>> sendBodies = <Map<String, Object?>>[];
  Map<String, dynamic>? nextSync;
  int _n = 0;

  Map<String, dynamic> header(String id, {String kind = 'DM', String title = 'سارة', bool canPost = true, bool closed = false, bool canJoin = false, bool oversight = false}) =>
      headers[id] = <String, dynamic>{'id': id, 'kind': kind, 'title': title, 'closed': closed, 'memberCount': 3, 'me': <String, dynamic>{'canPost': canPost, 'canJoin': canJoin, 'oversight': oversight}};

  Future<ApiResult<Map<String, dynamic>>> _handle(String method, String path, Map<String, String> query, Object? body) async {
    if (offline) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
    final p = path.split('/');
    if (method == 'GET' && path == '/api/chat/list') return Ok(<String, dynamic>{'scope': 'all', 'rows': rows, 'personal': true});
    if (method == 'GET' && path == '/api/me/chat-prefs') return const Ok(<String, dynamic>{'foldersOn': false});
    if (method == 'GET' && path == '/api/chat/sync') {
      final answer = nextSync ?? <String, dynamic>{'cursor': '$syncCursor', 'messages': <Object>[], 'reads': <Object>[], 'delivered': <Object>[], 'rows': <Object>[], 'removed': <Object>[]};
      nextSync = null;
      return Ok(answer);
    }
    if (method == 'GET' && path == '/api/chat/gifs') return gifsAnswer == null ? Err<Map<String, dynamic>>(failureOf(500, '{"error":"internal"}')) : Ok(gifsAnswer!);
    if (method == 'POST' && path == '/api/chat/gifs/send') {
      final b = body as Map<String, Object?>;
      if (gifSendRefusal != null) return Err<Map<String, dynamic>>(gifSendRefusal!);
      gifSends.add(b);
      _n++;
      final m = msg('srv$_n', body: '', mine: true, clientId: b['clientId'] as String?, status: 'sent', at: '2026-12-10T12:${(10 + _n).toString().padLeft(2, '0')}:00.000Z', extra: <String, dynamic>{
        'attachments': <Object>[<String, dynamic>{'id': 'gifatt$_n', 'kind': 'IMAGE', 'name': 'x.gif', 'mime': 'image/gif', 'size': 10, 'width': 100, 'height': 100, 'url': '/api/chat/attachments/gifatt$_n'}],
      });
      (messages[b['conversationId'] as String] ??= <Map<String, dynamic>>[]).add(m);
      return Ok(m);
    }
    if (method == 'UPLOAD' && path == '/api/chat/uploads') {
      if (failUploads > 0) {
        failUploads--;
        return Err<Map<String, dynamic>>(offlineFailure('appshell.net.slow'));
      }
      if (uploadRefusal != null) return Err<Map<String, dynamic>>(uploadRefusal!);
      final b = body as Map<String, Object?>;
      uploadCount++;
      final kind = query['kind'] ?? 'FILE';
      final held = <String, dynamic>{
        'id': 'up$uploadCount',
        'kind': kind == 'VOICE' ? 'AUDIO' : (kind == 'VIDEO_NOTE' ? 'VIDEO' : kind),
        'name': b['fileName'],
        'mime': kind == 'IMAGE' ? 'image/jpeg' : 'application/octet-stream',
        'size': 10,
        'url': '/api/chat/attachments/up$uploadCount',
        if (query['durationMs'] != null) 'durationMs': int.parse(query['durationMs']!),
      };
      uploadsHeld[held['id'] as String] = held;
      return Ok(<String, dynamic>{...held, 'sent': query});
    }
    if (p.length >= 6 && p[3] == 'conversations') {
      final id = p[4];
      final tail = p[5];
      if (method == 'GET' && tail == 'header') {
        final h = headers[id];
        return h == null ? Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found"}')) : Ok(h);
      }
      if (method == 'GET' && tail == 'messages') {
        final all = messages[id];
        if (all == null) return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found"}'));
        var list = all;
        if (query['after'] != null) {
          final i = all.indexWhere((m) => m['id'] == query['after']);
          list = i < 0 ? all : all.sublist(i + 1);
        } else if (query['before'] != null) {
          final i = all.indexWhere((m) => m['id'] == query['before']);
          list = i < 0 ? all : all.sublist(0, i);
        }
        final limit = int.tryParse(query['limit'] ?? '') ?? 50;
        final taking = query['after'] != null ? list.take(limit).toList() : (list.length > limit ? list.sublist(list.length - limit) : list);
        final hasOlder = query['after'] == null && list.length > taking.length;
        final hasNewer = query['after'] != null && list.length > taking.length;
        return Ok(<String, dynamic>{'messages': taking, 'hasOlder': hasOlder, 'hasNewer': hasNewer, 'readers': <Object>[]});
      }
      if (method == 'POST' && tail == 'messages') {
        final refusal = sendRefusal[id];
        if (refusal != null) return Err<Map<String, dynamic>>(refusal);
        final b = body as Map<String, Object?>;
        sendBodies.add(b);
        final ids = <String>[for (final e in (b['attachmentIds'] as List?) ?? const <Object>[]) e as String];
        for (final up in ids) {
          if (expiredUploads.contains(up) || !uploadsHeld.containsKey(up)) return Err<Map<String, dynamic>>(failureOf(400, '{"error":"validation_failed","message":"chat.f.expired"}'));
        }
        final cid = b['clientId'] as String?;
        var m = stored.where((s) => s['clientId'] == cid).firstOrNull;
        if (m == null) {
          _n++;
          m = msg('srv$_n', body: (b['body'] as String?) ?? '', mine: true, clientId: cid, status: 'sent', at: '2026-12-10T11:${(10 + _n).toString().padLeft(2, '0')}:00.000Z', extra: <String, dynamic>{if (ids.isNotEmpty) 'attachments': <Object>[for (final up in ids) uploadsHeld[up]!], if (b['voice'] == true) 'kind': 'VOICE', if (b['replyToId'] != null) 'replyTo': <String, dynamic>{'id': b['replyToId'], 'authorName': 'سارة', 'preview': 'x'}});
          stored.add(m);
          (messages[id] ??= <Map<String, dynamic>>[]).add(m);
        }
        if (dropAnswerOfNextSend) {
          dropAnswerOfNextSend = false;
          return Err<Map<String, dynamic>>(offlineFailure('appshell.net.slow'));
        }
        return Ok(m);
      }
      if (method == 'POST' && tail == 'read') {
        readMarks.add('$id:${query['upTo']}');
        return const Ok(<String, dynamic>{});
      }
    }
    if (p.length == 5 && p[3] == 'messages') {
      final id = p[4];
      Map<String, dynamic>? found;
      for (final list in messages.values) {
        for (final m in list) {
          if (m['id'] == id) found = m;
        }
      }
      if (found == null) return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found"}'));
      if (method == 'PATCH') {
        final edited = <String, dynamic>{...found, 'body': (body as Map<String, Object?>)['body'], 'edited': true};
        for (final list in messages.values) {
          final i = list.indexWhere((m) => m['id'] == id);
          if (i >= 0) list[i] = edited;
        }
        return Ok(edited);
      }
      if (method == 'DELETE') return const Ok(<String, dynamic>{});
    }
    if (method == 'POST' && path == '/api/rt/typing') return const Ok(<String, dynamic>{});
    if (method == 'PUT' && p.length >= 6 && p[5] == 'me') return const Ok(<String, dynamic>{});
    return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found"}'));
  }
}
