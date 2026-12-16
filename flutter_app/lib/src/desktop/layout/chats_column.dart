import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../chat/chat_models.dart';
import '../../chat/chat_state.dart';
import '../../chat/merge.dart';
import '../../chat/mute.dart';
import '../../chat/ui/chat_list_screen.dart' show emptyText, searchRows, tabLabel, tabsOf;
import '../../chat/ui/search_results.dart';
import '../../i18n/i18n.dart';
import 'context_menu.dart';
import '../../net/api_result.dart';
import '../../shell/router.dart';
import '../../work/ui/work_widgets.dart' show toast;
import '../../theme/zk_theme.dart';
import 'desktop_row.dart';
import 'folders_rail.dart';
import 'shortcuts.dart';

/// THE CHATS COLUMN: a search field on top, «الأرشيف» as the first row when there is one, then the rows of the folder the rail chose (pinned ones first — the list
/// is already in that order). A click opens the chat in the pane; the open one stays marked. At [picturesOnly] width the search field and the words go and
/// only the round pictures stay.
class ChatsColumn extends ConsumerStatefulWidget {
  const ChatsColumn({super.key, required this.picturesOnly, required this.openId});
  final bool picturesOnly;

  /// The chat the pane shows now.
  final String? openId;

  @override
  ConsumerState<ChatsColumn> createState() => _ChatsColumnState();
}

class _ChatsColumnState extends ConsumerState<ChatsColumn> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _focus = FocusNode();
  String _query = '';

  @override
  void initState() {
    super.initState();
    // Ctrl+F with no chat open: the search field takes the keyboard
    ref.listenManual<int>(searchFocusRequestProvider, (previous, n) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _open(ChatRow row) {
    // a space is a forum: its topics are the chats
    if (row.kind == 'SPACE') {
      ref.read(routerProvider).go('/space/${row.id}');
    } else {
      ref.read(routerProvider).go('/chat/${row.id}');
    }
  }

  /// A right click on a chat: pin · mute › · read/unread · archive · leave (a group or a topic; a private chat cannot be left). «Open in new window»,
  /// «Add to folder» and «Clear history» are not here: the program has one window and the site has no such doors.
  Future<void> _rowMenu(ChatRow row, Offset at) async {
    final c = ref.zk;
    final personal = ref.read(chatListProvider).personal;
    if (!personal || row.kind == 'SPACE') return;
    final choice = await showDeskMenu<String>(
      context,
      at: at,
      colors: c,
      entries: <DeskEntry<String>>[
        DeskEntry<String>(key: 'dm-archive', icon: row.archivedByMe ? Icons.unarchive_outlined : Icons.archive_outlined, label: tr(row.archivedByMe ? 'chatps.unarchive' : 'chatps.archive'), value: 'archive'),
        DeskEntry<String>(key: 'dm-pin', icon: Icons.push_pin_outlined, label: tr(row.pinnedByMe ? 'chatui.menu.unpin' : 'chatui.menu.pin'), value: 'pin'),
        DeskEntry<String>(key: 'dm-mute', icon: row.muted ? Icons.notifications_active_outlined : Icons.notifications_off_outlined, label: tr(row.muted ? 'chatps.unmute' : 'chatps.mute_label'), value: row.muted ? 'unmute' : 'mute', submenu: !row.muted),
        DeskEntry<String>(key: 'dm-read', icon: row.hasUnread ? Icons.mark_chat_read_outlined : Icons.mark_chat_unread_outlined, label: tr(row.hasUnread ? 'chatps.mark_read' : 'chatps.mark_unread'), value: 'read'),
        if (row.kind != 'DM') DeskEntry<String>(key: 'dm-leave', icon: Icons.logout_rounded, label: tr('desktop.menu.leave'), value: 'leave', danger: true),
      ],
    );
    if (!mounted || choice == null) return;
    final list = ref.read(chatListProvider.notifier);
    ApiFailure? failure;
    switch (choice) {
      case 'pin':
        failure = await list.mine(row, pinned: !row.pinnedByMe);
      case 'archive':
        failure = await list.mine(row, archived: !row.archivedByMe);
      case 'read':
        failure = await list.mine(row, markedUnread: !row.hasUnread);
      case 'unmute':
        failure = await list.mine(row, unmute: true);
      case 'mute':
        failure = await muteWithMenu(context, ref, row, at);
        if (!mounted) return;
      case 'leave':
        final sure = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(tr('desktop.menu.leave_ask', <String, Object?>{'name': row.title})),
            actions: <Widget>[
              TextButton(key: const Key('leave-no'), onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('desktop.menu.cancel'))),
              TextButton(key: const Key('leave-yes'), onPressed: () => Navigator.of(ctx).pop(true), child: Text(tr('desktop.menu.leave'), style: TextStyle(color: c.danger))),
            ],
          ),
        );
        if (!mounted || sure != true) return;
        final r = await ref.read(chatRepositoryProvider).leave(row.id);
        if (r is Err<void>) {
          failure = r.failure;
        } else {
          if (widget.openId == row.id) ref.read(routerProvider).go('/');
          await ref.read(chatListProvider.notifier).refresh();
        }
    }
    if (failure != null && mounted) toast(context, failure.detail == 'chatps.pins_full' ? failure.message : tr('chatps.failed'));
  }

  /// The name of the first of the person's folders that holds this chat, unless that folder is the one on screen (Telegram's folder tags).
  String? _tagOf(ChatRow row, List<ChatFolder> folders, ListTab shown) {
    for (final f in folders) {
      if (shown.folder?.id == f.id) continue;
      if (ChatFilter.includes(row, f)) return tabLabel(ListTab.custom(f));
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final state = ref.watch(chatListProvider);
    final tabs = tabsOf(state.folders, state.rows);
    final chosen = ref.watch(folderChoiceProvider);
    final archiveOpen = ref.watch(archiveOpenProvider);
    final tab = archiveOpen ? ListTab.archive : (tabs.contains(chosen) ? chosen : ListTab.all);
    final byTab = ChatFilter.of(state.rows, tab);
    final rows = searchRows(byTab, _query);
    final archived = state.rows.where((r) => r.archivedByMe).length;
    final q = _query.trim();
    final pictures = widget.picturesOnly;
    return ColoredBox(
      key: const Key('chats-column'),
      color: c.surface1,
      child: Column(
        children: <Widget>[
          if (!pictures) _SearchField(controller: _search, focus: _focus, onChanged: (v) => setState(() => _query = v), onNew: () => ref.read(routerProvider).go('/me')) else const _PicturesHead(),
          if (!state.loaded)
            const Expanded(child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))))
          else
            Expanded(
              child: q.length >= 2 && !pictures
                  ? ListView(key: const Key('desk-search-results'), children: <Widget>[
                      for (final r in rows) DesktopChatRow(key: ValueKey<String>('s-${r.id}'), row: r, selected: r.id == widget.openId, picturesOnly: false, onTap: () => _open(r), onMenu: (at) => _rowMenu(r, at)),
                      ChatSearchSections(
                        query: q,
                        knownIds: <String>{for (final r in rows) r.id},
                        nothingAbove: rows.isEmpty,
                        emptyText: emptyText(tab, q),
                        onChat: (h) => ref.read(routerProvider).go(h.kind == 'SPACE' ? '/space/${h.id}' : '/chat/${h.id}'),
                        onPerson: (p) async {
                          var id = p.dmId;
                          if (id == null) {
                            final r = await ref.read(chatRepositoryProvider).startDm(p.id);
                            if (r is Ok<String>) id = r.value;
                          }
                          if (id != null && mounted) ref.read(routerProvider).go('/chat/$id');
                        },
                        onMessage: (m) => ref.read(routerProvider).go('/chat/${m.conversationId}?m=${m.id}'),
                      ),
                    ])
                  : ListView.builder(
                      key: const Key('desk-rows'),
                      itemCount: rows.length + ((archived > 0 && !archiveOpen) || archiveOpen ? 1 : 0),
                      itemBuilder: (context, i) {
                        final hasHead = (archived > 0 && !archiveOpen) || archiveOpen;
                        if (hasHead && i == 0) return _ArchiveRow(count: archived, back: archiveOpen, picturesOnly: pictures, onTap: () => ref.read(archiveOpenProvider.notifier).toggle());
                        final row = rows[hasHead ? i - 1 : i];
                        return DesktopChatRow(key: ValueKey<String>(row.id), row: row, selected: row.id == widget.openId, picturesOnly: pictures, tag: _tagOf(row, state.folders, tab), onTap: () => _open(row), onMenu: (at) => _rowMenu(row, at));
                      },
                    ),
            ),
        ],
      ),
    );
  }
}

class _SearchField extends ConsumerWidget {
  const _SearchField({required this.controller, required this.focus, required this.onChanged, required this.onNew});
  final VoidCallback onNew;
  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      child: SizedBox(
        height: 38,
        child: TextField(
          key: const Key('desk-search'),
          controller: controller,
          focusNode: focus,
          onChanged: onChanged,
          style: TextStyle(fontSize: 14, color: c.fg),
          decoration: InputDecoration(
            hintText: tr('chatui.search.placeholder'),
            hintStyle: TextStyle(fontSize: 14, color: c.fgMuted),
            prefixIcon: Icon(Icons.search_rounded, size: 20, color: c.fgMuted),
            // «⊕»: a new chat (Telegram's compose button at the end of the field)
            suffixIcon: GestureDetector(key: const Key('desk-new'), behavior: HitTestBehavior.opaque, onTap: onNew, child: MouseRegion(cursor: SystemMouseCursors.click, child: Icon(Icons.add_circle_outline_rounded, size: 20, color: c.fgMuted, semanticLabel: tr('desktop.chats.new')))),
            isDense: true,
            filled: true,
            fillColor: c.surface2,
            contentPadding: const EdgeInsets.symmetric(vertical: 8),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(19), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(19), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(19), borderSide: BorderSide(color: c.accent, width: 1.5)),
          ),
        ),
      ),
    );
  }
}

class _ArchiveRow extends ConsumerWidget {
  const _ArchiveRow({required this.count, required this.back, required this.picturesOnly, required this.onTap});
  final int count;
  final bool back;
  final bool picturesOnly;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return GestureDetector(
      key: const Key('desk-archive'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          height: 56,
          margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          padding: const EdgeInsets.symmetric(horizontal: DeskRow.pad),
          child: Row(mainAxisAlignment: picturesOnly ? MainAxisAlignment.center : MainAxisAlignment.start, children: <Widget>[
            CircleAvatar(radius: 22, backgroundColor: c.fgMuted.withValues(alpha: 0.35), child: Icon(back ? Icons.arrow_forward_rounded : Icons.archive_outlined, color: c.fg, size: 22)),
            if (!picturesOnly) ...<Widget>[
              const SizedBox(width: 10),
              Expanded(child: Text(back ? tr('desktop.archive.back') : tr('desktop.archive.title'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.fg))),
              if (!back) Text('$count', style: TextStyle(fontSize: 13, color: c.fgMuted)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// «Mute notifications ›»: «Mute for… ›» (the five presets of the site, in a menu beside it) and «Mute forever» in red, at [at], then the site is asked.
/// Null when it went through (or nothing was chosen); otherwise why it did not. (Telegram's «Select tone» and «Disable sound» have no door on the site.)
Future<ApiFailure?> muteWithMenu(BuildContext context, WidgetRef ref, ChatRow row, Offset at) async {
  final c = ref.zk;
  MutePreset forever() => mutePresets.last;
  final first = await showDeskMenu<String>(
    context,
    at: at,
    colors: c,
    entries: <DeskEntry<String>>[
      DeskEntry<String>(key: 'dm-mute-for', icon: Icons.timer_outlined, label: tr('desktop.mute.for'), value: 'for', submenu: true),
      DeskEntry<String>(key: 'dm-mute-forever', icon: Icons.notifications_off_outlined, label: tr('desktop.mute.forever'), value: 'forever', danger: true),
    ],
  );
  if (first == null || !context.mounted) return null;
  MutePreset? preset = first == 'forever' ? forever() : null;
  if (first == 'for') {
    preset = await showDeskMenu<MutePreset>(
      context,
      at: at.translate(8, 8),
      colors: c,
      entries: <DeskEntry<MutePreset>>[for (final p in mutePresets.where((p) => p.key != 'forever')) DeskEntry<MutePreset>(key: 'dm-mute-${p.key}', label: tr(p.labelKey), value: p)],
    );
  }
  if (preset == null) return null;
  return ref.read(chatListProvider.notifier).mine(row, mutedUntil: mutedUntilOf(preset, DateTime.now()));
}

/// The head of the column when it shows pictures only: a search icon (Telegram's).
class _PicturesHead extends ConsumerWidget {
  const _PicturesHead();

  @override
  Widget build(BuildContext context, WidgetRef ref) => SizedBox(height: 46, child: Center(child: Icon(Icons.search_rounded, key: const Key('desk-search-icon'), size: 22, color: ref.zk.fgMuted, semanticLabel: tr('chatui.search.placeholder'))));
}
