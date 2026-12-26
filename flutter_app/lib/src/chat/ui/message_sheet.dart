import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import 'emoji_panel.dart';
import '../../theme/sheets.dart';

/// The six reactions on top of the message menu: the site's own six (`CHAT_REACTIONS` in `src/lib/chat-reactions.ts`;
/// `tests/flutter-quick-reactions.test.ts` fails when they differ).
const List<String> quickReactions = <String>['👍', '❤️', '😂', '🎉', '🔥', '👀'];

enum MessageAction { reply, copy, copyLink, edit, delete, pin, unpin, forward, select, saveGif, remind, mustRead, reactMore, note, removePreview }

/// What the person chose in the message menu: a reaction, or one of the actions.
class MessageChoice {
  const MessageChoice.action(MessageAction this.action) : emoji = null;
  const MessageChoice.react(String this.emoji) : action = null;
  final MessageAction? action;
  final String? emoji;
}

/// The menu of one message (F1c): the six quick reactions and «more» on top, the actions under them. What a person may do is decided by the server; the menu only hides
/// what could never work (edit on somebody else's message, write on a closed chat).
Future<MessageChoice?> showMessageSheet(
  BuildContext context, {
  required Message message,
  required bool canPost,
  required bool canModerate,
  required bool canForward,
  bool canRemind = false,
  bool canMustRead = false,
}) {
  final m = message;
  return showZkSheet<MessageChoice>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => _MessageSheet(message: m, canPost: canPost, canModerate: canModerate, canForward: canForward, canRemind: canRemind, canMustRead: canMustRead),
  );
}

class _MessageSheet extends ConsumerStatefulWidget {
  const _MessageSheet({required this.message, required this.canPost, required this.canModerate, required this.canForward, required this.canRemind, required this.canMustRead});
  final Message message;
  final bool canPost;
  final bool canModerate;
  final bool canForward;
  final bool canRemind;
  final bool canMustRead;

  @override
  ConsumerState<_MessageSheet> createState() => _MessageSheetState();
}

class _MessageSheetState extends ConsumerState<_MessageSheet> {
  bool _more = false;

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final m = widget.message;
    final canPost = widget.canPost;
    void pop(MessageAction a) => Navigator.of(context).pop(MessageChoice.action(a));
    final hasText = (m.body ?? '').isNotEmpty;
    final isGif = m.attachments.any((a) => a.isGif);
    return SafeArea(
      child: _more
          ? SizedBox(
              height: EmojiPanel.height + 8,
              child: EmojiPanel(
                onEmoji: (e) => Navigator.of(context).pop(MessageChoice.react(e)),
                onGif: (_) {},
                emojiOnly: true,
              ),
            )
          : SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                if (canPost)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    // the six and «+» share the width: 44 each where there is room, a little less on a narrow phone (320 wide: 42), never under a 40 target
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final size = math.max(40.0, math.min(44.0, box.maxWidth / (quickReactions.length + 1)));
                        return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: <Widget>[
                          for (final e in quickReactions)
                            InkResponse(
                              key: Key('react-$e'),
                              radius: 26,
                              onTap: () => Navigator.of(context).pop(MessageChoice.react(e)),
                              child: Container(
                                width: size,
                                height: size,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(shape: BoxShape.circle, color: m.reactions.any((r) => r.emoji == e && r.mine) ? c.accent.withValues(alpha: 0.2) : null),
                                child: Text(e, style: TextStyle(fontSize: 26 * size / 44)),
                              ),
                            ),
                          InkResponse(
                            key: const Key('react-more'),
                            radius: 26,
                            onTap: () => setState(() => _more = true),
                            child: Container(width: size, height: size, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: c.surface2), child: Icon(Icons.add, color: c.fgMuted)),
                          ),
                        ]);
                      },
                    ),
                  ),
                if (canPost) ListTile(key: const Key('menu-reply'), leading: const Icon(Icons.reply), title: Text(tr('chatc.menu.reply')), onTap: () => pop(MessageAction.reply)),
                if (hasText) ListTile(key: const Key('menu-copy'), leading: const Icon(Icons.copy), title: Text(tr('chatc.menu.copy')), onTap: () => pop(MessageAction.copy)),
                ListTile(key: const Key('menu-copy-link'), leading: const Icon(Icons.link_rounded), title: Text(tr('chatui.menu.copy_link')), onTap: () => pop(MessageAction.copyLink)),
                if (m.mine && canPost && m.kind == 'TEXT' && hasText) ListTile(key: const Key('menu-edit'), leading: const Icon(Icons.edit), title: Text(tr('chatc.menu.edit')), onTap: () => pop(MessageAction.edit)),
                if (canPost) ListTile(key: Key(m.pinned ? 'menu-unpin' : 'menu-pin'), leading: Icon(m.pinned ? Icons.push_pin_outlined : Icons.push_pin), title: Text(tr(m.pinned ? 'chatc.menu.unpin' : 'chatc.menu.pin')), onTap: () => pop(m.pinned ? MessageAction.unpin : MessageAction.pin)),
                if (widget.canForward && m.kind != 'POLL') ListTile(key: const Key('menu-forward'), leading: const Icon(Icons.forward_rounded), title: Text(tr('chatc.menu.forward')), onTap: () => pop(MessageAction.forward)),
                if (isGif && canPost) ListTile(key: const Key('menu-save-gif'), leading: const Icon(Icons.bookmark_add_outlined), title: Text(tr('gifs.menu_save')), onTap: () => pop(MessageAction.saveGif)),
                if (widget.canForward) ListTile(key: const Key('menu-select'), leading: const Icon(Icons.check_circle_outline), title: Text(tr('chatsel.menu.select')), onTap: () => pop(MessageAction.select)),
                if (widget.canModerate) ListTile(key: const Key('menu-note'), leading: const Icon(Icons.sticky_note_2_outlined), title: Text(tr('chatc.menu.note')), onTap: () => pop(MessageAction.note)),
                if (m.mine && m.kind == 'TEXT' && m.json['preview'] is Map) ListTile(key: const Key('menu-remove-preview'), leading: const Icon(Icons.link_off_rounded), title: Text(tr('chatlp.menu_remove')), onTap: () => pop(MessageAction.removePreview)),
                if (widget.canRemind) ListTile(key: const Key('menu-remind'), leading: const Icon(Icons.alarm_rounded), title: Text(tr('chatc.menu.remind')), onTap: () => pop(MessageAction.remind)),
                if (widget.canMustRead && hasText && m.kind == 'TEXT') ListTile(key: const Key('menu-must-read'), leading: const Icon(Icons.mark_chat_read_outlined), title: Text(tr(m.mustReadOn ? 'mustread.menu.off' : 'mustread.menu.on')), onTap: () => pop(MessageAction.mustRead)),
                if (m.mine || widget.canModerate) ListTile(key: const Key('menu-delete'), leading: Icon(Icons.delete, color: c.danger), title: Text(tr('chatc.menu.delete'), style: TextStyle(color: c.danger)), onTap: () => pop(MessageAction.delete)),
              ]),
            ),
    );
  }
}
