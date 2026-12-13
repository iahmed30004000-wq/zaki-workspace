import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import 'avatar.dart';
import 'row_preview.dart';

/// The measurements of a chat row, from the Android client of `docs/telegram-parity/03-chat-list-row.md`. A test pins them by measuring the widget.
class RowMetrics {
  const RowMetrics._();
  static const double height = 70;
  static const double divider = 1;
  static const double avatar = 52;
  static const double avatarInset = 11;
  static const double textStart = 72;
  static const double title = 16;
  static const double preview = 15;
  static const double time = 12;
  static const double badgeHeight = 20.666;
  static const double badgeInset = 15.666;
}

/// One row of the chat list: avatar, title, time, the last message and its badges. A list, not a card: thin divider, full width.
class ChatRowTile extends ConsumerWidget {
  const ChatRowTile({super.key, required this.row, required this.onTap, this.onLongPress, this.now});

  final ChatRow row;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final last = row.lastMessage;
    final preview = previewOf(row);
    final time = last?.time;
    final unreadCount = row.unread;
    final showBadge = unreadCount > 0 || row.markedUnread;
    final badgeColor = row.muted ? c.badgeMuted : c.accent;
    final titleStyle = TextStyle(fontSize: RowMetrics.title, fontWeight: FontWeight.w700, color: c.fg);
    final subStyle = TextStyle(fontSize: RowMetrics.preview, color: c.fgMuted);
    return Semantics(
      container: true,
      label: row.title,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: SizedBox(
          height: RowMetrics.height + RowMetrics.divider,
          child: Column(
            children: <Widget>[
              SizedBox(
                height: RowMetrics.height,
                child: Row(
                  children: <Widget>[
                    const SizedBox(width: RowMetrics.avatarInset),
                    ZkAvatar(name: row.title, url: row.avatarUrl, size: RowMetrics.avatar, emoji: row.emoji),
                    const SizedBox(width: RowMetrics.textStart - RowMetrics.avatarInset - RowMetrics.avatar),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: RowMetrics.badgeInset),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                // the name takes what is left, so the time always stands at the row's end edge
                                Expanded(
                                  child: Row(children: <Widget>[
                                    Flexible(child: Text(row.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: titleStyle)),
                                    if (row.muted) Padding(padding: const EdgeInsetsDirectional.only(start: 4), child: Icon(Icons.volume_off, size: 14, color: c.fgMuted, semanticLabel: tr('chatui.row.muted'))),
                                  ]),
                                ),
                                if (last != null && last.mine && last.status != null) _Tick(status: last.status!),
                                if (time != null) Text(fmtListTime(time, now: now), style: TextStyle(fontSize: RowMetrics.time, color: c.fgMuted)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text.rich(
                                    TextSpan(children: <InlineSpan>[
                                      if (preview.prefix.isNotEmpty) TextSpan(text: '${preview.prefix} ', style: subStyle.copyWith(color: c.fg)),
                                      TextSpan(text: preview.text, style: preview.deleted ? subStyle.copyWith(fontStyle: FontStyle.italic) : subStyle),
                                    ]),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (row.mentionsUnread > 0) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: _Badge(text: '@', color: badgeColor, fg: c.accentFg)),
                                if (showBadge) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: _Badge(text: unreadCount > 0 ? badgeText(unreadCount) : '', color: badgeColor, fg: c.accentFg)),
                                if (row.pinnedByMe && !showBadge) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: Icon(Icons.push_pin, size: 16, color: c.fgMuted)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: RowMetrics.divider, thickness: RowMetrics.divider, indent: RowMetrics.textStart, color: c.border),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.color, required this.fg});
  final String text;
  final Color color;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('row-badge'),
        constraints: const BoxConstraints(minWidth: RowMetrics.badgeHeight),
        height: RowMetrics.badgeHeight,
        padding: const EdgeInsets.symmetric(horizontal: 6.333),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(11.5)),
        child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg, height: 1)),
      );
}

class _Tick extends ConsumerWidget {
  const _Tick({required this.status});
  final String status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final read = status == 'read';
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 4),
      child: Icon(status == 'sent' ? Icons.done : Icons.done_all, size: 16, color: read ? c.info : c.fgMuted, semanticLabel: tr(read ? 'chatui.row.ticks_read' : (status == 'sent' ? 'chatui.row.ticks_sent' : 'chatui.row.ticks_delivered'))),
    );
  }
}
