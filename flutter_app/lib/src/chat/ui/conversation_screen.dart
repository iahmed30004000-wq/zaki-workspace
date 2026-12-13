import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../net/api_result.dart';
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import '../chat_state.dart';
import '../local_file.dart';
import '../items.dart';
import '../outbox.dart';
import 'avatar.dart';
import 'bubble.dart';
import 'composer.dart';

/// One conversation (F1a): the newest messages at the bottom, older ones as you scroll up, sends that wait offline, reply / edit / delete. It opens at once from what
/// the phone kept, catches up from the server, and marks what it shows as read.
class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  final ScrollController _scroll = ScrollController();
  Message? _replyTo;
  Message? _editing;
  bool _showToNewest = false;
  bool _joining = false;
  late final ConversationRegistry _registry = ref.read(conversationRegistryProvider);

  @override
  void initState() {
    super.initState();
    _registry.open.add(widget.id);
    _scroll.addListener(_onScroll);
    // coming back to a conversation that was kept: the newest page again (the controller's first load covers a new one)
    Future<void>.microtask(() {
      if (!mounted) return;
      final w = ref.read(conversationProvider(widget.id)).window;
      if (w.loaded) unawaited(ref.read(conversationProvider(widget.id).notifier).loadNewest());
    });
  }

  @override
  void dispose() {
    _registry.open.remove(widget.id);
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    final far = pos.pixels > 400;
    if (far != _showToNewest) setState(() => _showToNewest = far);
    // the list is reversed: its «max» is the oldest message
    if (pos.pixels > pos.maxScrollExtent - 600) unawaited(ref.read(conversationProvider(widget.id).notifier).loadOlder());
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final state = ref.watch(conversationProvider(widget.id));
    final pending = ref.watch(outboxProvider).where((o) => o.conversationId == widget.id).toList(growable: false);
    final header = state.header;
    final row = ref.watch(chatListProvider.select((s) => s.rows.where((r) => r.id == widget.id).firstOrNull));
    final title = header?.title ?? row?.title ?? tr('chatc.title_fallback');
    final group = (header?.kind ?? row?.kind) != 'DM';
    final items = buildItems(messages: state.window.messages, pending: pending, firstUnreadId: state.window.firstUnreadId, group: group);
    final reversed = items.reversed.toList(growable: false);
    final me = header?.me;
    return Scaffold(
      backgroundColor: c.chatWallpaper,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: <Widget>[
          ZkAvatar(name: title, url: header?.peerAvatarUrl ?? row?.avatarUrl, size: 38, emoji: header?.emoji ?? row?.emoji),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              if (_subtitle(header, row) case final sub?) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.fgMuted)),
            ]),
          ),
        ]),
        leading: IconButton(key: const Key('conv-back'), tooltip: tr('chatc.back'), icon: const Icon(Icons.arrow_forward), onPressed: () => context.canPop() ? context.pop() : context.go('/')),
      ),
      body: Column(children: <Widget>[
        if (header != null && me != null && me.oversight) Container(width: double.infinity, color: c.surface2, padding: const EdgeInsets.all(8), child: Text(tr('chatc.oversight_banner'), style: TextStyle(fontSize: 13, color: c.fgMuted))),
        if (state.failure != null && state.failure!.offline) Container(key: const Key('quiet-bar'), width: double.infinity, color: c.surface2, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), child: Text(state.failure!.message, style: TextStyle(fontSize: 13, color: c.fgMuted))),
        Expanded(child: _body(state, reversed, group)),
        _bottom(header),
      ]),
      floatingActionButton: _showToNewest
          ? FloatingActionButton.small(key: const Key('to-newest'), tooltip: tr('chatc.to_newest'), onPressed: () => _scroll.animateTo(0, duration: const Duration(milliseconds: 180), curve: Curves.easeOut), child: const Icon(Icons.keyboard_arrow_down))
          : null,
    );
  }

  String? _subtitle(ConversationHeader? h, ChatRow? row) {
    final kind = h?.kind ?? row?.kind;
    if (kind == 'DM') return null;
    final n = h?.memberCount ?? 0;
    return n > 0 ? trPlural('chatc.members', n) : null;
  }

  Widget _body(ConvState state, List<ChatItem> reversed, bool group) {
    final c = ref.zk;
    if (state.gone) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(state.failure?.message ?? tr('chat.not_found'), textAlign: TextAlign.center)));
    if (!state.window.loaded && reversed.isEmpty) return Center(child: Text(tr('chatc.loading'), style: TextStyle(color: c.fgMuted)));
    if (state.window.loaded && reversed.isEmpty) {
      if (state.failure != null && !state.failure!.offline) return Center(child: Text(tr('chatc.load_failed')));
      return Center(child: Text(tr('chatc.empty'), style: TextStyle(color: c.fgMuted)));
    }
    return ListView.builder(
      key: const Key('messages'),
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      itemCount: reversed.length + (state.loadingOlder ? 1 : 0),
      itemBuilder: (context, i) {
        if (i >= reversed.length) return const Padding(padding: EdgeInsets.all(12), child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))));
        final item = reversed[i];
        return switch (item) {
          DayItem() => CenterPill(key: ValueKey<String>(item.key), text: fmtDayHeading(item.day)),
          UnreadItem() => CenterPill(key: ValueKey<String>(item.key), text: trPlural('chatc.new_below', item.count), strong: true),
          MessageItem() => MessageBubble(key: ValueKey<String>(item.key), item: item, group: group, onLongPress: _menu),
          PendingItem() => PendingBubble(
              key: ValueKey<String>(item.key),
              item: item,
              onRetry: () => ref.read(outboxProvider.notifier).retry(item.item.clientId),
              onDelete: () => ref.read(outboxProvider.notifier).remove(item.item.clientId),
              onEdit: () => _editPending(item.item),
            ),
        };
      },
    );
  }

  Widget _bottom(ConversationHeader? header) {
    if (header == null) return const SizedBox.shrink();
    final me = header.me;
    final key = writeBarKey(canPost: me.canPost, closed: header.closed, muted: me.muted, oversight: me.oversight, postingPolicy: header.postingPolicy);
    if (key != null) {
      return WriteBar(text: me.canJoin ? tr('chatc.join_hint') : tr(key), onJoin: me.canJoin ? _join : null, joining: _joining);
    }
    return Composer(
      onSend: _send,
      onVoice: (voice) => _send('', <LocalFile>[voice]),
      onGif: _sendGif,
      onTyping: () => unawaited(ref.read(chatRepositoryProvider).typing(widget.id)),
      context: _editing != null
          ? ComposerContext.edit(text: _editing!.body ?? '')
          : _replyTo != null
              ? ComposerContext.reply(title: tr('appshell.chat.reply_to', <String, Object?>{'name': _replyTo!.authorName}), text: _replyTo!.body ?? '')
              : null,
      onCancelContext: () => setState(() {
        _editing = null;
        _replyTo = null;
      }),
    );
  }

  Future<void> _join() async {
    setState(() => _joining = true);
    final failure = await ref.read(conversationProvider(widget.id).notifier).join();
    if (!mounted) return;
    setState(() => _joining = false);
    if (failure != null) _toast(tr('chatc.join_failed'));
  }

  void _send(String text, [List<LocalFile> files = const <LocalFile>[]]) {
    final editing = _editing;
    if (editing != null) {
      setState(() => _editing = null);
      unawaited(_saveEdit(editing, text));
      return;
    }
    final ok = ref.read(outboxProvider.notifier).send(widget.id, text, replyToId: _replyTo?.id, files: files);
    if (!ok) {
      _toast(tr('outbox.full'));
      return;
    }
    setState(() => _replyTo = null);
    // the new message is at the bottom: the person sees it
    if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 150), curve: Curves.easeOut);
  }

  /// A GIF of mine goes in one tap and needs the network at once (the server finds the file): when it fails the person is told, nothing waits in the outbox.
  Future<void> _sendGif(Gif g) async {
    final r = await ref.read(chatRepositoryProvider).sendGif(widget.id, savedId: g.savedId, attachmentId: g.attachmentId, replyToId: _replyTo?.id, clientId: newClientId());
    if (!mounted) return;
    if (r is Ok<Message>) {
      ref.read(conversationProvider(widget.id).notifier).put(r.value);
      setState(() => _replyTo = null);
      if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 150), curve: Curves.easeOut);
    } else {
      _toast(tr('gifs.send_failed'));
    }
  }

  Future<void> _saveEdit(Message m, String text) async {
    if (text == (m.body ?? '')) return;
    final failure = await ref.read(conversationProvider(widget.id).notifier).edit(m.id, text);
    if (failure != null && mounted) _toast(failure.message);
  }

  void _editPending(OutboxItem item) {
    // a message that could not be sent is taken back into the field to be changed, and leaves the queue
    ref.read(outboxProvider.notifier).remove(item.clientId);
    setState(() {
      _editing = null;
      _replyTo = null;
    });
    unawaited(copyText(item.body));
    _toast(tr('outbox.copied'));
  }

  void _toast(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _menu(Message m) async {
    final header = ref.read(conversationProvider(widget.id)).header;
    final canPost = header?.me.canPost ?? false;
    final canModerate = header?.me.canModerate ?? false;
    if (m.deleted) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          if (canPost) ListTile(key: const Key('menu-reply'), leading: const Icon(Icons.reply), title: Text(tr('chatc.menu.reply')), onTap: () => Navigator.of(ctx).pop('reply')),
          if ((m.body ?? '').isNotEmpty) ListTile(key: const Key('menu-copy'), leading: const Icon(Icons.copy), title: Text(tr('chatc.menu.copy')), onTap: () => Navigator.of(ctx).pop('copy')),
          if (m.mine && canPost && (m.kind == 'TEXT') && (m.body ?? '').isNotEmpty) ListTile(key: const Key('menu-edit'), leading: const Icon(Icons.edit), title: Text(tr('chatc.menu.edit')), onTap: () => Navigator.of(ctx).pop('edit')),
          if (m.mine || canModerate) ListTile(key: const Key('menu-delete'), leading: Icon(Icons.delete, color: ref.zk.danger), title: Text(tr('chatc.menu.delete'), style: TextStyle(color: ref.zk.danger)), onTap: () => Navigator.of(ctx).pop('delete')),
        ]),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'reply':
        setState(() {
          _replyTo = m;
          _editing = null;
        });
      case 'copy':
        await copyText(m.body ?? '');
        if (mounted) _toast(tr('chatc.menu.copied'));
      case 'edit':
        setState(() {
          _editing = m;
          _replyTo = null;
        });
      case 'delete':
        await _confirmDelete(m);
    }
  }

  Future<void> _confirmDelete(Message m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('chatc.menu.delete_title')),
        content: Text(tr(m.mine ? 'chatc.menu.delete_body_mine' : 'chatc.menu.delete_body_other')),
        actions: <Widget>[
          TextButton(key: const Key('delete-cancel'), onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('chatc.cancel'))),
          TextButton(key: const Key('delete-confirm'), onPressed: () => Navigator.of(ctx).pop(true), child: Text(tr('chatc.menu.delete'), style: TextStyle(color: ref.zk.danger))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final failure = await ref.read(conversationProvider(widget.id).notifier).deleteForAll(m.id);
    if (failure != null && mounted) _toast(failure.message);
  }
}
