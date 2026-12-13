import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import '../chat_state.dart';
import 'avatar.dart';

/// The site's answer to the chat list's search (F1c): chats, people and messages under the phone's own filtered rows. [onChat] opens a chat or a space,
/// [onPerson] opens (or makes) the private chat with a person, [onMessage] opens the conversation at that message.
class ChatSearchSections extends ConsumerWidget {
  const ChatSearchSections({super.key, required this.query, required this.knownIds, required this.nothingAbove, required this.emptyText, required this.onChat, required this.onPerson, required this.onMessage});
  final String query;

  /// Chats the list already shows above (not repeated).
  final Set<String> knownIds;

  /// The phone's own list shows nothing for this search: an empty answer says so.
  final bool nothingAbove;

  /// What the list says when it finds nothing at all («ما لقينا شي بهالاسم»).
  final String emptyText;
  final void Function(ChatHit hit) onChat;
  final void Function(PersonHit person) onPerson;
  final void Function(MessageHit hit) onMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final answer = ref.watch(chatSearchProvider(query));
    Widget text(String t, {Key? k}) => Padding(padding: const EdgeInsets.all(20), child: Center(child: Text(t, key: k, style: TextStyle(color: c.fgMuted))));
    Widget note(String key, {Key? k}) => text(tr(key), k: k);
    // the site could not be asked: its words are said under what the phone itself found (or under «ما لقينا شي»)
    Widget failed() => nothingAbove ? Column(children: <Widget>[text(emptyText, k: const Key('search-none')), note('chatls.failed', k: const Key('search-failed'))]) : note('chatls.failed', k: const Key('search-failed'));
    return answer.when(
      // nothing on the phone and the site not answered yet: the phone's own «ما لقينا شي» stays, with «عم ندوّر…» under it
      loading: () => nothingAbove ? Column(children: <Widget>[text(emptyText, k: const Key('search-none')), note('chatls.searching', k: const Key('search-loading'))]) : note('chatls.searching', k: const Key('search-loading')),
      error: (_, _) => failed(),
      data: (r) {
        if (r == null) return failed();
        final chats = r.chats.where((h) => !knownIds.contains(h.id)).toList(growable: false);
        if (chats.isEmpty && r.people.isEmpty && r.messages.isEmpty) return nothingAbove ? text(emptyText, k: const Key('search-none')) : const SizedBox.shrink();
        Widget header(String key) => Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Text(tr(key), style: TextStyle(fontSize: 13, color: c.fgMuted, fontWeight: FontWeight.w700)));
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          if (chats.isNotEmpty) ...<Widget>[
            header('chatls.chats'),
            for (final h in chats)
              ListTile(
                key: Key('hit-chat-${h.id}'),
                leading: ZkAvatar(name: h.title, size: 40, emoji: h.emoji),
                title: Text(h.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: h.kind == 'SPACE' ? Text(tr('chatls.space')) : (h.context == null ? null : Text(h.context!, maxLines: 1, overflow: TextOverflow.ellipsis)),
                onTap: () => onChat(h),
              ),
          ],
          if (r.people.isNotEmpty) ...<Widget>[
            header('chatls.people'),
            for (final p in r.people)
              ListTile(
                key: Key('hit-person-${p.id}'),
                leading: ZkAvatar(name: p.name, url: p.avatarUrl, size: 40),
                title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: (p.jobTitle ?? '').isEmpty ? null : Text(p.jobTitle!, maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () => onPerson(p),
              ),
          ],
          if (r.messages.isNotEmpty) ...<Widget>[
            header('chatls.messages'),
            for (final m in r.messages) MessageHitTile(key: Key('hit-message-${m.id}'), hit: m, showWhere: true, onTap: () => onMessage(m)),
          ],
        ]);
      },
    );
  }
}

/// One found message: who wrote it and when, the piece around the words, and (in the list's search) which conversation it is in.
class MessageHitTile extends ConsumerWidget {
  const MessageHitTile({super.key, required this.hit, required this.onTap, this.showWhere = false});
  final MessageHit hit;
  final VoidCallback onTap;
  final bool showWhere;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final at = hit.at;
    return ListTile(
      onTap: onTap,
      title: Text(showWhere ? '${hit.conversationTitle} · ${hit.authorName}' : hit.authorName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
      subtitle: Text(hit.snippet, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: at == null ? null : Text(fmtShort(at.toLocal()), style: TextStyle(fontSize: 12, color: c.fgMuted)),
    );
  }
}
