import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../net/api_result.dart';
import '../auth/session.dart' show sessionProvider;
import '../sounds/chat_sounds.dart';
import 'chat_state.dart';

/// THE LIVE LINE WHILE THE APP IS ON SCREEN: it asks the site «what changed after my cursor?» (`GET /api/chat/sync`: ids and presented messages, never more than the
/// person may read) and folds the answer into the list and the conversations. The cursor of an answer is the next `after`. While the phone is in the pocket the
/// line is F0b's (the Android service); this one runs only while the app is open, quickly while a conversation is on screen and slowly otherwise.
class ChatLive {
  ChatLive(this.ref, {this.fast = const Duration(seconds: 3), this.slow = const Duration(seconds: 10)});

  final Ref ref;
  final Duration fast;
  final Duration slow;

  String? _cursor;
  Timer? _timer;
  bool _running = false;
  bool _busy = false;

  String? get cursor => _cursor;
  bool get running => _running;

  void start() {
    if (_running) return;
    _running = true;
    unawaited(poke());
  }

  void stop() {
    _running = false;
    _timer?.cancel();
    _timer = null;
  }

  /// Ask now (the app came back, a message was sent), then keep the rhythm.
  Future<void> poke() async {
    if (!_running || _busy) return;
    _busy = true;
    _timer?.cancel();
    var again = false;
    try {
      again = await tick();
    } finally {
      _busy = false;
    }
    if (!_running) return;
    final registry = ref.read(conversationRegistryProvider);
    _timer = Timer(again ? Duration.zero : (registry.open.isEmpty ? slow : fast), () => unawaited(poke()));
  }

  /// One round. True when the server has more to give right now.
  Future<bool> tick() async {
    final repo = ref.read(chatRepositoryProvider);
    final r = await repo.sync(after: _cursor);
    if (r is Err<dynamic>) {
      reportIfSignedOut(ref, (r as Err).failure);
      return false;
    }
    final s = (r as Ok).value;
    final first = _cursor == null;
    _cursor = s.cursor.isEmpty ? _cursor : s.cursor;
    if (first) return false; // the first answer is only «where is now»: the screens fetch their own newest page
    final registry = ref.read(conversationRegistryProvider);
    if (s.reset) {
      await reloadAll();
      return false;
    }
    // the chat's sounds: a message that just arrived here or in another chat (the site's `ChatSoundsHost` and the open conversation's own arrival sound)
    final me = ref.read(sessionProvider).me?.id;
    if (me != null && me.isNotEmpty) ref.read(chatSoundsProvider).onSync(rows: s.rows, messages: s.messages, open: registry.open, meId: me);
    final list = ref.read(chatListProvider.notifier);
    list.apply(s.rows, s.removed);
    for (final id in registry.alive.toList()) {
      final c = ref.read(conversationProvider(id).notifier);
      if (s.removed.contains(id)) {
        unawaited(c.loadNewest(replace: true));
        continue;
      }
      c.applyIncoming(s.messages, hidden: s.hidden);
    }
    for (final m in s.reads) {
      if (registry.alive.contains(m.conversationId)) ref.read(conversationProvider(m.conversationId).notifier).applyMarks(m.userId, m.at, read: true);
    }
    for (final m in s.delivered) {
      if (registry.alive.contains(m.conversationId)) ref.read(conversationProvider(m.conversationId).notifier).applyMarks(m.userId, m.at, read: false);
    }
    // a conversation on screen whose row changed is caught up with `after=` its newest message, so a burst is never drawn out of order
    for (final row in s.rows) {
      if (row.kind != 'SPACE' && registry.open.contains(row.id)) unawaited(ref.read(conversationProvider(row.id).notifier).loadNewer());
    }
    return s.more;
  }

  /// The line lost too much (`reset`): the list and the conversations on screen are fetched again.
  Future<void> reloadAll() async {
    await ref.read(chatListProvider.notifier).refresh();
    for (final id in ref.read(conversationRegistryProvider).open.toList()) {
      await ref.read(conversationProvider(id).notifier).loadNewest(replace: true);
    }
  }
}

final chatLiveProvider = Provider<ChatLive>((ref) {
  final live = ChatLive(ref);
  ref.onDispose(live.stop);
  return live;
});
