import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../chat/chat_state.dart';

/// How many chats wait unread, for the icon by the clock (Telegram Desktop counts the chats whose notifications are on: a muted one is not shouting).
final trayUnreadProvider = Provider<int>((ref) {
  final rows = ref.watch(chatListProvider.select((s) => s.rows));
  var n = 0;
  for (final r in rows) {
    if (r.hasUnread && !r.muted && !r.archivedByMe) n++;
  }
  return n;
});
