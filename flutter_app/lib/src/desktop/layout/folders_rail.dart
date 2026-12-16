import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../chat/chat_state.dart';
import '../../chat/merge.dart';
import '../../chat/ui/chat_list_screen.dart' show tabLabel, tabsOf;
import '../../chat/ui/row_preview.dart' show badgeText;
import '../../i18n/i18n.dart';
import '../../providers.dart';
import '../../theme/zk_theme.dart';
import '../open_url.dart';

/// Which folder the chats column shows (the rail's selection).
class FolderChoice extends Notifier<ListTab> {
  @override
  ListTab build() => ListTab.all;
  void choose(ListTab t) => state = t;
}

final folderChoiceProvider = NotifierProvider<FolderChoice, ListTab>(FolderChoice.new);

/// THE FOLDERS RAIL (Telegram Desktop's): dark and narrow, ☰ on top, a column of folders — an icon, its name under it and a blue counter — «all chats» first and
/// «Edit» last. A right click on a folder offers «Edit folder», «Mark as read» and «Remove». The built-in tabs of the phone's list (unread, private, spaces,
/// mentions) are folders here too, and the person's own folders follow them.
class FoldersRail extends ConsumerWidget {
  const FoldersRail({super.key, required this.onMenu});

  /// ☰: the program's menu.
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final state = ref.watch(chatListProvider);
    final tabs = tabsOf(state.folders, state.rows);
    final chosen = ref.watch(folderChoiceProvider);
    final selected = tabs.contains(chosen) ? chosen : ListTab.all;
    // darker than the list beside it, like Telegram's
    final ground = Color.alphaBlend(const Color(0x1F000000), c.surface1);
    return SizedBox(
      width: 72,
      child: ColoredBox(
        key: const Key('folders-rail'),
        color: ground,
        child: Column(
          children: <Widget>[
            const SizedBox(height: 4),
            GestureDetector(
              key: const Key('rail-menu'),
              behavior: HitTestBehavior.opaque,
              onTap: onMenu,
              child: MouseRegion(cursor: SystemMouseCursors.click, child: SizedBox(width: 48, height: 40, child: Icon(Icons.menu_rounded, color: c.fgMuted, semanticLabel: tr('desktop.rail.menu')))),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: <Widget>[
                  for (final t in tabs)
                    _FolderItem(
                      key: Key('rail-${t.key}'),
                      icon: _iconOf(t),
                      label: t == ListTab.all ? tr('desktop.rail.all') : tabLabel(t),
                      count: t == ListTab.all ? 0 : ChatFilter.badge(state.rows, t),
                      selected: t == selected,
                      onTap: () => ref.read(folderChoiceProvider.notifier).choose(t),
                      onMenu: t.folder == null ? null : (at) => _folderMenu(context, ref, t, at),
                    ),
                ],
              ),
            ),
            _FolderItem(key: const Key('rail-edit'), icon: Icons.edit_outlined, label: tr('desktop.rail.edit'), count: 0, selected: false, onTap: () => unawaited(_editFolders(ref))),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  static IconData _iconOf(ListTab t) {
    if (t.folder != null) return Icons.folder_outlined;
    return switch (t.key) {
      'unread' => Icons.mark_chat_unread_outlined,
      'dm' => Icons.person_outline_rounded,
      'spaces' => Icons.groups_outlined,
      'mentions' => Icons.alternate_email_rounded,
      _ => Icons.chat_bubble_outline_rounded,
    };
  }

  /// The folders are the person's own on the site (their chat settings): the program opens that page, where they are edited and removed.
  Future<void> _editFolders(WidgetRef ref) => openInBrowser('${ref.read(appConfigProvider).baseUrl}/settings/me/chats');

  Future<void> _folderMenu(BuildContext context, WidgetRef ref, ListTab t, Offset at) async {
    final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(Rect.fromLTWH(at.dx, at.dy, 1, 1), Offset.zero & overlay.size),
      items: <PopupMenuEntry<String>>[
        PopupMenuItem<String>(key: const Key('folder-edit'), value: 'edit', child: Text(tr('desktop.folder.edit'))),
        PopupMenuItem<String>(key: const Key('folder-read'), value: 'read', child: Text(tr('desktop.folder.read'))),
        PopupMenuItem<String>(key: const Key('folder-remove'), value: 'remove', child: Text(tr('desktop.folder.remove'), style: TextStyle(color: ref.zk.danger))),
      ],
    );
    if (choice == null) return;
    if (choice == 'read') {
      final list = ref.read(chatListProvider.notifier);
      for (final r in ChatFilter.of(ref.read(chatListProvider).rows, t)) {
        if (r.hasUnread) unawaited(list.mine(r, markedUnread: false));
      }
    } else {
      await _editFolders(ref);
    }
  }
}

class _FolderItem extends ConsumerWidget {
  const _FolderItem({super.key, required this.icon, required this.label, required this.count, required this.selected, required this.onTap, this.onMenu});
  final IconData icon;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final void Function(Offset at)? onMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final fg = selected ? c.accent : c.fgMuted;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onSecondaryTapDown: onMenu == null ? null : (d) => onMenu!(d.globalPosition),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          height: 64,
          margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(color: selected ? c.accent.withValues(alpha: 0.14) : const Color(0x00000000), borderRadius: BorderRadius.circular(10)),
          child: Stack(
            children: <Widget>[
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(icon, size: 26, color: fg),
                  const SizedBox(height: 3),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: fg, fontWeight: selected ? FontWeight.w700 : FontWeight.w500))),
                ],
              ),
              if (count > 0)
                PositionedDirectional(
                  top: 4,
                  end: 6,
                  child: Container(
                    key: const Key('rail-count'),
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(9)),
                    child: Text(badgeText(count), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.accentFg, height: 1)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
