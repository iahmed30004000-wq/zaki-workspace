import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../net/api_result.dart';
import '../providers.dart';
import 'chat_models.dart';
import 'chat_repository.dart';
import 'json.dart';
import 'local_file.dart';
import 'merge.dart';
import 'outbox.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) => ChatRepository(ref.watch(workspaceApiProvider)));

const String listCacheKey = 'chat-list';
String windowCacheKey(String id) => 'chat-window:$id';
String headerCacheKey(String id) => 'chat-header:$id';

/// A refusal that means «the session is over» goes to the session, which sends the person to the sign-in screen saying why.
void reportIfSignedOut(Ref ref, ApiFailure failure) {
  if (failure.signedOut) unawaited(ref.read(sessionProvider.notifier).expired(failure));
}

/// The id the forward sheet gives my saved chat before it exists: the controller makes it first.
const String savedPlaceholder = 'saved';

/// What a forward did: how many targets took it, or why nothing went.
class ForwardOutcome {
  const ForwardOutcome(this.result, this.failure);
  final BulkResult? result;
  final ApiFailure? failure;
}

// ── the list ─────────────────────────────────────────────────────────────────────────────────────────────────

class ChatListState {
  const ChatListState({this.rows = const <ChatRow>[], this.folders = const <ChatFolder>[], this.loaded = false, this.refreshing = false, this.failure, this.personal = true, this.fromCache = false});

  final List<ChatRow> rows;
  final List<ChatFolder> folders;

  /// The list was read once (from the phone or from the server): the screen can stop saying «جارٍ التحميل».
  final bool loaded;
  final bool refreshing;

  /// The last refresh failed (the rows on screen are the last known ones).
  final ApiFailure? failure;
  final bool personal;
  final bool fromCache;

  ChatListState copyWith({List<ChatRow>? rows, List<ChatFolder>? folders, bool? loaded, bool? refreshing, ApiFailure? failure, bool clearFailure = false, bool? personal, bool? fromCache}) => ChatListState(
        rows: rows ?? this.rows,
        folders: folders ?? this.folders,
        loaded: loaded ?? this.loaded,
        refreshing: refreshing ?? this.refreshing,
        failure: clearFailure ? null : (failure ?? this.failure),
        personal: personal ?? this.personal,
        fromCache: fromCache ?? this.fromCache,
      );
}

/// THE CHAT LIST AS THE PHONE HOLDS IT: the kept copy first (the app opens offline), then the server's answer; the live line's changes are folded in.
class ChatListController extends Notifier<ChatListState> {
  String _scope = 'all';
  String? _spaceId;

  @override
  ChatListState build() {
    // another person on the phone starts from nothing: this notifier is built again
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    if (who != null) unawaited(Future<void>.microtask(_start));
    return const ChatListState();
  }

  Future<void> _start() async {
    final cached = await ref.read(kvStoreProvider).read(listCacheKey);
    if (!ref.mounted) return;
    if (cached is Map<String, dynamic> && !state.loaded) {
      final list = ChatList(cached);
      state = state.copyWith(rows: ChatMerge.ordered(list.rows), loaded: true, personal: list.personal, fromCache: true);
    }
    unawaited(ref.read(kvStoreProvider).read('chat-folders').then((raw) {
      if (!ref.mounted || raw is! List || state.folders.isNotEmpty) return;
      state = state.copyWith(folders: <ChatFolder>[for (final f in raw) if (f is Map<String, dynamic>) ChatFolder(f)]);
    }));
    await refresh();
  }

  Future<void> refresh() async {
    if (state.refreshing) return;
    state = state.copyWith(refreshing: true);
    final repo = ref.read(chatRepositoryProvider);
    final r = await repo.list();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        _scope = value.scope;
        _spaceId = value.spaceId;
        state = state.copyWith(rows: ChatMerge.ordered(value.rows), loaded: true, refreshing: false, clearFailure: true, personal: value.personal, fromCache: false);
        unawaited(ref.read(kvStoreProvider).write(listCacheKey, value.json));
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(refreshing: false, loaded: true, failure: failure);
    }
    unawaited(_loadFolders());
  }

  Future<void> _loadFolders() async {
    final r = await ref.read(chatRepositoryProvider).folders();
    if (!ref.mounted) return;
    if (r is Ok<List<ChatFolder>>) {
      state = state.copyWith(folders: r.value);
      unawaited(ref.read(kvStoreProvider).write('chat-folders', r.value.map((f) => f.json).toList()));
    }
  }

  /// My own change of a row (pin, archive, mute, unread mark), drawn at once; the server's answer follows through the live line.
  void patchRow(String id, Map<String, dynamic> changes) {
    state = state.copyWith(rows: ChatMerge.ordered(<ChatRow>[for (final r in state.rows) if (r.id == id) r.copyWith(changes) else r]));
    _keep();
  }

  /// My OWN pin, archive, unread mark or mute of a conversation (`PUT .../me`): drawn at once, put back when the site refuses. Null when it went through.
  /// «علّم كمقروء» on a chat with unread messages is the read mark itself.
  Future<ApiFailure?> mine(ChatRow row, {bool? pinned, bool? archived, bool? markedUnread, String? mutedUntil, bool unmute = false}) async {
    final repo = ref.read(chatRepositoryProvider);
    final local = <String, dynamic>{
      'pinnedByMe': ?pinned,
      'archivedByMe': ?archived,
      'markedUnread': ?markedUnread,
      if (mutedUntil != null) 'muted': true,
      if (unmute) 'muted': false,
    };
    final undo = <String, dynamic>{for (final k in local.keys) k: row.json[k]};
    final readsIt = markedUnread == false && row.unread > 0;
    final lastId = mapOf(row.json, 'lastMessage') == null ? null : strOf(mapOf(row.json, 'lastMessage')!, 'id');
    if (readsIt) local.addAll(<String, dynamic>{'unread': 0, 'mentionsUnread': 0});
    undo.addAll(<String, dynamic>{for (final k in <String>['unread', 'mentionsUnread']) if (readsIt) k: row.json[k]});
    patchRow(row.id, local);
    final ApiResult<void> r;
    if (readsIt && lastId != null) {
      r = await repo.markRead(row.id, lastId);
    } else {
      r = await repo.myState(row.id, <String, Object?>{'pinned': ?pinned, 'archived': ?archived, 'markedUnread': ?markedUnread, 'mutedUntil': ?mutedUntil, if (unmute) 'mutedUntil': null});
    }
    if (!ref.mounted) return null;
    if (r is Err<void>) {
      patchRow(row.id, undo);
      reportIfSignedOut(ref, r.failure);
      return r.failure;
    }
    return null;
  }

  /// A conversation was read on this phone: its badge goes at once.
  void markReadLocally(String id) => patchRow(id, <String, dynamic>{'unread': 0, 'markedUnread': false, 'mentionsUnread': 0});

  /// Rows the live line changed, and conversations that are gone.
  void apply(List<ChatRow> rows, List<String> removed) {
    if (rows.isEmpty && removed.isEmpty) return;
    state = state.copyWith(rows: ChatMerge.ordered(ChatMerge.rows(state.rows, rows, removed, scope: _scope, spaceId: _spaceId)));
    _keep();
  }

  void _keep() {
    final store = ref.read(kvStoreProvider);
    unawaited(store.write(listCacheKey, <String, dynamic>{'scope': _scope, 'spaceId': _spaceId, 'personal': state.personal, 'rows': state.rows.map((r) => r.json).toList()}));
  }
}

final chatListProvider = NotifierProvider<ChatListController, ChatListState>(ChatListController.new);

// ── one conversation ─────────────────────────────────────────────────────────────────────────────────────────

class ConvState {
  const ConvState({this.window = const ConvWindow(), this.header, this.failure, this.loadingOlder = false, this.gone = false});

  final ConvWindow window;
  final ConversationHeader? header;
  final ApiFailure? failure;
  final bool loadingOlder;

  /// The server says the person may not read it any more (403) or it does not exist (404): nothing of it stays on the phone.
  final bool gone;

  ConvState copyWith({ConvWindow? window, ConversationHeader? header, ApiFailure? failure, bool clearFailure = false, bool? loadingOlder, bool? gone}) => ConvState(
        window: window ?? this.window,
        header: header ?? this.header,
        failure: clearFailure ? null : (failure ?? this.failure),
        loadingOlder: loadingOlder ?? this.loadingOlder,
        gone: gone ?? this.gone,
      );
}

/// The conversations the phone holds a window of ([alive]) and the ones on screen now ([open]): the live line broadcasts a change to the first, and catches
/// the second up at once. Plain sets; the controllers keep them.
class ConversationRegistry {
  final Set<String> alive = <String>{};
  final Set<String> open = <String>{};
}

final conversationRegistryProvider = Provider<ConversationRegistry>((ref) => ConversationRegistry());

class ConversationController extends Notifier<ConvState> {
  ConversationController(this.id);
  final String id;

  @override
  ConvState build() {
    // another person on the phone starts from nothing: this notifier is built again
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    final registry = ref.read(conversationRegistryProvider);
    registry.alive.add(id);
    ref.onDispose(() => registry.alive.remove(id));
    if (who != null) unawaited(Future<void>.microtask(_start));
    return const ConvState();
  }

  String get _me => ref.read(sessionProvider).me?.id ?? '';

  Future<void> _start() async {
    final store = ref.read(kvStoreProvider);
    final cachedHeader = await store.read(headerCacheKey(id));
    final cachedPage = await store.read(windowCacheKey(id));
    if (!ref.mounted) return;
    if (!state.window.loaded) {
      state = state.copyWith(
        header: cachedHeader is Map<String, dynamic> ? ConversationHeader(cachedHeader) : null,
        window: cachedPage is Map<String, dynamic> ? ChatMerge.fresh(MessagesPage(cachedPage)).copyWith(loaded: false) : null,
      );
    }
    await loadNewest();
  }

  Future<void> loadNewest({bool replace = false}) async {
    final repo = ref.read(chatRepositoryProvider);
    final results = await Future.wait<Object>(<Future<Object>>[repo.messages(id), repo.header(id)]);
    if (!ref.mounted) return;
    final page = results[0] as ApiResult<MessagesPage>;
    final head = results[1] as ApiResult<ConversationHeader>;
    final store = ref.read(kvStoreProvider);
    if (head is Ok<ConversationHeader>) {
      state = state.copyWith(header: head.value);
      unawaited(store.write(headerCacheKey(id), head.value.json));
    }
    switch (page) {
      case Ok(:final value):
        state = state.copyWith(window: replace ? ChatMerge.fresh(value) : ChatMerge.newest(state.window, value), clearFailure: true);
        unawaited(store.write(windowCacheKey(id), value.json));
        unawaited(markReadToEnd());
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        if (failure.status == 403 || failure.status == 404) {
          state = ConvState(failure: failure, gone: true, window: const ConvWindow(loaded: true));
          unawaited(store.remove(windowCacheKey(id)));
          unawaited(store.remove(headerCacheKey(id)));
        } else {
          state = state.copyWith(failure: failure, window: state.window.copyWith(loaded: true));
        }
    }
  }

  /// Scrolling up: the page before the oldest message on the phone.
  Future<void> loadOlder() async {
    final w = state.window;
    if (state.loadingOlder || !w.hasOlder || w.messages.isEmpty) return;
    state = state.copyWith(loadingOlder: true);
    final r = await ref.read(chatRepositoryProvider).messages(id, before: w.messages.first.id);
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(window: ChatMerge.page(state.window, value, older: true), loadingOlder: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loadingOlder: false);
    }
  }

  /// Everything after the newest message on the phone (a catch-up of the live line), a few pages at most.
  Future<void> loadNewer() async {
    final repo = ref.read(chatRepositoryProvider);
    for (var i = 0; i < 4; i++) {
      final last = state.window.messages.isEmpty ? null : state.window.messages.last;
      if (last == null) return;
      final r = await repo.messages(id, after: last.id);
      if (!ref.mounted || r is! Ok<MessagesPage>) return;
      state = state.copyWith(window: ChatMerge.page(state.window, r.value, older: false));
      if (!r.value.hasNewer || r.value.messages.isEmpty) break;
    }
    unawaited(markReadToEnd());
  }

  /// A message the server answered with (a send, an edit): it replaces the phone's copy of the same id.
  void put(Message m) => state = state.copyWith(window: ChatMerge.window(state.window, <Message>[m]));

  void hide(String messageId) => state = state.copyWith(window: ChatMerge.window(state.window, const <Message>[], hidden: <String>[messageId]));

  /// Messages the live line carried.
  void applyIncoming(List<Message> messages, {Iterable<String> hidden = const <String>[]}) {
    final next = ChatMerge.window(state.window, messages, hidden: hidden, onlyKnown: true);
    if (!identical(next, state.window)) state = state.copyWith(window: next);
  }

  void applyMarks(String userId, String at, {required bool read}) =>
      state = state.copyWith(window: ChatMerge.marks(state.window, userId: userId, at: at, read: read, me: _me));

  String? _markedUpTo;

  /// The read mark moves up to the newest message of others that the phone holds (never back); the list's badge goes at once.
  Future<void> markReadToEnd() async {
    final messages = state.window.messages;
    if (messages.isEmpty || state.window.hasNewer || state.gone) return;
    final newest = messages.last;
    if (newest.id == _markedUpTo) return;
    _markedUpTo = newest.id;
    ref.read(chatListProvider.notifier).markReadLocally(id);
    final r = await ref.read(chatRepositoryProvider).markRead(id, newest.id);
    if (r is Err<void>) {
      _markedUpTo = null;
      reportIfSignedOut(ref, r.failure);
    }
  }

  /// The dictionary key of the failure sentence, or null when it worked.
  Future<ApiFailure?> edit(String messageId, String body) async {
    final r = await ref.read(chatRepositoryProvider).edit(messageId, body);
    if (!ref.mounted) return null;
    return switch (r) {
      Ok(:final value) => () {
          put(value);
          return null;
        }(),
      Err(:final failure) => () {
          reportIfSignedOut(ref, failure);
          return failure;
        }(),
    };
  }

  Future<ApiFailure?> deleteForAll(String messageId) async {
    final r = await ref.read(chatRepositoryProvider).deleteForAll(messageId);
    if (!ref.mounted) return null;
    if (r is Err<void>) {
      reportIfSignedOut(ref, r.failure);
      return r.failure;
    }
    // the server's tombstone arrives through the live line; the phone draws it at once
    final old = state.window.messages.where((m) => m.id == messageId);
    if (old.isNotEmpty) put(old.first.copyWith(<String, dynamic>{'deleted': true, 'body': null, 'attachments': <Object>[], 'reactions': <Object>[]}));
    return null;
  }

  /// My reaction, drawn at once and told to the site; a refusal puts the old chips back.
  Future<ApiFailure?> react(Message m, String emoji) async {
    put(m.copyWith(<String, dynamic>{'reactions': reactionsToggled(m.reactions, emoji)}));
    final r = await ref.read(chatRepositoryProvider).react(m.id, emoji);
    if (!ref.mounted) return null;
    if (r is Err<bool>) {
      reportIfSignedOut(ref, r.failure);
      final now = state.window.messages.where((x) => x.id == m.id);
      if (now.isNotEmpty) put(now.first.copyWith(<String, dynamic>{'reactions': m.json['reactions']}));
      return r.failure;
    }
    return null;
  }

  /// My vote on a poll (the options I chose; none withdraws it): the message is redrawn with the site's answer.
  Future<ApiFailure?> vote(Message m, List<String> optionIds) async {
    final r = await ref.read(chatRepositoryProvider).votePoll(m.id, optionIds);
    if (!ref.mounted) return null;
    if (r is Err<Message>) {
      reportIfSignedOut(ref, r.failure);
      return r.failure;
    }
    put((r as Ok<Message>).value);
    return null;
  }

  /// Tick or untick one item of a checklist.
  Future<ApiFailure?> tick(Message m, String itemId, bool done) async {
    final r = await ref.read(chatRepositoryProvider).tickItem(m.id, itemId, done);
    if (!ref.mounted) return null;
    if (r is Err<Message>) {
      reportIfSignedOut(ref, r.failure);
      return r.failure;
    }
    put((r as Ok<Message>).value);
    return null;
  }

  /// Pin or unpin: the message and the bar on top follow the site's answer.
  Future<ApiFailure?> togglePin(Message m) async {
    final r = await ref.read(chatRepositoryProvider).togglePin(m.id);
    if (!ref.mounted) return null;
    if (r is Err<bool>) {
      reportIfSignedOut(ref, r.failure);
      return r.failure;
    }
    final pinned = (r as Ok<bool>).value;
    final now = state.window.messages.where((x) => x.id == m.id);
    if (now.isNotEmpty) put(now.first.copyWith(<String, dynamic>{'pinned': pinned}));
    await refreshHeader();
    return null;
  }

  /// «لازم ينقرأ»: marks the message (or takes the mark off) and shows it at once; the site's own answer follows with the next sync. Null on success.
  Future<ApiFailure?> setMustRead(Message m, bool on) async {
    final r = await ref.read(chatRepositoryProvider).setMustRead(m.id, on);
    if (!ref.mounted) return null;
    if (r is Err<void>) {
      reportIfSignedOut(ref, r.failure);
      return r.failure;
    }
    final now = state.window.messages.where((x) => x.id == m.id);
    if (now.isNotEmpty) put(now.first.copyWith(<String, dynamic>{'mustRead': on ? <String, dynamic>{'mine': false, 'acked': false} : null}));
    return null;
  }

  /// «شيل المعاينة»: the card goes at once; the site's answer follows with the next sync. Null on success.
  Future<ApiFailure?> removePreview(Message m) async {
    final r = await ref.read(chatRepositoryProvider).removePreview(m.id);
    if (!ref.mounted) return null;
    if (r is Err<void>) {
      reportIfSignedOut(ref, r.failure);
      return r.failure;
    }
    final now = state.window.messages.where((x) => x.id == m.id);
    if (now.isNotEmpty) put(now.first.copyWith(<String, dynamic>{'preview': null}));
    return null;
  }

  Future<void> unpinAll() async {
    final r = await ref.read(chatRepositoryProvider).unpinAll(id);
    if (!ref.mounted) return;
    if (r is Err<void>) {
      reportIfSignedOut(ref, r.failure);
      return;
    }
    await loadNewest(replace: true);
  }

  Future<void> refreshHeader() async {
    final head = await ref.read(chatRepositoryProvider).header(id);
    if (!ref.mounted || head is! Ok<ConversationHeader>) return;
    state = state.copyWith(header: head.value);
    unawaited(ref.read(kvStoreProvider).write(headerCacheKey(id), head.value.json));
  }

  /// Opens the window AROUND one message (a reply's original, a pinned message, a search hit) that is not in the pages the phone holds. False when the site has no such message here.
  Future<bool> loadAround(String messageId) async {
    final r = await ref.read(chatRepositoryProvider).messages(id, around: messageId);
    if (!ref.mounted) return false;
    if (r is! Ok<MessagesPage> || !r.value.messages.any((m) => m.id == messageId)) return false;
    state = state.copyWith(window: ChatMerge.fresh(r.value));
    return true;
  }

  /// Forward [messageIds] into [targetIds] (my saved chat first made when it has no id yet). Null on a refusal that stopped everything.
  Future<ForwardOutcome> forward(List<String> messageIds, List<String> targetIds, {bool withoutAuthor = false, String? comment}) async {
    final repo = ref.read(chatRepositoryProvider);
    final ids = <String>[];
    for (final t in targetIds) {
      if (t != savedPlaceholder) {
        ids.add(t);
        continue;
      }
      final saved = await repo.openSaved();
      if (!ref.mounted) return const ForwardOutcome(null, null);
      if (saved is Ok<String>) ids.add(saved.value);
    }
    if (ids.isEmpty) return const ForwardOutcome(null, null);
    final r = await repo.forwardMany(messageIds, ids, withoutAuthor: withoutAuthor, comment: comment);
    if (!ref.mounted) return const ForwardOutcome(null, null);
    if (r is Err<BulkResult>) {
      reportIfSignedOut(ref, r.failure);
      return ForwardOutcome(null, r.failure);
    }
    // a forward into THIS conversation shows at the bottom at once
    if (ids.contains(id)) unawaited(loadNewest());
    return ForwardOutcome((r as Ok<BulkResult>).value, null);
  }

  /// Delete a selection (the ones the person may go for everybody; the server judges each).
  Future<BulkResult?> deleteMany(List<String> ids) async {
    final r = await ref.read(chatRepositoryProvider).deleteMany(ids);
    if (!ref.mounted) return null;
    if (r is Err<BulkResult>) {
      reportIfSignedOut(ref, r.failure);
      return null;
    }
    await loadNewest();
    return (r as Ok<BulkResult>).value;
  }

  Future<bool> saveGif(String attachmentId) async {
    final r = await ref.read(chatRepositoryProvider).saveGif(attachmentId);
    if (r is Err<void>) reportIfSignedOut(ref, r.failure);
    return r is Ok<void>;
  }

  Future<ApiFailure?> hideForMe(String messageId) async {
    final r = await ref.read(chatRepositoryProvider).hideForMe(messageId);
    if (!ref.mounted) return null;
    if (r is Err<void>) {
      reportIfSignedOut(ref, r.failure);
      return r.failure;
    }
    hide(messageId);
    return null;
  }

  Future<ApiFailure?> join() async {
    final r = await ref.read(chatRepositoryProvider).join(id);
    if (!ref.mounted) return null;
    if (r is Err<void>) return r.failure;
    await loadNewest();
    return null;
  }
}

final conversationProvider = NotifierProvider.family<ConversationController, ConvState, String>(ConversationController.new);

// ── the outbox (unsent messages) ─────────────────────────────────────────────────────────────────────────────

class OutboxController extends Notifier<List<OutboxItem>> {
  late final Outbox _outbox;

  @override
  List<OutboxItem> build() {
    _outbox = Outbox(
      repo: ref.watch(chatRepositoryProvider),
      store: ref.read(kvStoreProvider),
      onSent: (conversationId, message) {
        ref.read(conversationProvider(conversationId).notifier).put(message);
        ref.read(chatListProvider.notifier).markReadLocally(conversationId);
      },
      onChanged: (items) {
        if (!ref.mounted) return;
        state = items;
        // a message that left the queue has no progress to show
        final progress = ref.read(uploadProgressProvider);
        if (progress.keys.any((k) => !items.any((e) => e.clientId == k))) {
          ref.read(uploadProgressProvider.notifier).keepOnly(items.map((e) => e.clientId).toSet());
        }
      },
      onProgress: (clientId, p) {
        if (ref.mounted) ref.read(uploadProgressProvider.notifier).set(clientId, p);
      },
    );
    ref.onDispose(_outbox.dispose);
    unawaited(_outbox.load().then((_) => _outbox.flush()));
    return const <OutboxItem>[];
  }

  /// Writes a message: it is drawn at once as «بانتظار الإرسال» and goes out as soon as the network allows. False when the queue is full.
  bool send(String conversationId, String body, {String? replyToId, List<LocalFile> files = const <LocalFile>[]}) =>
      _outbox.enqueue(OutboxItem(clientId: newClientId(), conversationId: conversationId, body: body.trim(), createdAt: DateTime.now().toUtc(), replyToId: replyToId, files: files));

  void retry(String clientId) => _outbox.retry(clientId);
  void remove(String clientId) => _outbox.remove(clientId);
  Future<void> flush() => _outbox.flush();
}

final outboxProvider = NotifierProvider<OutboxController, List<OutboxItem>>(OutboxController.new);

/// How much of the file on its way is sent, per message waiting in the outbox (0..1). Moves in whole percents so a big upload does not repaint the screen all the time.
class UploadProgress extends Notifier<Map<String, double>> {
  @override
  Map<String, double> build() => const <String, double>{};

  void set(String clientId, double p) {
    final old = state[clientId];
    final rounded = (p.clamp(0.0, 1.0) * 100).floor() / 100;
    if (old != null && old == rounded) return;
    state = <String, double>{...state, clientId: rounded};
  }

  void keepOnly(Set<String> ids) => state = <String, double>{for (final e in state.entries) if (ids.contains(e.key)) e.key: e.value};
}

final uploadProgressProvider = NotifierProvider<UploadProgress, Map<String, double>>(UploadProgress.new);

/// The topics of one space, asked again each time its screen opens. A failure is the answer `null`: the screen says it could not load.
final spaceTopicsProvider = FutureProvider.autoDispose.family<SpaceTopics?, String>((ref, spaceId) async {
  final r = await ref.watch(chatRepositoryProvider).spaceTopics(spaceId);
  if (r is Err<SpaceTopics>) {
    reportIfSignedOut(ref, r.failure);
    return null;
  }
  return (r as Ok<SpaceTopics>).value;
});

/// A short wait while the person is still typing: true when it ended, false when a newer word dropped this one first (its timer is cancelled with it, nothing is left pending).
Future<bool> _typedPause(Ref ref) {
  final done = Completer<bool>();
  final timer = Timer(const Duration(milliseconds: 300), () {
    if (!done.isCompleted) done.complete(true);
  });
  ref.onDispose(() {
    timer.cancel();
    if (!done.isCompleted) done.complete(false);
  });
  return done.future;
}

/// What the list's search found for [q] on the SITE (the phone's own rows are filtered on the phone at once). Null: the search failed.
final chatSearchProvider = FutureProvider.autoDispose.family<ChatSearchResult?, String>((ref, q) async {
  // a short wait: the person is still typing, a new word drops this one before it is sent
  if (!await _typedPause(ref)) return null;
  final r = await ref.watch(chatRepositoryProvider).searchChats(q);
  if (r is Err<ChatSearchResult>) {
    reportIfSignedOut(ref, r.failure);
    return null;
  }
  return (r as Ok<ChatSearchResult>).value;
});

/// The messages of one conversation that carry [q] (the in-conversation search); null: it failed.
final conversationSearchProvider = FutureProvider.autoDispose.family<List<MessageHit>?, ({String id, String q})>((ref, key) async {
  if (!await _typedPause(ref)) return null;
  final r = await ref.watch(chatRepositoryProvider).searchConversation(key.id, key.q);
  if (r is Err<List<MessageHit>>) {
    reportIfSignedOut(ref, r.failure);
    return null;
  }
  return (r as Ok<List<MessageHit>>).value;
});
