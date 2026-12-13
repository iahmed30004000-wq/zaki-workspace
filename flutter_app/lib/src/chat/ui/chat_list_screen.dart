import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../filters/filter_bar.dart';
import '../../filters/filter_state.dart';
import '../../filters/list_filter.dart';
import '../../filters/list_specs.dart';
import '../../i18n/i18n.dart';
import '../../work/ui/work_widgets.dart' show LoadingNote;
import '../../net/api_result.dart';
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import '../chat_state.dart';
import '../merge.dart';
import '../mute.dart';
import '../outbox.dart';
import 'chat_row_tile.dart';
import 'new_chat_sheet.dart';
import 'search_results.dart';

/// The tabs of the list in the order the site shows them: the built-in ones, then the person's own folders.
List<ListTab> tabsOf(List<ChatFolder> folders, List<ChatRow> rows) => <ListTab>[
      ListTab.all,
      ListTab.unread,
      ListTab.dms,
      ListTab.spaces,
      if (rows.any((r) => r.mentionsUnread > 0)) ListTab.mentions,
      for (final f in folders) ListTab.custom(f),
    ];

String tabLabel(ListTab t) {
  if (t.folder != null) return '${t.folder!.emoji ?? ''} ${t.folder!.name}'.trim();
  return tr(switch (t.key) {
    'unread' => 'chatui.folder.unread',
    'dm' => 'chatui.folder.dm',
    'spaces' => 'chatui.folder.spaces',
    'mentions' => 'chatui.folder.mentions',
    _ => 'chatui.folder.all',
  });
}

String emptyText(ListTab tab, String query) {
  if (query.isNotEmpty) return tr('chatui.empty.search', <String, Object?>{'query': query});
  if (tab.folder != null) return tr('chatui.empty.custom');
  return tr(switch (tab.key) {
    'unread' => 'chatui.empty.unread',
    'dm' => 'chatui.empty.dm',
    'spaces' => 'chatui.empty.spaces',
    'mentions' => 'chatui.empty.mentions',
    _ => 'chatui.empty.all',
  });
}

/// Rows whose title or last line holds [query] (the person typed it in the search field). Pure.
List<ChatRow> searchRows(List<ChatRow> rows, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return rows;
  return rows.where((r) => r.title.toLowerCase().contains(q) || (r.lastMessage?.preview ?? '').toLowerCase().contains(q)).toList(growable: false);
}

/// THE CHAT LIST (F1a): folders on top, the person's chats under them, newest first with their pins on top. It opens at once from what the phone kept and says
/// calmly when the network is down (a quiet bar, never an error page over a list).
class ChatListScreen extends ConsumerStatefulWidget {
  const ChatListScreen({super.key});

  @override
  ConsumerState<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends ConsumerState<ChatListScreen> {
  ListTab _tab = ListTab.all;
  String _query = '';
  bool _searching = false;
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final state = ref.watch(chatListProvider);
    final tabs = tabsOf(state.folders, state.rows);
    final tab = tabs.contains(_tab) ? _tab : ListTab.all;
    final byTab = ChatFilter.of(state.rows, tab);
    final rows = searchRows(applyFilter(byTab, ref.watch(filterProvider(chatsSpec.key)), chatsSpec), _query);
    final pendingOut = ref.watch(outboxProvider);
    final searchQuery = _query.trim();
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                key: const Key('chat-search'),
                controller: _search,
                autofocus: true,
                decoration: InputDecoration(hintText: tr('chatui.search.placeholder'), border: InputBorder.none),
                onChanged: (v) => setState(() => _query = v),
              )
            : Text(tr('chath.title')),
        actions: <Widget>[
          IconButton(
            key: const Key('chat-search-toggle'),
            tooltip: _searching ? tr('chatui.search.clear') : tr('chatui.search.placeholder'),
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) {
                _query = '';
                _search.clear();
              }
            }),
          ),
          IconButton(key: const Key('open-me'), tooltip: tr('appshell.home_title'), icon: const Icon(Icons.more_vert), onPressed: () => context.push('/me')),
        ],
      ),
      floatingActionButton: FloatingActionButton(key: const Key('new-chat'), tooltip: tr('chath.new_dm'), onPressed: _newChat, child: const Icon(Icons.edit)),
      body: Column(
        children: <Widget>[
          _Tabs(tabs: tabs, current: tab, rows: state.rows, onPick: (t) => setState(() => _tab = t)),
          if (state.loaded && state.rows.isNotEmpty) FilterBar<ChatRow>(spec: chatsSpec, items: byTab, search: false),
          if (state.failure != null && state.failure!.offline) _QuietBar(text: state.failure!.message, color: c.surface2, fg: c.fgMuted),
          if (pendingOut.isNotEmpty) _OutboxBar(items: pendingOut),
          Expanded(
            child: !state.loaded
                ? const LoadingNote()
                : (state.failure != null && !state.failure!.offline && state.rows.isEmpty)
                    ? _Failed(failure: state.failure!, onRetry: () => ref.read(chatListProvider.notifier).refresh())
                    : RefreshIndicator(
                        onRefresh: () => ref.read(chatListProvider.notifier).refresh(),
                        child: searchQuery.length >= 2
                            ? _searchBody(rows, searchQuery, state.personal)
                            : rows.isEmpty
                                ? ListView(children: <Widget>[Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(emptyText(tab, _query.trim()), style: TextStyle(color: c.fgMuted))))])
                                : ListView.builder(
                                    key: const Key('chat-rows'),
                                    itemCount: rows.length,
                                    itemExtent: RowMetrics.height + RowMetrics.divider,
                                    itemBuilder: (context, i) {
                                      final row = rows[i];
                                      return ChatRowTile(key: ValueKey<String>(row.id), row: row, onTap: () => _open(row), onLongPress: () => _rowMenu(row, state.personal));
                                    },
                                  ),
                      ),
          ),
        ],
      ),
    );
  }

  /// The phone's own rows that match, then what the site found (chats, people, messages) under them. One scroll.
  Widget _searchBody(List<ChatRow> rows, String q, bool personal) {
    return ListView(key: const Key('chat-search-results'), children: <Widget>[
      for (final row in rows) SizedBox(height: RowMetrics.height + RowMetrics.divider, child: ChatRowTile(key: ValueKey<String>(row.id), row: row, onTap: () => _open(row), onLongPress: () => _rowMenu(row, personal))),
      ChatSearchSections(
        query: q,
        knownIds: <String>{for (final r in rows) r.id},
        nothingAbove: rows.isEmpty,
        emptyText: emptyText(_tab, q),
        onChat: (h) => h.kind == 'SPACE' ? unawaited(context.push('/space/${h.id}')) : unawaited(context.push('/chat/${h.id}')),
        onPerson: _openPerson,
        onMessage: (m) => unawaited(context.push('/chat/${m.conversationId}?m=${m.id}')),
      ),
    ]);
  }

  Future<void> _openPerson(PersonHit p) async {
    var id = p.dmId;
    if (id == null) {
      final r = await ref.read(chatRepositoryProvider).startDm(p.id);
      if (!mounted) return;
      if (r is Ok<String>) {
        id = r.value;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('chatls.person_failed'))));
        return;
      }
    }
    unawaited(context.push('/chat/$id'));
  }

  void _open(ChatRow row) {
    // a space is a forum: its topics are the chats
    if (row.kind == 'SPACE') {
      unawaited(context.push('/space/${row.id}'));
      return;
    }
    context.push('/chat/${row.id}');
  }

  Future<void> _rowMenu(ChatRow row, bool personal) async {
    if (!personal || row.kind == 'SPACE') return;
    final pin = row.pinnedByMe;
    final archived = row.archivedByMe;
    final read = row.hasUnread;
    final result = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          ListTile(key: const Key('row-pin'), leading: Icon(pin ? Icons.push_pin_outlined : Icons.push_pin), title: Text(tr(pin ? 'chatui.menu.unpin' : 'chatui.menu.pin')), onTap: () => Navigator.of(ctx).pop('pin')),
          ListTile(key: const Key('row-read'), leading: Icon(read ? Icons.mark_chat_read_outlined : Icons.mark_chat_unread_outlined), title: Text(tr(read ? 'chatps.mark_read' : 'chatps.mark_unread')), onTap: () => Navigator.of(ctx).pop('read')),
          ListTile(key: const Key('row-mute'), leading: Icon(row.muted ? Icons.notifications_active_outlined : Icons.notifications_off_outlined), title: Text(tr(row.muted ? 'chatps.unmute' : 'chatps.mute_label')), onTap: () => Navigator.of(ctx).pop(row.muted ? 'unmute' : 'mute')),
          ListTile(key: const Key('row-archive'), leading: Icon(archived ? Icons.unarchive_outlined : Icons.archive_outlined), title: Text(tr(archived ? 'chatps.unarchive' : 'chatps.archive')), onTap: () => Navigator.of(ctx).pop('archive')),
        ]),
      ),
    );
    if (!mounted || result == null) return;
    final list = ref.read(chatListProvider.notifier);
    ApiFailure? failure;
    switch (result) {
      case 'pin':
        failure = await list.mine(row, pinned: !pin);
      case 'read':
        failure = await list.mine(row, markedUnread: !read);
      case 'unmute':
        failure = await list.mine(row, unmute: true);
      case 'archive':
        failure = await list.mine(row, archived: !archived);
      case 'mute':
        final preset = await showModalBottomSheet<MutePreset>(
          context: context,
          builder: (ctx) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
              for (final p in mutePresets) ListTile(key: Key('mute-${p.key}'), title: Text(tr(p.labelKey)), onTap: () => Navigator.of(ctx).pop(p)),
            ]),
          ),
        );
        if (!mounted || preset == null) return;
        failure = await list.mine(row, mutedUntil: mutedUntilOf(preset, DateTime.now()));
    }
    if (failure != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failure.detail == 'chatps.pins_full' ? failure.message : tr('chatps.failed'))));
    }
  }

  Future<void> _newChat() async {
    final id = await showNewChatSheet(context);
    if (id != null && mounted) {
      unawaited(ref.read(chatListProvider.notifier).refresh());
      unawaited(context.push('/chat/$id'));
    }
  }
}

class _Tabs extends ConsumerWidget {
  const _Tabs({required this.tabs, required this.current, required this.rows, required this.onPick});
  final List<ListTab> tabs;
  final ListTab current;
  final List<ChatRow> rows;
  final ValueChanged<ListTab> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return SizedBox(
      height: 44,
      child: ListView.separated(
        key: const Key('chat-tabs'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        itemCount: tabs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, i) {
          final t = tabs[i];
          final selected = t == current;
          final count = ChatFilter.badge(rows, t);
          return ChoiceChip(
            key: Key('tab-${t.key}'),
            selected: selected,
            showCheckmark: false,
            label: Text(count > 0 && t != ListTab.all ? '${tabLabel(t)}  $count' : tabLabel(t)),
            selectedColor: c.accent,
            labelStyle: TextStyle(color: selected ? c.accentFg : c.fg, fontSize: 14),
            onSelected: (_) => onPick(t),
          );
        },
      ),
    );
  }
}

class _QuietBar extends StatelessWidget {
  const _QuietBar({required this.text, required this.color, required this.fg});
  final String text;
  final Color color;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('quiet-bar'),
        width: double.infinity,
        color: color,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Text(text, style: TextStyle(fontSize: 13, color: fg)),
      );
}

class _OutboxBar extends ConsumerWidget {
  const _OutboxBar({required this.items});
  final List<OutboxItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final failed = items.where((e) => e.failed).length;
    final waiting = items.length - failed;
    final text = failed > 0 && waiting == 0
        ? trPlural('outbox.status.failed', failed)
        : trPlural('outbox.status.online', waiting);
    return Container(key: const Key('outbox-bar'), width: double.infinity, color: c.surface2, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), child: Text(text, style: TextStyle(fontSize: 13, color: failed > 0 ? c.danger : c.fgMuted)));
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.failure, required this.onRetry});
  final ApiFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Text(tr('chath.load_failed')),
          const SizedBox(height: 8),
          Text(failure.message, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          FilledButton(key: const Key('list-retry'), onPressed: onRetry, child: Text(tr('chath.retry'))),
        ]),
      );
}
