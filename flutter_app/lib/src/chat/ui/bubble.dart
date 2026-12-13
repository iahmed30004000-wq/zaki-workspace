import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import '../items.dart';
import 'avatar.dart';

/// The measurements of a bubble, from the Android client of `docs/telegram-parity/06-message-bubble.md` (dp = logical pixel). A test pins them by measuring.
class BubbleMetrics {
  const BubbleMetrics._();
  static const double radius = 17;
  static const double nearRadius = 6;
  static const double text = 16;
  static const double time = 12;
  static const double senderName = 14;
  static const double sideMargin = 8;

  /// Parent width minus 80 dp, minus 52 dp more with a group avatar.
  static double maxWidth(double parent, {bool groupAvatar = false}) => parent - 80 - (groupAvatar ? 52 : 0);
  static const double groupAvatar = 28;
}

/// The corners of a bubble. Outgoing bubbles lean on the RIGHT edge of the screen and incoming on the LEFT (as in Telegram, in either direction of the text): the
/// corners on the leaning side are small inside a run, and the last bubble of a run keeps a small corner where its tail would be. Pure.
BorderRadius bubbleRadius({required bool mine, required bool firstInRun}) {
  const big = Radius.circular(BubbleMetrics.radius);
  const small = Radius.circular(BubbleMetrics.nearRadius);
  final top = firstInRun ? big : small;
  // the bottom corner on the leaning side is small everywhere: inside a run it joins the next bubble, and the last one carries the tail
  return mine
      ? BorderRadius.only(topLeft: big, bottomLeft: big, topRight: top, bottomRight: small)
      : BorderRadius.only(topRight: big, bottomRight: big, topLeft: top, bottomLeft: small);
}

/// A date heading, an unread divider or a system line: the pill in the middle.
class CenterPill extends ConsumerWidget {
  const CenterPill({super.key, required this.text, this.strong = false});
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: strong ? c.accent : c.surface2, borderRadius: BorderRadius.circular(14)),
          child: Text(text, style: TextStyle(fontSize: 13, color: strong ? c.accentFg : c.fgMuted, fontWeight: FontWeight.w500)),
        ),
      ),
    );
  }
}

class MessageBubble extends ConsumerWidget {
  const MessageBubble({super.key, required this.item, required this.onLongPress, this.onReplyTap, this.group = false});

  final MessageItem item;
  final void Function(Message m) onLongPress;
  final void Function(String id)? onReplyTap;
  final bool group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final m = item.message;
    if (m.isSystem) return CenterPill(text: systemSentence(m));
    final mine = m.mine;
    final bg = mine ? c.bubbleOut : c.bubbleIn;
    final fg = mine ? c.bubbleOutFg : c.bubbleInFg;
    final width = MediaQuery.sizeOf(context).width;
    final showAvatar = group && !mine;
    final maxW = BubbleMetrics.maxWidth(width, groupAvatar: showAvatar);
    final bubble = GestureDetector(
      onLongPress: () => onLongPress(m),
      child: Container(
        key: Key('bubble-${m.id}'),
        constraints: BoxConstraints(maxWidth: maxW, minWidth: 56),
        padding: const EdgeInsetsDirectional.fromSTEB(11, 6, 11, 6),
        decoration: BoxDecoration(color: bg, borderRadius: bubbleRadius(mine: mine, firstInRun: item.firstInRun)),
        child: _Content(message: m, fg: fg, mine: mine, showAuthor: item.showAuthor, onReplyTap: onReplyTap),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(top: item.firstInRun ? 6 : 2, left: BubbleMetrics.sideMargin, right: BubbleMetrics.sideMargin),
      child: Row(
        // physical sides: mine on the right, the others on the left, like Telegram
        textDirection: TextDirection.ltr,
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          if (showAvatar) ...<Widget>[
            SizedBox(width: BubbleMetrics.groupAvatar, child: item.lastInRun ? ZkAvatar(name: m.authorName, url: m.authorAvatar, size: BubbleMetrics.groupAvatar) : null),
            const SizedBox(width: 6),
          ],
          Flexible(child: bubble),
        ],
      ),
    );
  }
}

class _Content extends ConsumerWidget {
  const _Content({required this.message, required this.fg, required this.mine, required this.showAuthor, this.onReplyTap});
  final Message message;
  final Color fg;
  final bool mine;
  final bool showAuthor;
  final void Function(String id)? onReplyTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final m = message;
    final reply = m.replyTo;
    final timeStyle = TextStyle(fontSize: BubbleMetrics.time, color: fg.withValues(alpha: 0.65));
    final text = m.deleted ? tr('chatc.deleted') : (m.body ?? '');
    final bodyStyle = TextStyle(fontSize: BubbleMetrics.text, color: fg, height: 1.3125, fontStyle: m.deleted ? FontStyle.italic : FontStyle.normal);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (showAuthor) Padding(padding: const EdgeInsets.only(bottom: 2), child: Text(m.authorName, style: TextStyle(fontSize: BubbleMetrics.senderName, fontWeight: FontWeight.w700, color: avatarColor(c, m.authorName)))),
        if (m.forwardedFrom != null) Text('${m.forwardedFrom}', style: TextStyle(fontSize: 13, color: c.accent, fontWeight: FontWeight.w600)),
        if (reply != null) _ReplyBlock(reply: reply, fg: fg, onTap: onReplyTap),
        if (m.attachments.isNotEmpty && !m.deleted)
          for (final a in m.attachments) Padding(padding: const EdgeInsets.only(bottom: 2), child: _AttachmentLine(attachment: a, fg: fg)),
        // the text ends with an invisible gap as wide as the time, and the time sits in that gap: one line costs one line, as in Telegram
        Stack(
          children: <Widget>[
            Text.rich(
              TextSpan(children: <InlineSpan>[
                TextSpan(text: text, style: bodyStyle),
                WidgetSpan(child: SizedBox(width: _metaWidth(m, mine), height: 14)),
              ]),
            ),
            PositionedDirectional(
              end: 0,
              bottom: 0,
              child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                if (m.edited && !m.deleted) Padding(padding: const EdgeInsetsDirectional.only(end: 4), child: Text(tr('chatc.edited'), style: timeStyle)),
                Text(fmtTime12(m.createdAt), style: timeStyle),
                if (mine && m.status != null) Padding(padding: const EdgeInsetsDirectional.only(start: 3), child: _StatusIcon(status: m.status!, fg: fg)),
              ]),
            ),
          ],
        ),
        if (m.reactions.isNotEmpty && !m.deleted) Padding(padding: const EdgeInsets.only(top: 4), child: Wrap(spacing: 4, runSpacing: 4, children: <Widget>[for (final r in m.reactions) _ReactionChip(reaction: r, fg: fg)])),
      ],
    );
  }

  double _metaWidth(Message m, bool mine) => 58 + (m.edited && !m.deleted ? 44 : 0) + (mine && m.status != null ? 18 : 0);
}

class _StatusIcon extends StatelessWidget {
  const _StatusIcon({required this.status, required this.fg});
  final String status;
  final Color fg;

  @override
  Widget build(BuildContext context) => Icon(status == 'sent' ? Icons.done : Icons.done_all, size: 15, color: fg.withValues(alpha: status == 'read' ? 1 : 0.65), semanticLabel: tr(status == 'read' ? 'chatc.tick.read' : (status == 'sent' ? 'chatc.tick.sent' : 'chatc.tick.delivered')));
}

class _ReplyBlock extends ConsumerWidget {
  const _ReplyBlock({required this.reply, required this.fg, this.onTap});
  final ReplyRef reply;
  final Color fg;
  final void Function(String id)? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final preview = reply.deleted ? tr('chatc.deleted') : (reply.quote ?? reply.preview ?? tr('chatc.message_fallback'));
    return GestureDetector(
      onTap: onTap == null ? null : () => onTap!(reply.id),
      child: Container(
        key: const Key('reply-block'),
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsetsDirectional.only(start: 8, top: 3, bottom: 3, end: 6),
        decoration: BoxDecoration(color: c.accent.withValues(alpha: 0.12), border: BorderDirectional(start: BorderSide(color: c.accent, width: 3)), borderRadius: BorderRadius.circular(4)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: <Widget>[
          Text(reply.authorName, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.accent)),
          Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: fg)),
        ]),
      ),
    );
  }
}

/// An attachment as a line (F1b draws pictures, files and voice): its name and size. A placeholder that already tells the truth about what is there.
class _AttachmentLine extends StatelessWidget {
  const _AttachmentLine({required this.attachment, required this.fg});
  final Attachment attachment;
  final Color fg;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
        Icon(Icons.attach_file, size: 18, color: fg),
        const SizedBox(width: 4),
        Flexible(child: Text(attachment.name.isEmpty ? tr('chatui.row.attachment') : attachment.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, color: fg))),
      ]);
}

class _ReactionChip extends StatelessWidget {
  const _ReactionChip({required this.reaction, required this.fg});
  final Reaction reaction;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: fg.withValues(alpha: reaction.mine ? 0.28 : 0.12), borderRadius: BorderRadius.circular(12)),
        child: Text('${reaction.emoji} ${reaction.count}', style: TextStyle(fontSize: 13, color: fg)),
      );
}

/// A message the person wrote that the server has not confirmed: «بانتظار الإرسال», or why it failed, with its three choices.
class PendingBubble extends ConsumerWidget {
  const PendingBubble({super.key, required this.item, required this.onRetry, required this.onDelete, required this.onEdit});
  final PendingItem item;
  final VoidCallback onRetry;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final o = item.item;
    final width = MediaQuery.sizeOf(context).width;
    return Padding(
      padding: EdgeInsets.only(top: item.firstInRun ? 6 : 2, left: BubbleMetrics.sideMargin, right: BubbleMetrics.sideMargin),
      child: Row(
        textDirection: TextDirection.ltr,
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          Flexible(
            child: Container(
              key: Key('pending-${o.clientId}'),
              constraints: BoxConstraints(maxWidth: BubbleMetrics.maxWidth(width)),
              padding: const EdgeInsetsDirectional.fromSTEB(11, 6, 11, 6),
              decoration: BoxDecoration(color: c.bubbleOut, borderRadius: bubbleRadius(mine: true, firstInRun: item.firstInRun)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: <Widget>[
                Text(o.body.isEmpty ? tr('outbox.attachments_only') : o.body, style: TextStyle(fontSize: BubbleMetrics.text, color: c.bubbleOutFg, height: 1.3125)),
                const SizedBox(height: 2),
                if (!o.failed)
                  Text(tr('outbox.pending'), style: TextStyle(fontSize: BubbleMetrics.time, color: c.bubbleOutFg.withValues(alpha: 0.65)))
                else ...<Widget>[
                  Text('${tr('outbox.failed')}: ${tr(o.reason ?? 'outbox.reason.other')}', style: TextStyle(fontSize: 13, color: c.danger, fontWeight: FontWeight.w600)),
                  Wrap(spacing: 4, children: <Widget>[
                    TextButton(key: const Key('pending-retry'), onPressed: onRetry, child: Text(tr('outbox.retry'))),
                    TextButton(key: const Key('pending-edit'), onPressed: onEdit, child: Text(tr('outbox.edit'))),
                    TextButton(key: const Key('pending-delete'), onPressed: onDelete, child: Text(tr('outbox.delete'))),
                  ]),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> copyText(String text) => Clipboard.setData(ClipboardData(text: text));
