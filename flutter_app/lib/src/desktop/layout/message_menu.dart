import 'package:material_ui/material_ui.dart';

import '../../chat/chat_models.dart';
import '../../chat/ui/message_sheet.dart';
import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../theme/palettes.g.dart' show ZkColors;
import 'context_menu.dart';

/// The right-click menu of a message (Telegram Desktop's), the phone's sheet drawn where the mouse is: the reactions strip on top, then reply · edit · pin ·
/// copy text · forward · delete · select, and under them when it was sent. What a person may do is decided by the server; the menu only leaves out what
/// could never work. Gives the same [MessageChoice] the sheet gives, so the conversation handles both the same way.
Future<MessageChoice?> showMessageMenuAt(
  BuildContext context, {
  required Offset at,
  required ZkColors colors,
  required Message message,
  required bool canPost,
  required bool canModerate,
  required bool canForward,
}) {
  final m = message;
  final hasText = (m.body ?? '').isNotEmpty;
  final isGif = m.attachments.any((a) => a.isGif);
  MessageChoice a(MessageAction x) => MessageChoice.action(x);
  final time = m.createdAt.millisecondsSinceEpoch == 0 ? null : m.createdAt.toLocal();
  return showDeskMenu<MessageChoice>(
    context,
    at: at,
    colors: colors,
    header: canPost
        ? (ctx, choose) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                for (final e in quickReactions)
                  InkResponse(
                    key: Key('desk-react-$e'),
                    radius: 18,
                    onTap: () => choose(MessageChoice.react(e)),
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: m.reactions.any((r) => r.emoji == e && r.mine) ? colors.accent.withValues(alpha: 0.2) : null),
                      child: Text(e, style: const TextStyle(fontSize: 19)),
                    ),
                  ),
                // «⌄»: the whole emoji panel (phase 6 draws it; until then it asks the phone's panel through the same choice)
                InkResponse(key: const Key('desk-react-more'), radius: 18, onTap: () => choose(MessageChoice.action(MessageAction.reactMore)), child: SizedBox(width: 30, height: 30, child: Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: colors.fgMuted))),
              ]),
            )
        : null,
    entries: <DeskEntry<MessageChoice>>[
      if (canPost) DeskEntry<MessageChoice>(key: 'dm-reply', icon: Icons.reply_rounded, label: tr('chatc.menu.reply'), value: a(MessageAction.reply)),
      if (m.mine && canPost && m.kind == 'TEXT' && hasText) DeskEntry<MessageChoice>(key: 'dm-edit', icon: Icons.edit_outlined, label: tr('chatc.menu.edit'), value: a(MessageAction.edit)),
      if (canPost) DeskEntry<MessageChoice>(key: m.pinned ? 'dm-unpin' : 'dm-pin', icon: Icons.push_pin_outlined, label: tr(m.pinned ? 'chatc.menu.unpin' : 'chatc.menu.pin'), value: a(m.pinned ? MessageAction.unpin : MessageAction.pin)),
      if (hasText) DeskEntry<MessageChoice>(key: 'dm-copy', icon: Icons.copy_rounded, label: tr('chatc.menu.copy'), value: a(MessageAction.copy)),
      if (canForward && m.kind != 'POLL') DeskEntry<MessageChoice>(key: 'dm-forward', icon: Icons.forward_rounded, label: tr('chatc.menu.forward'), value: a(MessageAction.forward)),
      if (isGif && canPost) DeskEntry<MessageChoice>(key: 'dm-save-gif', icon: Icons.bookmark_add_outlined, label: tr('gifs.menu_save'), value: a(MessageAction.saveGif)),
      if (m.mine || canModerate) DeskEntry<MessageChoice>(key: 'dm-delete', icon: Icons.delete_outline_rounded, label: tr('chatc.menu.delete'), value: a(MessageAction.delete), danger: true),
      if (canForward) DeskEntry<MessageChoice>(key: 'dm-select', icon: Icons.check_circle_outline_rounded, label: tr('chatsel.menu.select'), value: a(MessageAction.select)),
    ],
    footer: time == null
        ? null
        : Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
            child: Text('✓ ${fmtListTime(time)}', key: const Key('desk-sent-at'), style: TextStyle(fontSize: 12, color: colors.fgMuted)),
          ),
  );
}
