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
import '../../theme/glass.dart';
import '../../theme/glass_tabs.dart';
import '../../theme/palettes.g.dart' show ZkColors;
import '../../theme/size_reporter.dart';
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import '../chat_state.dart';
import '../merge.dart';
import '../mute.dart';
import '../outbox.dart';
import 'chat_row_tile.dart';
import 'new_chat_sheet.dart';
import 'search_results.dart';

/// The numbers of the list's floating pieces (Kotlin's chat list: a 56 «جديد» circle, 16 from the corner).
abstract final class ChatListMetrics {
  static const double fab = 56;

  /// The room under the last row, so it can scroll above the «جديد» button.
  static const double fabRoom = fab + 16;
}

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

  /// The height of what floats at the top (the title, the folders, the notes under them): the rows start under it and scroll beneath it.
  double _topSpace = 0;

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
    final filterOn = ref.watch(filterProvider(chatsSpec.key).select((f) => f.hidesMore));
    final canFilter = state.loaded && state.rows.isNotEmpty && canFilterBeyondText(chatsSpec);
    // the bottom of the screen holds the floating bar of the shell; the rows end above it and above the «جديد» button
    final bottom = MediaQuery.paddingOf(context).bottom;
    final pad = EdgeInsets.only(top: _topSpace, bottom: bottom + ChatListMetrics.fabRoom);
    final notes = <Widget>[
      if (filterOn) FilterOnNote(filterKey: chatsSpec.key),
      if (state.failure != null && state.failure!.offline) _QuietBar(text: state.failure!.message, color: c.surface2, fg: c.fgMuted),
      if (pendingOut.isNotEmpty) _OutboxBar(items: pendingOut),
    ];
    return Scaffold(
      body: Stack(children: <Widget>[
        Positioned.fill(
          child: !state.loaded
              ? const LoadingNote()
              : (state.failure != null && !state.failure!.offline && state.rows.isEmpty)
                  ? _Failed(failure: state.failure!, onRetry: () => ref.read(chatListProvider.notifier).refresh())
                  : RefreshIndicator(
                      edgeOffset: _topSpace,
                      onRefresh: () => ref.read(chatListProvider.notifier).refresh(),
                      child: searchQuery.length >= 2
                          ? _searchBody(rows, searchQuery, state.personal, pad)
                          : rows.isEmpty
                              ? ListView(padding: pad, children: <Widget>[Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(emptyText(tab, _query.trim()), style: TextStyle(color: c.fgMuted))))])
                              : ListView.builder(
                                  key: const Key('chat-rows'),
                                  padding: pad,
                                  itemCount: rows.length,
                                  itemExtent: RowMetrics.height + RowMetrics.divider,
                                  itemBuilder: (context, i) {
                                    final row = rows[i];
                                    return ChatRowTile(key: ValueKey<String>(row.id), row: row, onTap: () => _open(row), onLongPress: () => _rowMenu(row, state.personal));
                                  },
                                ),
                    ),
        ),
        // the head floats in glass over the rows (the glass mock-up, docs/flutter/review/glass/chat_list.png): the title with its buttons, then the folders in one pill
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SizeReporter(
            onSize: (size) {
              if ((size.height - _topSpace).abs() > 0.5 && mounted) setState(() => _topSpace = size.height);
            },
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
                  _searching ? _searchPill(c) : _titleRow(c, canFilter: canFilter, items: byTab),
                  const SizedBox(height: 8),
                  GlassTabStrip(
                    key: const Key('chat-tabs'),
                    children: <Widget>[
                      for (final t in tabs)
                        GlassTab(
                          key: Key('tab-${t.key}'),
                          label: tabLabel(t),
                          count: t == ListTab.all ? 0 : ChatFilter.badge(state.rows, t),
                          selected: t == tab,
                          onTap: () => setState(() => _tab = t),
                        ),
                    ],
                  ),
                  // a note keeps its own solid surface: its red words and its button were measured on it, and glass under them is not
                  for (final n in notes)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Material(color: c.surface2, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), clipBehavior: Clip.antiAlias, child: n),
                    ),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  /// The title at the start; the filter, the search and the way to «المزيد» in one pill at the end.
  Widget _titleRow(ZkColors c, {required bool canFilter, required List<ChatRow> items}) => Row(children: <Widget>[
        const SizedBox(width: 8),
        // the title of every place of the bar grows with the phone's letters as far as the others do (`GlassSpec.titleScale`)
        Expanded(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: GlassSpec.titleScale,
            child: Text(tr('chath.title'), key: const Key('chat-list-title'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 26, height: 1.2, fontWeight: FontWeight.w700, color: c.fg)),
          ),
        ),
        GlassPill(content: GlassContent.icons, children: <Widget>[
          if (canFilter) FilterPillButton<ChatRow>(spec: chatsSpec, items: items),
          PillIcon(key: const Key('chat-search-toggle'), icon: Icons.search_rounded, label: tr('chatui.search.placeholder'), onPressed: () => setState(() => _searching = true)),
          PillIcon(key: const Key('open-me'), icon: Icons.more_vert_rounded, label: tr('nav.tab.more'), onPressed: () => context.push('/me')),
        ]),
      ]);

  /// While searching, the title row is the search field, in glass, with the way out at its end.
  Widget _searchPill(ZkColors c) => Glass(
        key: const Key('chat-search-pill'),
        radius: GlassSpec.button / 2,
        child: SizedBox(
          height: GlassSpec.button,
          child: Row(children: <Widget>[
            const SizedBox(width: 12),
            Icon(Icons.search_rounded, size: 20, color: c.fgMuted),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const Key('chat-search'),
                controller: _search,
                autofocus: true,
                style: TextStyle(fontSize: 16, color: c.fg),
                decoration: InputDecoration(
                  hintText: tr('chatui.search.placeholder'),
                  hintStyle: TextStyle(fontSize: 16, color: c.fgMuted),
                  isDense: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            PillIcon(
              key: const Key('chat-search-toggle'),
              icon: Icons.close_rounded,
              label: tr('chatui.search.clear'),
              onPressed: () => setState(() {
                _searching = false;
                _query = '';
                _search.clear();
              }),
            ),
          ]),
        ),
      );

  /// The phone's own rows that match, then what the site found (chats, people, messages) under them. One scroll.
  Widget _searchBody(List<ChatRow> rows, String q, bool personal, EdgeInsets pad) {
    return ListView(key: const Key('chat-search-results'), padding: pad, children: <Widget>[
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
    // over the whole app, above the bar (see `showFilterSheet`)
    final result = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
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
          useRootNavigator: true,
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
}

/// «جديد»: the chat list's round accent button at the bottom END (the left in Arabic), 16 above the bar (Kotlin's 56 circle). The bar's frame stands
/// it in its floating place while the list is on screen, so a toast floats above it and never over it (step 7h, `NavShell`). It opens «رسالة جديدة»
/// over the whole app, then the conversation the person chose.
class NewChatButton extends ConsumerWidget {
  const NewChatButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => GlassButton(
        key: const Key('new-chat'),
        icon: Icons.edit_rounded,
        label: tr('chath.new_dm'),
        size: ChatListMetrics.fab,
        iconSize: 24,
        tone: GlassTone.accent,
        onPressed: () async {
          final id = await showNewChatSheet(context);
          if (id != null && context.mounted) {
            unawaited(ref.read(chatListProvider.notifier).refresh());
            unawaited(context.push('/chat/$id'));
          }
        },
      );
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
