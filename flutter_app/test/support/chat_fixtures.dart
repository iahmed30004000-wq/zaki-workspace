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

  Map<String, dynamic> header(String id, {String kind = 'DM', String title = 'سارة', bool canPost = true, bool closed = false, bool canJoin = false, bool oversight = false, bool canModerate = false}) =>
      headers[id] = <String, dynamic>{'id': id, 'kind': kind, 'title': title, 'closed': closed, 'memberCount': 3, 'pinnedMessages': <Object>[], 'me': <String, dynamic>{'canPost': canPost, 'canJoin': canJoin, 'oversight': oversight, 'canModerate': canModerate}};

  /// What the site was told, by `METHOD path` (the last body of each).
  final Map<String, Object?> told = <String, Object?>{};

  /// The answer of `GET /api/chat/forward-targets` (null: the company's switch is off, 404).
  Map<String, dynamic>? forwardTargets;

  /// Targets that refuse a forward (the person may not write there).
  final Set<String> forwardRefused = <String>{};
  /// The query of the last messages read (so a test sees `around`).
  Map<String, String> lastQuery = <String, String>{};
  /// The people of `GET /api/chat/directory` (null: the call fails).
  List<Map<String, dynamic>>? directory;

  /// A refusal of `PUT .../me` (the tenth pin).
  ApiFailure? meRefusal;
  /// A refusal of `POST /api/chat/conversations` for a private chat.
  ApiFailure? dmRefusal;
  /// The answer of `GET /api/search?scope=chat` (null: it fails) and of the in-conversation search, by conversation.
  Map<String, dynamic>? searchAnswer;
  final Map<String, List<Map<String, dynamic>>> conversationHits = <String, List<Map<String, dynamic>>>{};
  /// `GET /api/chat/spaces/{id}/topics` by space (missing: 404).
  final Map<String, Map<String, dynamic>> spaceTopics = <String, Map<String, dynamic>>{};
  ApiFailure? voteRefusal;
  bool reactRefused = false;
  bool pinRefused = false;

  /// `prefs.speech` of `GET /api/me/chat-prefs` (the person's «تحويل الكلام لنص» choices; empty = the defaults) and the languages the transcription door was asked in.
  Map<String, dynamic> speechPrefs = <String, dynamic>{};
  bool speechSaveRefused = false;
  final List<String> transcribeAsked = <String>[];

  /// The answer of `POST …/transcribe` (null: the service is not set up, 404).
  ApiResult<Map<String, dynamic>>? transcribeAnswer;

  Map<String, dynamic>? _find(String id) {
    for (final list in messages.values) {
      for (final m in list) {
        if (m['id'] == id) return m;
      }
    }
    return null;
  }

  void _replace(String id, Map<String, dynamic> next) {
    for (final list in messages.values) {
      final i = list.indexWhere((m) => m['id'] == id);
      if (i >= 0) list[i] = next;
    }
  }

  void _syncPins(String conversationId) {
    final h = headers[conversationId];
    if (h == null) return;
    h['pinnedMessages'] = <Object>[
      for (final m in (messages[conversationId] ?? const <Map<String, dynamic>>[]).reversed)
        if (m['pinned'] == true) <String, dynamic>{'id': m['id'], 'authorName': m['authorName'], 'preview': m['body']},
    ];
  }

  Future<ApiResult<Map<String, dynamic>>> _handle(String method, String path, Map<String, String> query, Object? body) async {
    if (offline) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
    final p = path.split('/');
    if (method == 'GET' && path == '/api/chat/list') return Ok(<String, dynamic>{'scope': 'all', 'rows': rows, 'personal': true});
    if (method == 'GET' && path == '/api/me/chat-prefs') return Ok(<String, dynamic>{'foldersOn': false, 'prefs': <String, dynamic>{'speech': speechPrefs}});
    if (method == 'PUT' && path == '/api/me/chat-prefs') {
      final saved = (body is Map ? body['speech'] : null);
      if (speechSaveRefused) return Err<Map<String, dynamic>>(failureOf(500, '{"error":"internal"}'));
      if (saved is Map) speechPrefs = Map<String, dynamic>.from(saved);
      return Ok(<String, dynamic>{'foldersOn': false, 'prefs': <String, dynamic>{'speech': speechPrefs}});
    }
    if (method == 'UPLOAD' && RegExp(r'^/api/chat/conversations/[^/]+/transcribe$').hasMatch(path)) {
      transcribeAsked.add(query['language'] ?? '');
      return transcribeAnswer ?? Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"voiceTranscript.err_not_configured"}'));
    }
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
        lastQuery = query;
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
        if (query['around'] != null) {
          final i = all.indexWhere((m) => m['id'] == query['around']);
          if (i < 0) return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found"}'));
          final from = (i - limit ~/ 2).clamp(0, all.length);
          final to = (i + limit ~/ 2 + 1).clamp(0, all.length);
          return Ok(<String, dynamic>{'messages': all.sublist(from, to), 'hasOlder': from > 0, 'hasNewer': to < all.length, 'readers': <Object>[]});
        }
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
    if (p.length == 5 && p[3] == 'messages' && p[4] != 'forward' && p[4] != 'delete') {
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
    told['$method $path'] = body;
    if (p.length == 6 && p[3] == 'messages' && method == 'POST' && p[5] == 'react') {
      final m = _find(p[4]);
      if (m == null || reactRefused) return Err<Map<String, dynamic>>(failureOf(m == null ? 404 : 403, '{"error":"forbidden"}'));
      final emoji = (body as Map<String, Object?>)['emoji'] as String;
      final list = <Map<String, dynamic>>[for (final r in (m['reactions'] as List)) <String, dynamic>{...(r as Map<String, dynamic>)}];
      final at = list.indexWhere((r) => r['emoji'] == emoji);
      var mine = true;
      if (at < 0) {
        list.add(<String, dynamic>{'emoji': emoji, 'count': 1, 'mine': true});
      } else if (list[at]['mine'] == true) {
        mine = false;
        list[at]['count'] = (list[at]['count'] as int) - 1;
        list[at]['mine'] = false;
        if (list[at]['count'] == 0) list.removeAt(at);
      } else {
        list[at]['count'] = (list[at]['count'] as int) + 1;
        list[at]['mine'] = true;
      }
      _replace(p[4], <String, dynamic>{...m, 'reactions': list});
      return Ok(<String, dynamic>{'mine': mine});
    }
    if (p.length == 6 && p[3] == 'messages' && method == 'POST' && p[5] == 'notes') return const Ok(<String, dynamic>{'ok': true});
    // «حذف عندي»: the server only records it for the person; the phone takes the message out of its own list
    if (p.length == 6 && p[3] == 'messages' && method == 'POST' && p[5] == 'hide') return const Ok(<String, dynamic>{'hidden': true});
    if (p.length == 6 && p[3] == 'messages' && method == 'DELETE' && p[5] == 'preview') {
      final m = _find(p[4]);
      if (m == null) return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found"}'));
      _replace(p[4], <String, dynamic>{...m, 'preview': null});
      return const Ok(<String, dynamic>{'ok': true});
    }
    if (p.length == 6 && p[3] == 'messages' && method == 'POST' && p[5] == 'must-read') {
      final m = _find(p[4]);
      if (m == null) return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found"}'));
      final on = (body is Map ? body['on'] : null) == true;
      _replace(p[4], <String, dynamic>{...m, if (on) 'mustRead': <String, dynamic>{'mine': false, 'acked': false} else 'mustRead': null});
      return const Ok(<String, dynamic>{'ok': true});
    }
    if (p.length == 6 && p[3] == 'messages' && method == 'POST' && p[5] == 'pin') {
      final m = _find(p[4]);
      if (m == null || pinRefused) return Err<Map<String, dynamic>>(failureOf(m == null ? 404 : 403, '{"error":"forbidden"}'));
      final now = m['pinned'] != true;
      _replace(p[4], <String, dynamic>{...m, 'pinned': now});
      for (final id in messages.keys) {
        _syncPins(id);
      }
      return Ok(<String, dynamic>{'pinned': now});
    }
    if (method == 'DELETE' && p.length == 6 && p[3] == 'conversations' && p[5] == 'pins') {
      final list = messages[p[4]] ?? <Map<String, dynamic>>[];
      for (var i = 0; i < list.length; i++) {
        list[i] = <String, dynamic>{...list[i], 'pinned': false};
      }
      _syncPins(p[4]);
      return const Ok(<String, dynamic>{});
    }
    if (method == 'GET' && p.length == 6 && p[3] == 'spaces' && p[5] == 'topics') {
      final t = spaceTopics[p[4]];
      return t == null ? Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found"}')) : Ok(t);
    }
    if (method == 'PUT' && p.length == 7 && p[3] == 'messages' && p[5] == 'poll' && p[6] == 'vote') {
      if (voteRefusal != null) return Err<Map<String, dynamic>>(voteRefusal!);
      final m = _find(p[4]);
      if (m == null) return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found"}'));
      final chosen = ((body as Map<String, Object?>)['optionIds'] as List).cast<String>();
      final poll = <String, dynamic>{...(m['poll'] as Map<String, dynamic>)};
      final options = <Map<String, dynamic>>[for (final o in (poll['options'] as List).cast<Map<String, dynamic>>()) <String, dynamic>{...o, 'mine': chosen.contains(o['id'])}];
      final total = options.where((o) => o['mine'] == true).length;
      poll['options'] = <Map<String, dynamic>>[for (final o in options) <String, dynamic>{...o, 'count': o['mine'] == true ? 1 : 0, 'percent': total == 0 ? 0 : (o['mine'] == true ? 100 : 0)}];
      poll['voters'] = total == 0 ? 0 : 1;
      final next = <String, dynamic>{...m, 'poll': poll};
      _replace(p[4], next);
      return Ok(next);
    }
    if (method == 'PUT' && p.length == 8 && p[3] == 'messages' && p[5] == 'checklist' && p[6] == 'items') {
      final m = _find(p[4]);
      if (m == null) return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found"}'));
      final done = (body as Map<String, Object?>)['done'] as bool;
      final list = <String, dynamic>{...(m['checklist'] as Map<String, dynamic>)};
      list['items'] = <Map<String, dynamic>>[for (final i in (list['items'] as List).cast<Map<String, dynamic>>()) i['id'] == p[7] ? <String, dynamic>{...i, 'done': done} : i];
      list['done'] = (list['items'] as List).where((i) => (i as Map)['done'] == true).length;
      final next = <String, dynamic>{...m, 'checklist': list};
      _replace(p[4], next);
      return Ok(next);
    }
    if (method == 'GET' && path == '/api/search') {
      told['GET /api/search'] = query;
      return searchAnswer == null ? Err<Map<String, dynamic>>(failureOf(500, '{"error":"internal"}')) : Ok(searchAnswer!);
    }
    if (method == 'GET' && p.length == 6 && p[3] == 'conversations' && p[5] == 'search') {
      told['GET search ${p[4]}'] = query;
      final hits = conversationHits[p[4]];
      return hits == null ? Err<Map<String, dynamic>>(failureOf(500, '{"error":"internal"}')) : Ok(<String, dynamic>{'hits': hits});
    }
    if (method == 'GET' && path == '/api/chat/forward-targets') return forwardTargets == null ? Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found"}')) : Ok(forwardTargets!);
    if (method == 'POST' && path == '/api/chat/messages/forward') {
      final b = body as Map<String, Object?>;
      return Ok(<String, dynamic>{
        'results': <Object>[for (final t in (b['targetIds'] as List).cast<String>()) forwardRefused.contains(t) ? <String, dynamic>{'targetId': t, 'ok': false, 'error': 'forbidden'} : <String, dynamic>{'targetId': t, 'ok': true, 'ids': <Object>['f$t']}],
      });
    }
    if (method == 'POST' && path == '/api/chat/messages/delete') {
      final b = body as Map<String, Object?>;
      final results = <Object>[];
      for (final id in (b['ids'] as List).cast<String>()) {
        final m = _find(id);
        if (m == null || m['mine'] != true) {
          results.add(<String, dynamic>{'id': id, 'ok': false, 'error': 'forbidden'});
        } else {
          _replace(id, <String, dynamic>{...m, 'deleted': true, 'body': null});
          results.add(<String, dynamic>{'id': id, 'ok': true});
        }
      }
      return Ok(<String, dynamic>{'results': results});
    }
    if (method == 'POST' && path == '/api/chat/dm') return Ok(<String, dynamic>{'id': (body as Map<String, Object?>)['saved'] == true ? 'saved1' : 'dm-new'});
    if (method == 'POST' && path == '/api/rt/typing') return const Ok(<String, dynamic>{});
    if (method == 'GET' && path == '/api/chat/directory') return directory == null ? Err<Map<String, dynamic>>(failureOf(500, '{"error":"internal"}')) : Ok(<String, dynamic>{'people': directory});
    if (method == 'POST' && path == '/api/chat/conversations') {
      final b = body as Map<String, Object?>;
      if (b['kind'] == 'GROUP' && (b['memberIds'] as List).isEmpty) return Err<Map<String, dynamic>>(failureOf(400, '{"error":"validation_failed"}'));
      if (b['kind'] == 'DM' && dmRefusal != null) return Err<Map<String, dynamic>>(dmRefusal!);
      return Ok(<String, dynamic>{'id': b['kind'] == 'GROUP' ? 'new-group' : 'dm-${b['userId']}'});
    }
    if (method == 'PUT' && p.length >= 6 && p[5] == 'me') return meRefusal != null ? Err<Map<String, dynamic>>(meRefusal!) : const Ok(<String, dynamic>{});
    return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found"}'));
  }
}
