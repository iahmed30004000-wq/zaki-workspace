import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../chat/chat_models.dart';
import '../../chat/ui/avatar.dart';
import '../../chat/ui/row_preview.dart';
import '../../i18n/dates.dart';
import '../../theme/zk_theme.dart';

/// The measurements of a chat row of the Windows program's list (Telegram Desktop's).
abstract final class DeskRow {
  static const double height = 76;
  static const double avatar = 52;
  static const double pad = 10;
}

/// One row of the chats column: a round picture · the name with its muted/group mark · the last message on up to two lines with «أنت:» or the sender's name ·
/// the time · ✓✓ · the counter (blue; grey when muted) · @ or the pin. The row that is open is the accent colour with white words. [picturesOnly]: only the
/// picture, with the counter on its corner.
class DesktopChatRow extends ConsumerWidget {
  const DesktopChatRow({super.key, required this.row, required this.selected, required this.picturesOnly, required this.onTap, this.onMenu, this.tag, this.now});

  final ChatRow row;
  final bool selected;
  final bool picturesOnly;
  final VoidCallback onTap;

  /// A right click: where the mouse is.
  final void Function(Offset at)? onMenu;

  /// The name of the person's folder this chat is in (a small coloured line under the row, Telegram's «folder tags»); null for none.
  final String? tag;
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final shows = row.unread > 0 || row.markedUnread;
    final fg = selected ? c.accentFg : c.fg;
    final sub = selected ? c.accentFg.withValues(alpha: 0.85) : c.fgMuted;
    final badge = selected ? c.accentFg : (row.muted ? c.badgeMuted : c.accent);
    final badgeFg = selected ? c.accent : c.accentFg;
    final last = row.lastMessage;
    final preview = previewOf(row);
    final time = last?.time;
    return Semantics(
      container: true,
      selected: selected,
      label: row.title,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onSecondaryTapDown: onMenu == null ? null : (d) => onMenu!(d.globalPosition),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Container(
            constraints: BoxConstraints(minHeight: DeskRow.height),
            margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            padding: const EdgeInsets.symmetric(horizontal: DeskRow.pad, vertical: 8),
            decoration: BoxDecoration(color: selected ? c.accent : const Color(0x00000000), borderRadius: BorderRadius.circular(10)),
            child: picturesOnly
                ? Center(
                    child: Stack(clipBehavior: Clip.none, children: <Widget>[
                      ZkAvatar(name: row.title, url: row.avatarUrl, size: DeskRow.avatar, emoji: row.emoji),
                      if (shows) PositionedDirectional(top: -2, end: -4, child: _Count(key: const Key('row-count'), text: row.unread > 0 ? badgeText(row.unread) : '', color: badge, fg: badgeFg)),
                    ]),
                  )
                : Row(children: <Widget>[
                    ZkAvatar(name: row.title, url: row.avatarUrl, size: DeskRow.avatar, emoji: row.emoji),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(children: <Widget>[
                            // the name takes what is left, so the time always stands at the row's end edge
                            Expanded(
                              child: Row(children: <Widget>[
                                if (row.kind != 'DM') Padding(padding: const EdgeInsetsDirectional.only(end: 4), child: Icon(Icons.groups_rounded, size: 15, color: sub)),
                                Flexible(child: Text(row.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg))),
                                if (row.muted) Padding(padding: const EdgeInsetsDirectional.only(start: 4), child: Icon(Icons.volume_off, size: 14, color: sub)),
                              ]),
                            ),
                            if (last != null && last.mine && last.status != null)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(end: 4),
                                child: Icon(last.status == 'sent' ? Icons.done : Icons.done_all, size: 16, color: selected ? c.accentFg : (last.status == 'read' ? c.ok : c.fgMuted)),
                              ),
                            if (time != null) Text(fmtListTime(time, now: now), style: TextStyle(fontSize: 12, color: sub)),
                          ]),
                          const SizedBox(height: 3),
                          Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                            Expanded(
                              child: Text.rich(
                                TextSpan(children: <InlineSpan>[
                                  if (preview.prefix.isNotEmpty) TextSpan(text: '${preview.prefix} ', style: TextStyle(color: selected ? c.accentFg : c.fg)),
                                  TextSpan(text: preview.text, style: preview.deleted ? const TextStyle(fontStyle: FontStyle.italic) : null),
                                ]),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 14, height: 1.25, color: sub),
                              ),
                            ),
                            if (row.mentionsUnread > 0) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: _Count(text: '@', color: badge, fg: badgeFg)),
                            if (shows) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: _Count(key: const Key('row-count'), text: row.unread > 0 ? badgeText(row.unread) : '', color: badge, fg: badgeFg)),
                            if (row.pinnedByMe && !shows) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: Icon(Icons.push_pin, size: 16, color: sub)),
                          ]),
                          if (tag != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: DecoratedBox(
                                key: const Key('row-tag'),
                                decoration: BoxDecoration(color: (selected ? c.accentFg : c.accent).withValues(alpha: 0.18), borderRadius: BorderRadius.circular(4)),
                                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1), child: Text(tag!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: selected ? c.accentFg : c.accent))),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ]),
          ),
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({super.key, required this.text, required this.color, required this.fg});
  final String text;
  final Color color;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 20),
        height: 20,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
        child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg, height: 1)),
      );
}
