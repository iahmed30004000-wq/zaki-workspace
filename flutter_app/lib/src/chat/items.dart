import '../i18n/dates.dart';
import '../i18n/i18n.dart';
import 'chat_models.dart';
import 'outbox.dart';

/// What the conversation list draws, oldest first. Built by [buildItems] (pure, unit-tested).
sealed class ChatItem {
  const ChatItem();
  String get key;
}

class DayItem extends ChatItem {
  const DayItem(this.day);
  final DateTime day;
  @override
  String get key => 'day-${day.year}-${day.month}-${day.day}';
}

class UnreadItem extends ChatItem {
  const UnreadItem(this.count);
  final int count;
  @override
  String get key => 'unread-divider';
}

class MessageItem extends ChatItem {
  const MessageItem(this.message, {this.firstInRun = true, this.lastInRun = true, this.showAuthor = false});
  final Message message;

  /// The first and the last bubble of a run of the same author (the corners and the tail follow it).
  final bool firstInRun;
  final bool lastInRun;

  /// A group draws the author's name above the first bubble of an incoming run.
  final bool showAuthor;
  @override
  String get key => 'm-${message.id}';
}

class PendingItem extends ChatItem {
  const PendingItem(this.item, {this.firstInRun = true});
  final OutboxItem item;
  final bool firstInRun;
  @override
  String get key => 'p-${item.clientId}';
}

const Duration runGap = Duration(minutes: 5);

/// The items of a conversation: a heading for every day, an unread divider before the first unread message, runs of the same author, and the person's own
/// unsent messages at the end. A pending message the server already confirmed (its `clientId` is in the window) is not drawn twice.
List<ChatItem> buildItems({
  required List<Message> messages,
  List<OutboxItem> pending = const <OutboxItem>[],
  String? firstUnreadId,
  bool group = false,
}) {
  final out = <ChatItem>[];
  Message? prev;
  DateTime? prevDay;
  var unreadShown = false;
  final known = <String>{for (final m in messages) if (m.clientId != null) m.clientId!};
  for (var i = 0; i < messages.length; i++) {
    final m = messages[i];
    final day = m.createdAt.toLocal();
    if (prevDay == null || !sameDay(prevDay, day)) {
      out.add(DayItem(DateTime(day.year, day.month, day.day)));
      prev = null;
    }
    prevDay = day;
    if (!unreadShown && firstUnreadId != null && m.id == firstUnreadId && !m.mine) {
      unreadShown = true;
      final count = messages.skip(i).where((x) => !x.mine && !x.isSystem).length;
      out.add(UnreadItem(count));
      prev = null;
    }
    final next = i + 1 < messages.length ? messages[i + 1] : null;
    final sameAsPrev = prev != null && _sameRun(prev, m);
    final sameAsNext = next != null && sameDay(next.createdAt, m.createdAt) && _sameRun(m, next) && !(firstUnreadId != null && next.id == firstUnreadId && !unreadShown);
    out.add(MessageItem(m, firstInRun: !sameAsPrev, lastInRun: !sameAsNext, showAuthor: group && !m.mine && !m.isSystem && !sameAsPrev));
    prev = m;
  }
  var firstPending = true;
  for (final p in pending) {
    if (known.contains(p.clientId)) continue;
    final day = p.createdAt.toLocal();
    if (prevDay == null || !sameDay(prevDay, day)) {
      out.add(DayItem(DateTime(day.year, day.month, day.day)));
      prevDay = day;
    }
    out.add(PendingItem(p, firstInRun: firstPending && !(prev != null && prev.mine && p.createdAt.difference(prev.createdAt) < runGap)));
    firstPending = false;
  }
  return out;
}

bool _sameRun(Message a, Message b) {
  if (a.isSystem || b.isSystem) return false;
  if (a.authorId != b.authorId || a.mine != b.mine) return false;
  return b.createdAt.difference(a.createdAt).abs() < runGap;
}

/// The sentence of a system line («تثبيت رسالة بواسطة سارة»): the site's own `chatc.sys.*`, an unknown key reads as a neutral update. Pure.
String systemSentence(Message m) {
  final key = 'chatc.sys.${m.systemKey}';
  final template = m.systemKey.isNotEmpty && hasWord(key) ? key : 'chatc.sys.other';
  final params = <String, Object?>{for (final e in m.systemParams.entries) e.key: e.value, 'name': m.authorName};
  return tr(template, params);
}
