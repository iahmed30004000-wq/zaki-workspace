import '../i18n/i18n.dart';
import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'chat_models.dart';
import 'local_file.dart';

/// The chat's calls to the site, typed. Plain Dart over [WorkspaceApi]: a test feeds it canned answers; nothing here throws.
class ChatRepository {
  const ChatRepository(this.api);
  final WorkspaceApi api;

  ApiResult<T> _map<T>(ApiResult<Map<String, dynamic>> r, T Function(Map<String, dynamic>) build) =>
      switch (r) { Ok(:final value) => Ok<T>(build(value)), Err(:final failure) => Err<T>(failure) };

  Future<ApiResult<ChatList>> list() async => _map(await api.getJson('/api/chat/list'), ChatList.new);

  Future<ApiResult<ConversationHeader>> header(String id) async => _map(await api.getJson('/api/chat/conversations/$id/header'), ConversationHeader.new);

  /// One window, oldest first: no cursor = the newest; at most one of [before] / [after] / [around].
  Future<ApiResult<MessagesPage>> messages(String id, {String? before, String? after, String? around, int limit = 50}) async {
    final query = <String, String>{'limit': '$limit', 'before': ?before, 'after': ?after, 'around': ?around};
    return _map(await api.getJson('/api/chat/conversations/$id/messages', query: query), MessagesPage.new);
  }

  /// `clientId` makes a send idempotent: the same id sent twice is one message (the outbox relies on it).
  Future<ApiResult<Message>> send(String conversationId, {required String clientId, String? body, String? replyToId, List<String>? attachmentIds, bool? voice}) async {
    final payload = <String, Object?>{
      'clientId': clientId,
      'body': ?body,
      'replyToId': ?replyToId,
      if (attachmentIds != null && attachmentIds.isNotEmpty) 'attachmentIds': attachmentIds,
      'voice': ?voice,
    };
    return _map(await api.sendJson('POST', '/api/chat/conversations/$conversationId/messages', body: payload), Message.new);
  }

  /// One file to `POST /api/chat/uploads`: the server's id of it (the message then claims it through `attachmentIds`). An upload nobody claims is dropped by the server after a day.
  Future<ApiResult<String>> upload(LocalFile file, {void Function(double progress)? onProgress}) async {
    final r = await api.uploadFile('/api/chat/uploads', filePath: file.path, fileName: file.name, fields: file.fields, onProgress: onProgress);
    return switch (r) {
      Ok(:final value) => value['id'] is String ? Ok<String>(value['id'] as String) : Err<String>(ApiFailure(tr('appshell.net.unreadable'), key: 'PARSE')),
      Err(:final failure) => Err<String>(failure),
    };
  }

  /// «صور متحركة»: MY kept GIFs and the ones I sent lately (`GET /api/chat/gifs`).
  Future<ApiResult<GifList>> gifs() async => _map(await api.getJson('/api/chat/gifs'), GifList.new);

  /// One tap sends a GIF of mine: the server finds the file, the page only names a library row or an attachment.
  Future<ApiResult<Message>> sendGif(String conversationId, {String? savedId, String? attachmentId, String? replyToId, required String clientId}) async => _map(
        await api.sendJson('POST', '/api/chat/gifs/send', body: <String, Object?>{'conversationId': conversationId, 'savedId': ?savedId, 'attachmentId': ?attachmentId, 'replyToId': ?replyToId, 'clientId': clientId}),
        Message.new,
      );

  Future<ApiResult<Message>> edit(String messageId, String body) async =>
      _map(await api.sendJson('PATCH', '/api/chat/messages/$messageId', body: <String, Object?>{'body': body}), Message.new);

  Future<ApiResult<void>> deleteForAll(String messageId) async => _void(await api.sendJson('DELETE', '/api/chat/messages/$messageId'));

  Future<ApiResult<void>> hideForMe(String messageId) async => _void(await api.sendJson('POST', '/api/chat/messages/$messageId/hide', body: <String, Object?>{}));

  /// The read mark moves up to [upTo] (never back) and clears my «علّم كغير مقروء».
  Future<ApiResult<void>> markRead(String conversationId, String upTo) async =>
      _void(await api.sendJson('POST', '/api/chat/conversations/$conversationId/read', body: <String, Object?>{}, query: <String, String>{'upTo': upTo}));

  Future<ApiResult<void>> join(String conversationId) async => _void(await api.sendJson('POST', '/api/chat/conversations/$conversationId/join', body: <String, Object?>{}));

  /// Everything that changed after [after] (none: only the current cursor).
  Future<ApiResult<SyncAnswer>> sync({String? after, int limit = 200}) async =>
      _map(await api.getJson('/api/chat/sync', query: <String, String>{'after': ?after, 'limit': '$limit'}), SyncAnswer.new);

  /// «عم يكتب»: best effort, never reported.
  Future<void> typing(String conversationId) async {
    await api.sendJson('POST', '/api/rt/typing', body: <String, Object?>{'conversationId': conversationId});
  }

  /// `GET /api/me/chat-prefs` → the person's own folders of this company.
  Future<ApiResult<List<ChatFolder>>> folders() async => _map(await api.getJson('/api/me/chat-prefs'), (json) {
        if (json['foldersOn'] != true) return const <ChatFolder>[];
        final orgId = json['orgId'];
        final prefs = json['prefs'];
        if (orgId is! String || prefs is! Map<String, dynamic>) return const <ChatFolder>[];
        final all = prefs['folders'];
        final mine = all is Map<String, dynamic> ? all[orgId] : null;
        if (mine is! List) return const <ChatFolder>[];
        return <ChatFolder>[for (final f in mine) if (f is Map<String, dynamic>) ChatFolder(f)];
      });

  /// `PUT .../me`: my own pin, archive, unread mark and mute (`mutedUntil` null unmutes). At least one field.
  Future<ApiResult<void>> myState(String conversationId, Map<String, Object?> change) async =>
      _void(await api.sendJson('PUT', '/api/chat/conversations/$conversationId/me', body: change));

  ApiResult<void> _void(ApiResult<Map<String, dynamic>> r) => switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
}
