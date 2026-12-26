import '../i18n/i18n.dart';
import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'json.dart';
import 'chat_models.dart';
import 'local_file.dart';
import 'voice/speech_langs.dart';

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

  /// My vote on a poll: the options I chose (none withdraws it). The answer is the whole message as I see it now.
  Future<ApiResult<Message>> votePoll(String messageId, List<String> optionIds) async =>
      _map(await api.sendJson('PUT', '/api/chat/messages/$messageId/poll/vote', body: <String, Object?>{'optionIds': optionIds}), Message.new);

  /// Tick or untick one item of a checklist. The answer is the whole message as I see it now.
  Future<ApiResult<Message>> tickItem(String messageId, String itemId, bool done) async =>
      _map(await api.sendJson('PUT', '/api/chat/messages/$messageId/checklist/items/$itemId', body: <String, Object?>{'done': done}), Message.new);

  /// Toggle my reaction (one emoji, twelve different at most per message). The answer says whether it is mine now.
  Future<ApiResult<bool>> react(String messageId, String emoji) async {
    final r = await api.sendJson('POST', '/api/chat/messages/$messageId/react', body: <String, Object?>{'emoji': emoji});
    return switch (r) { Ok(:final value) => Ok<bool>(value['mine'] == true), Err(:final failure) => Err<bool>(failure) };
  }

  /// Pin or unpin a message (a participant of a private chat, a moderator elsewhere). The answer says whether it is pinned now.
  Future<ApiResult<bool>> togglePin(String messageId) async {
    final r = await api.sendJson('POST', '/api/chat/messages/$messageId/pin', body: <String, Object?>{});
    return switch (r) { Ok(:final value) => Ok<bool>(value['pinned'] == true), Err(:final failure) => Err<bool>(failure) };
  }

  Future<ApiResult<void>> unpinAll(String conversationId) async => _void(await api.sendJson('DELETE', '/api/chat/conversations/$conversationId/pins'));

  /// The chat list's search: chats, people and messages in ONE request (the site decides what the person may find).
  Future<ApiResult<ChatSearchResult>> searchChats(String q) async => _map(await api.getJson('/api/search', query: <String, String>{'scope': 'chat', 'q': q}), ChatSearchResult.new);

  /// The messages of ONE conversation that carry the words, newest first.
  Future<ApiResult<List<MessageHit>>> searchConversation(String conversationId, String q) async =>
      _map(await api.getJson('/api/chat/conversations/$conversationId/search', query: <String, String>{'q': q}), (json) => listOfMaps(json, 'hits').map(MessageHit.new).toList(growable: false));

  /// The topics of one space (the forum view).
  Future<ApiResult<SpaceTopics>> spaceTopics(String spaceId) async => _map(await api.getJson('/api/chat/spaces/$spaceId/topics'), SpaceTopics.new);

  /// The colleagues a chat can be started with (the viewer left out, a guest is refused by the site).
  Future<ApiResult<List<DirectoryPerson>>> directory() async => _map(await api.getJson('/api/chat/directory'), (json) => listOfMaps(json, 'people').map(DirectoryPerson.new).toList(growable: false));

  /// A private chat with [userId] (opened when it exists) → its id.
  Future<ApiResult<String>> startDm(String userId) async => _id(await api.sendJson('POST', '/api/chat/conversations', body: <String, Object?>{'kind': 'DM', 'userId': userId}));

  /// A new group of [memberIds] (the creator is added by the site) → its id.
  Future<ApiResult<String>> createGroup(String title, List<String> memberIds, {String? emoji}) async =>
      _id(await api.sendJson('POST', '/api/chat/conversations', body: <String, Object?>{'kind': 'GROUP', 'title': title.trim(), 'memberIds': memberIds, if (emoji != null && emoji.isNotEmpty) 'emoji': emoji}));

  /// My saved chat (made on first use) → its id.
  Future<ApiResult<String>> openSaved() async => _id(await api.sendJson('POST', '/api/chat/dm', body: <String, Object?>{'saved': true}));

  /// A private chat with [userId] (made when it is the first) → its id.
  Future<ApiResult<String>> openDm(String userId) async => _id(await api.sendJson('POST', '/api/chat/dm', body: <String, Object?>{'userId': userId}));

  ApiResult<String> _id(ApiResult<Map<String, dynamic>> r) => switch (r) {
        Ok(:final value) when value['id'] is String => Ok<String>(value['id'] as String),
        Ok() => Err<String>(ApiFailure(tr('appshell.net.unreadable'), key: 'PARSE')),
        Err(:final failure) => Err<String>(failure),
      };

  /// Every place I may write in (the forward sheet's list).
  Future<ApiResult<ForwardTargets>> forwardTargets() async => _map(await api.getJson('/api/chat/forward-targets'), ForwardTargets.new);

  /// Forward a selection into several conversations: how many of them took it.
  Future<ApiResult<BulkResult>> forwardMany(List<String> messageIds, List<String> targetIds, {bool withoutAuthor = false, String? comment}) async {
    final r = await api.sendJson('POST', '/api/chat/messages/forward', body: <String, Object?>{
      'messageIds': messageIds,
      'targetIds': targetIds,
      if (withoutAuthor) 'withoutAuthor': true,
      if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
    });
    return _map(r, (json) {
      final results = listOfMaps(json, 'results');
      return BulkResult(ok: results.where((e) => e['ok'] == true).length, total: results.length);
    });
  }

  /// Delete a selection (for everybody the person may, or [forMe] for the person only): how many went.
  Future<ApiResult<BulkResult>> deleteMany(List<String> ids, {bool forMe = false}) async {
    final r = await api.sendJson('POST', '/api/chat/messages/delete', body: <String, Object?>{'ids': ids, if (forMe) 'forMe': true});
    return _map(r, (json) {
      final results = listOfMaps(json, 'results');
      return BulkResult(ok: results.where((e) => e['ok'] == true).length, total: results.length);
    });
  }

  /// `POST /api/chat/messages/[id]/must-read` `{ on }`: the message is marked «لازم ينقرأ» (or the mark is taken off). Topic moderators only: the site decides.
  Future<ApiResult<void>> setMustRead(String messageId, bool on) async => _void(await api.sendJson('POST', '/api/chat/messages/$messageId/must-read', body: <String, Object?>{'on': on}));

  /// `GET /api/me/chat-prefs` → the person's own «تحويل الكلام لنص» choices (`prefs.speech`: the language, the live words, the preview's text).
  Future<ApiResult<SpeechPrefs>> speechPrefs() async => _map(await api.getJson('/api/me/chat-prefs'), (json) => SpeechPrefs.of(mapOf(mapOf(json, 'prefs') ?? const <String, dynamic>{}, 'speech')));

  /// `PUT /api/me/chat-prefs { speech }`: saves the choices (the whole section: the site merges it into the person's prefs).
  Future<ApiResult<void>> saveSpeechPrefs(SpeechPrefs prefs) async => _void(await api.sendJson('PUT', '/api/me/chat-prefs', body: <String, Object?>{'speech': prefs.toJson()}));

  /// `POST /api/chat/conversations/[id]/transcribe` (multipart `language` + `file`): the words of a recording that was NOT sent yet, from the company's own
  /// transcription service. Nothing of it is stored. The answer is the text, or the failure whose `message` says why.
  Future<ApiResult<String>> transcribeTake(String conversationId, {required String path, required String language}) async {
    final r = await api.uploadFile('/api/chat/conversations/$conversationId/transcribe', filePath: path, fileName: 'voice.m4a', fields: <String, String>{'language': language});
    return switch (r) {
      Ok(:final value) => Ok<String>(value['text'] is String ? value['text'] as String : ''),
      Err(:final failure) => Err<String>(failure),
    };
  }

  /// `POST /api/chat/messages/[id]/notes` `{ body }`: «ملاحظة للمشرفين» — a line only the space's moderators and the owner read.
  Future<ApiResult<void>> addNote(String messageId, String body) async => _void(await api.sendJson('POST', '/api/chat/messages/$messageId/notes', body: <String, Object?>{'body': body.trim()}));

  /// `DELETE /api/chat/messages/[id]/preview`: «شيل المعاينة» — the author takes the link card off their own message.
  Future<ApiResult<void>> removePreview(String messageId) async => _void(await api.sendJson('DELETE', '/api/chat/messages/$messageId/preview'));

  /// «احفظ بالصور المتحركة»: keeps the GIF of a message I can read.
  Future<ApiResult<void>> saveGif(String attachmentId) async => _void(await api.sendJson('POST', '/api/chat/gifs', body: <String, Object?>{'attachmentId': attachmentId}));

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
  /// `DELETE /api/chat/conversations/<id>`: leave a group or a topic (a private chat cannot be left: the site refuses).
  Future<ApiResult<void>> leave(String conversationId) async => _void(await api.sendJson('DELETE', '/api/chat/conversations/$conversationId'));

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
