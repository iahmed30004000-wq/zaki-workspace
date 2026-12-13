import 'chat_models.dart';

/// One conversation as the phone holds it: a window of messages (oldest first) and what lies beyond it.
class ConvWindow {
  const ConvWindow({
    this.messages = const <Message>[],
    this.hasOlder = false,
    this.hasNewer = false,
    this.readers = const <Reader>[],
    this.firstUnreadId,
    this.loaded = false,
  });

  final List<Message> messages;
  final bool hasOlder;

  /// true while the window does not reach the newest message (a jump to an old reply): new messages are not appended then
  final bool hasNewer;
  final List<Reader> readers;
  final String? firstUnreadId;
  final bool loaded;

  ConvWindow copyWith({List<Message>? messages, bool? hasOlder, bool? hasNewer, List<Reader>? readers, String? firstUnreadId, bool? loaded}) => ConvWindow(
        messages: messages ?? this.messages,
        hasOlder: hasOlder ?? this.hasOlder,
        hasNewer: hasNewer ?? this.hasNewer,
        readers: readers ?? this.readers,
        firstUnreadId: firstUnreadId ?? this.firstUnreadId,
        loaded: loaded ?? this.loaded,
      );
}

int _byTime(Message a, Message b) {
  final c = a.createdAt.compareTo(b.createdAt);
  return c != 0 ? c : a.id.compareTo(b.id);
}

/// HOW WHAT ARRIVES IS FOLDED INTO WHAT THE PHONE HOLDS. Pure (unit-tested): the list's rows, a conversation's window, the read and delivered marks.
/// The server is the truth: a message it sends replaces the phone's copy of the same id, never the other way round.
class ChatMerge {
  const ChatMerge._();

  /// Rows the server changed replace the phone's rows of the same id; removed ones (left, made private) go. Which NEW rows join is the site's own rule
  /// (`mergeRowsIntoList`): in the one list (`all`) a topic lives inside its space's row, so a topic row only replaces one already shown.
  static List<ChatRow> rows(List<ChatRow> current, List<ChatRow> incoming, Iterable<String> removed, {String scope = 'all', String? spaceId}) {
    final gone = removed.toSet();
    if (incoming.isEmpty && gone.isEmpty) return current;
    final have = current.map((r) => r.id).toSet();
    final take = incoming.where((r) {
      if (gone.contains(r.id)) return false;
      if (scope == 'all') return r.kind != 'TOPIC' || have.contains(r.id);
      if (r.kind == 'SPACE') return false;
      return have.contains(r.id) || r.space?.id == spaceId || r.kind == 'DM' || r.kind == 'GROUP';
    });
    final byId = <String, ChatRow>{for (final r in current) if (!gone.contains(r.id)) r.id: r};
    for (final r in take) {
      byId[r.id] = r;
    }
    return byId.values.toList(growable: false);
  }

  /// The list's order: my pins first, then the newest message first (a row with no message last).
  static List<ChatRow> ordered(List<ChatRow> rows) {
    final sorted = rows.toList();
    sorted.sort((a, b) {
      if (a.pinnedByMe != b.pinnedByMe) return a.pinnedByMe ? -1 : 1;
      return (b.lastMessage?.at ?? '').compareTo(a.lastMessage?.at ?? '');
    });
    return sorted;
  }

  /// Messages of this conversation that arrived (the live line's catch-up, a send's answer, an edit): the same id is replaced in place; a new one joins the
  /// window only when the window reaches the newest message ([ConvWindow.hasNewer] false). Hidden ones («حذف عندي») go.
  /// [onlyKnown]: a message the window does not hold is ignored (the live line's broadcast to every conversation: a message belongs to ONE, and only that one asks for it).
  static ConvWindow window(ConvWindow w, List<Message> incoming, {Iterable<String> hidden = const <String>[], bool onlyKnown = false}) {
    final gone = hidden.toSet();
    if (incoming.isEmpty && gone.isEmpty) return w;
    final byId = <String, Message>{for (final m in w.messages) if (!gone.contains(m.id)) m.id: m};
    for (final m in incoming) {
      if (gone.contains(m.id)) continue;
      if (byId.containsKey(m.id) || (!onlyKnown && !w.hasNewer)) byId[m.id] = m;
    }
    return w.copyWith(messages: byId.values.toList()..sort(_byTime));
  }

  /// An older page (scrolling up) joins in front; a newer one (scrolling down after a jump) behind. Duplicates collapse.
  static ConvWindow page(ConvWindow w, MessagesPage p, {required bool older}) {
    final merged = window(w.copyWith(hasNewer: false), p.messages).messages;
    if (older) {
      final seen = <String>{};
      final readers = <Reader>[for (final r in <Reader>[...w.readers, ...p.readers]) if (seen.add(r.userId)) r];
      return w.copyWith(messages: merged, hasOlder: p.hasOlder, readers: readers, loaded: true);
    }
    return w.copyWith(messages: merged, hasNewer: p.hasNewer, readers: p.readers.isEmpty ? w.readers : p.readers, loaded: true);
  }

  /// The newest page asked for again, folded into the window: the older pages already scrolled to stay. A window opened on an old message (`hasNewer`) is left
  /// alone; a window the page does not meet (more new messages than one page while away) is replaced, so no hole is ever drawn.
  static ConvWindow newest(ConvWindow w, MessagesPage p) {
    if (!w.loaded || w.messages.isEmpty) return fresh(p);
    if (w.hasNewer) return w;
    if (p.messages.isEmpty) return w.copyWith(readers: p.readers.isEmpty ? w.readers : p.readers);
    final pageFirst = p.messages.first;
    if (p.hasOlder && w.messages.last.createdAt.isBefore(pageFirst.createdAt)) return fresh(p);
    final merged = window(w, p.messages).messages;
    final hasOlder = !w.messages.first.createdAt.isBefore(pageFirst.createdAt) ? p.hasOlder : w.hasOlder;
    return w.copyWith(messages: merged, hasOlder: hasOlder, readers: p.readers.isEmpty ? w.readers : p.readers);
  }

  /// The newest window, fetched fresh: it replaces the phone's (an answer of the server is the truth).
  static ConvWindow fresh(MessagesPage p) =>
      ConvWindow(messages: p.messages.toList()..sort(_byTime), hasOlder: p.hasOlder, hasNewer: p.hasNewer, readers: p.readers, firstUnreadId: p.firstUnreadId, loaded: true);

  /// Somebody else read (or got) the conversation up to [at]: my own messages up to then say so. Read wins over delivered, and a mark never goes back.
  static ConvWindow marks(ConvWindow w, {required String userId, required String at, required bool read, required String me}) {
    if (userId == me || at.isEmpty) return w;
    final cut = DateTime.tryParse(at);
    if (cut == null) return w;
    var changed = false;
    final messages = <Message>[
      for (final m in w.messages)
        if (!m.mine || m.status == null || m.createdAt.isAfter(cut))
          m
        else if (read && m.status != 'read')
          () {
            changed = true;
            return m.copyWith(<String, dynamic>{'status': 'read'});
          }()
        else if (!read && m.status == 'sent')
          () {
            changed = true;
            return m.copyWith(<String, dynamic>{'status': 'delivered'});
          }()
        else
          m,
    ];
    return changed ? w.copyWith(messages: messages) : w;
  }
}

/// A tab of the list: a built-in one, or one of the person's own folders.
class ListTab {
  const ListTab(this.key, {this.folder});
  final String key;
  final ChatFolder? folder;

  static const ListTab all = ListTab('all');
  static const ListTab unread = ListTab('unread');
  static const ListTab dms = ListTab('dm');
  static const ListTab spaces = ListTab('spaces');
  static const ListTab mentions = ListTab('mentions');
  static const ListTab archive = ListTab('archive');
  static ListTab custom(ChatFolder f) => ListTab('f:${f.id}', folder: f);

  @override
  bool operator ==(Object other) => other is ListTab && other.key == key;
  @override
  int get hashCode => key.hashCode;
}

/// Which rows a tab shows: the site's own rules (src/lib/chat/folders.ts, list-folders.ts). Pure (unit-tested).
class ChatFilter {
  const ChatFilter._();

  static List<ChatRow> of(List<ChatRow> rows, ListTab tab) {
    if (tab.folder != null) return rows.where((r) => includes(r, tab.folder!)).toList(growable: false);
    switch (tab.key) {
      case 'archive':
        return rows.where((r) => r.archivedByMe).toList(growable: false);
      case 'unread':
        return rows.where((r) => !r.archivedByMe && r.hasUnread).toList(growable: false);
      case 'dm':
        return rows.where((r) => !r.archivedByMe && r.isPrivate).toList(growable: false);
      case 'spaces':
        return rows.where((r) => !r.archivedByMe && !r.isPrivate).toList(growable: false);
      case 'mentions':
        return rows.where((r) => !r.archivedByMe && r.mentionsUnread > 0).toList(growable: false);
      default:
        // an archived chat lives in «الأرشيف» only
        return rows.where((r) => !r.archivedByMe).toList(growable: false);
    }
  }

  static bool includes(ChatRow r, ChatFolder f) {
    final i = f.include;
    bool flag(Map<String, dynamic> m, String k) => m[k] == true;
    List<String> ids(String k) => i[k] is List ? <String>[for (final e in i[k] as List) if (e is String) e] : const <String>[];
    final wanted = (flag(i, 'dms') && r.isPrivate) ||
        (flag(i, 'spaces') && !r.isPrivate) ||
        (flag(i, 'mentions') && r.mentionsUnread > 0) ||
        ids('conversationIds').contains(r.id) ||
        ids('spaceIds').any((s) => r.space?.id == s || (r.kind == 'SPACE' && r.id == s));
    if (!wanted) return false;
    if (flag(f.exclude, 'muted') && r.muted) return false;
    if (flag(f.exclude, 'read') && !r.hasUnread) return false;
    if (flag(f.exclude, 'archived') && r.archivedByMe) return false;
    return true;
  }

  /// The number on a tab: the chats with something waiting (an archived one never counts outside «الأرشيف»).
  static int badge(List<ChatRow> rows, ListTab tab) => of(rows, tab).where((r) => r.hasUnread && (tab == ListTab.archive || !r.archivedByMe)).length;
}


/// My reaction toggled on a message, drawn before the server answers: the same emoji again takes mine away (the chip goes at zero), a new one is added with me in it.
/// The site allows twelve different emoji at most; the server refuses the thirteenth and the phone puts the old chips back. Pure.
List<Map<String, dynamic>> reactionsToggled(List<Reaction> old, String emoji) {
  final out = <Map<String, dynamic>>[];
  var found = false;
  for (final r in old) {
    if (r.emoji != emoji) {
      out.add(<String, dynamic>{...r.json});
      continue;
    }
    found = true;
    final count = r.mine ? r.count - 1 : r.count + 1;
    if (count > 0) out.add(<String, dynamic>{...r.json, 'count': count, 'mine': !r.mine});
  }
  if (!found) out.add(<String, dynamic>{'emoji': emoji, 'count': 1, 'mine': true});
  return out;
}
