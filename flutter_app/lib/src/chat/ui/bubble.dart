import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../theme/glass.dart' show contrastOf, luminanceOf;
import '../../theme/palettes.g.dart' show ZkColors;
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import '../chat_state.dart' show uploadProgressProvider;
import '../items.dart';
import '../outbox.dart';
import '../album_layout.dart';
import '../emoji_data.dart';
import 'emoji_panel.dart' show ZakiSticker;
import 'attachments.dart';
import 'avatar.dart';
import 'swipe_reply.dart';
import 'cards.dart';

/// The measurements of a bubble, from the site's phone chat (`src/components/chat/message/message-item.tsx`: `rounded-2xl border px-3 py-2`, text 14, the time 12,
/// the name 12 semibold, `max-w-[85%]`, a 28 picture). A test pins them by measuring.
class BubbleMetrics {
  const BubbleMetrics._();
  static const double radius = 16;

  /// The corner next to its author, on the last bubble of a run (`rounded-ee-md` / `rounded-es-md`).
  static const double nearRadius = 6;
  static const double text = 14;
  static const double textHeight = 1.625;
  static const double time = 12;
  static const double senderName = 12;
  static const double sideMargin = 8;
  static const double padX = 12;
  static const double padY = 8;
  static const double share = 0.85;
  static const double groupAvatar = 28;
  static const double avatarGap = 6;

  /// 85% of the row (the screen less its side margins, less the picture and its gap when the others' pictures stand beside the bubbles).
  static double maxWidth(double parent, {bool groupAvatar = false}) =>
      (parent -
          2 * sideMargin -
          (groupAvatar ? BubbleMetrics.groupAvatar + avatarGap : 0)) *
      share;
}

/// What a bubble is made of: mine in the accent at 10% with the accent at 30% for its edge, the others' on the surface with the hairline (`border-accent/30
/// bg-accent/10` · `border-border bg-surface`); the words in the text colour either way. Pure.
({Color fill, Color border, Color ink}) bubbleLook(
  ZkColors c, {
  required bool mine,
}) => mine
    ? (
        fill: Color.alphaBlend(c.accent.withValues(alpha: 0.10), c.surface),
        border: c.accent.withValues(alpha: 0.30),
        ink: c.fg,
      )
    : (fill: c.surface, border: c.border, ink: c.fg);

/// The corners of a bubble: round all round, and the last bubble of a run keeps a small corner at the bottom next to where it stands — mine at the END of
/// the line (the left in Arabic), the others' at its START (the right). Pure.
BorderRadiusDirectional bubbleRadius({
  required bool mine,
  required bool lastInRun,
}) {
  const big = Radius.circular(BubbleMetrics.radius);
  const small = Radius.circular(BubbleMetrics.nearRadius);
  return BorderRadiusDirectional.only(
    topStart: big,
    topEnd: big,
    bottomStart: mine || !lastInRun ? big : small,
    bottomEnd: mine && lastInRun ? small : big,
  );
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
  const MessageBubble({super.key, required this.item, required this.onLongPress, this.onPress, this.onSwipeReply, this.onSecondary, this.onReplyTap, this.onReact, this.onVote, this.onTick, this.onSelectTap, this.selecting = false, this.selected = false, this.flash = false, this.group = false});

  final MessageItem item;
  final void Function(Message m) onLongPress;

  /// A long press with where the bubble is on the screen and where the finger is: the phone's message menu grows from there. Absent: [onLongPress].
  final void Function(Message m, Rect bubble, Offset finger)? onPress;

  /// A swipe toward the end of the line past the trigger (the site's swipe-to-reply): set only where I may reply to this message; absent: no swipe.
  final void Function(Message m)? onSwipeReply;

  /// A right click (the Windows program): where the mouse is.
  final void Function(Message m, Offset at)? onSecondary;
  final void Function(String id)? onReplyTap;

  /// A tap on a reaction chip: toggles my own reaction of that emoji.
  final void Function(Message m, String emoji)? onReact;

  /// A vote on a poll and a tick on a checklist item (F1c).
  final void Function(Message m, List<String> optionIds)? onVote;
  final void Function(Message m, String itemId, bool done)? onTick;

  /// Selection mode (F1c): the whole row is a tap target that ticks the message.
  final bool selecting;
  final bool selected;
  final void Function(Message m)? onSelectTap;

  /// The message a jump landed on shows for a moment.
  final bool flash;
  final bool group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final m = item.message;
    if (m.isSystem) return CenterPill(text: systemSentence(m));
    final mine = m.mine;
    final look = bubbleLook(c, mine: mine);
    final fg = look.ink;
    final width = MediaQuery.sizeOf(context).width;
    final showAvatar = group && !mine;
    final maxW = BubbleMetrics.maxWidth(width, groupAvatar: showAvatar);
    final bubble = Builder(builder: (bubbleContext) => GestureDetector(
      onLongPressStart: (d) {
        final press = onPress;
        // the box of the bubble itself (this Builder's first render object is the detector over it), not of the whole row
        final box = bubbleContext.findRenderObject();
        if (press != null && box is RenderBox && box.hasSize) {
          press(m, box.localToGlobal(Offset.zero) & box.size, d.globalPosition);
        } else {
          onLongPress(m);
        }
      },
      onSecondaryTapDown: onSecondary == null ? null : (d) => onSecondary!(m, d.globalPosition),
      child: Container(
        key: Key('bubble-${m.id}'),
        constraints: BoxConstraints(maxWidth: maxW, minWidth: 56),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: BubbleMetrics.padX,
          vertical: BubbleMetrics.padY,
        ),
        decoration: BoxDecoration(
          color: look.fill,
          border: Border.all(color: look.border),
          borderRadius: bubbleRadius(mine: mine, lastInRun: item.lastInRun),
        ),
        child: _Content(
          message: m,
          fg: fg,
          fill: look.fill,
          mine: mine,
          onReplyTap: onReplyTap,
          onReact: selecting ? null : onReact,
          onVote: selecting ? null : onVote,
          onTick: selecting ? null : onTick,
          innerWidth: maxW - 2 * BubbleMetrics.padX - 2,
        ),
      ),
    ));
    // the others' name stands over the first bubble of their run, small and quiet, outside it (`mb-0.5 px-1 text-xs font-semibold text-fg-muted`)
    final named = item.showAuthor
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 4, bottom: 2),
                child: Text(
                  m.authorName,
                  key: Key('author-${m.id}'),
                  style: TextStyle(
                    fontSize: BubbleMetrics.senderName,
                    fontWeight: FontWeight.w600,
                    color: c.fgMuted,
                  ),
                ),
              ),
              bubble,
            ],
          )
        : bubble;
    final row = Padding(
      padding: EdgeInsets.only(
        top: item.firstInRun ? 10 : 2,
        left: BubbleMetrics.sideMargin,
        right: BubbleMetrics.sideMargin,
      ),
      child: Row(
        // in the reading direction, as the site's: the others start the line (the right in Arabic), mine stand at its end (the left)
        mainAxisAlignment: mine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          if (showAvatar) ...<Widget>[
            SizedBox(
              width: BubbleMetrics.groupAvatar,
              child: item.lastInRun
                  ? ZkAvatar(
                      name: m.authorName,
                      url: m.authorAvatar,
                      size: BubbleMetrics.groupAvatar,
                    )
                  : null,
            ),
            const SizedBox(width: BubbleMetrics.avatarGap),
          ],
          Flexible(child: named),
        ],
      ),
    );
    final tint = selected ? c.accent.withValues(alpha: 0.16) : (flash ? c.accent.withValues(alpha: 0.12) : Colors.transparent);
    if (!selecting) {
      final swipe = onSwipeReply;
      final lane = SwipeReply(enabled: swipe != null && !m.deleted, onReply: () => swipe?.call(m), child: row);
      return AnimatedContainer(duration: const Duration(milliseconds: 300), color: tint, child: lane);
    }
    return GestureDetector(
      key: Key('select-${m.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => onSelectTap?.call(m),
      onLongPress: () => onSelectTap?.call(m),
      child: Container(
        color: tint,
        child: Row(
          children: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 8),
              child: Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
                key: Key(selected ? 'selected-${m.id}' : 'unselected-${m.id}'),
                size: 22,
                color: selected ? c.accent : c.fgMuted,
                semanticLabel: tr('chatsel.check'),
              ),
            ),
            // the bubble ignores its own taps here: the row takes them
            Expanded(child: IgnorePointer(child: row)),
          ],
        ),
      ),
    );
  }
}

class _Content extends ConsumerWidget {
  const _Content({
    required this.message,
    required this.fg,
    required this.fill,
    required this.mine,
    required this.innerWidth,
    this.onReplyTap,
    this.onReact,
    this.onVote,
    this.onTick,
  });
  final Message message;

  /// The room inside the bubble (its widest size less the padding): the mosaic of pictures takes it.
  final double innerWidth;
  final Color fg;

  /// The bubble's own fill, for what is drawn on it.
  final Color fill;
  final bool mine;
  final void Function(String id)? onReplyTap;
  final void Function(Message m, String emoji)? onReact;
  final void Function(Message m, List<String> optionIds)? onVote;
  final void Function(Message m, String itemId, bool done)? onTick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final m = message;
    final reply = m.replyTo;
    final timeStyle = TextStyle(fontSize: BubbleMetrics.time, color: c.fgMuted);
    final text = m.deleted ? tr('chatc.deleted') : (m.body ?? '');
    // one to three emoji and nothing else are drawn large; one of Zaki's stickers alone is its picture
    final sticker = m.deleted ? null : wholeZakiId(m.body);
    final bigCount = m.deleted || sticker != null
        ? null
        : emojiOnlyCount(m.body);
    final bodyStyle = TextStyle(
      fontSize: bigCount == null
          ? BubbleMetrics.text
          : (bigCount == 1 ? 52.0 : (bigCount == 2 ? 44.0 : 36.0)),
      color: fg,
      height: bigCount == null ? BubbleMetrics.textHeight : 1.15,
      fontStyle: m.deleted ? FontStyle.italic : FontStyle.normal,
    );
    final hasFiles = m.attachments.isNotEmpty && !m.deleted;
    // a message of pictures and no words: the time sits on the corner of the mosaic, like Telegram, instead of a line of its own
    final pictureOnly = hasFiles && (m.body ?? '').trim().isEmpty && m.attachments.every((a) => isAlbumMedia(kind: a.kind, mime: a.mime, url: a.url) && !a.round);
    final meta = Container(
      padding: pictureOnly
          ? const EdgeInsets.symmetric(horizontal: 6, vertical: 1)
          : EdgeInsets.zero,
      decoration: pictureOnly
          ? BoxDecoration(
              color: c.scrim.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(10),
            )
          : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (m.pinned && !m.deleted)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 3),
              child: Icon(
                Icons.push_pin,
                key: const Key('pinned-mark'),
                size: 12,
                color: pictureOnly ? c.onPhoto : c.fgMuted,
                semanticLabel: tr('chatc.pinned'),
              ),
            ),
          if (m.edited && !m.deleted)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 4),
              child: Text(
                tr('chatc.edited'),
                style: pictureOnly
                    ? timeStyle.copyWith(color: c.onPhoto)
                    : timeStyle,
              ),
            ),
          Text(
            fmtTime12(m.createdAt),
            style: pictureOnly
                ? timeStyle.copyWith(color: c.onPhoto)
                : timeStyle,
          ),
          if (mine && m.status != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 3),
              child: _StatusIcon(
                status: m.status!,
                fg: pictureOnly ? c.onPhoto : c.fgMuted,
                read: pictureOnly ? c.onPhoto : c.info,
              ),
            ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (m.forwardedFrom != null)
          Text(
            '${m.forwardedFrom}',
            style: TextStyle(
              fontSize: 13,
              color: c.accent,
              fontWeight: FontWeight.w600,
            ),
          ),
        if (reply != null)
          _ReplyBlock(reply: reply, fg: fg, bg: fill, onTap: onReplyTap),
        if (m.poll != null && !m.deleted) ...<Widget>[
          Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(m.body ?? '', style: TextStyle(fontSize: BubbleMetrics.text, fontWeight: FontWeight.w700, color: fg))),
          PollCard(message: m, fg: fg, onVote: (msg, ids) => onVote?.call(msg, ids)),
          Align(alignment: AlignmentDirectional.centerEnd, child: meta),
        ] else if (m.checklist != null && !m.deleted) ...<Widget>[
          Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(m.body ?? '', style: TextStyle(fontSize: BubbleMetrics.text, fontWeight: FontWeight.w700, color: fg))),
          ChecklistCard(message: m, fg: fg, onTick: (msg, id, done) => onTick?.call(msg, id, done)),
          Align(alignment: AlignmentDirectional.centerEnd, child: meta),
        ],
        if (hasFiles) MessageAttachments(message: m, width: innerWidth, fg: fg, overlay: pictureOnly ? meta : null),
        // the text ends with an invisible gap as wide as the time, and the time sits in that gap: one line costs one line, as in Telegram
        if (sticker != null) ...<Widget>[
          Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: ZakiSticker(key: Key('sticker-$sticker'), id: sticker, size: 128)),
          Align(alignment: AlignmentDirectional.centerEnd, child: meta),
        ] else if (!pictureOnly && m.poll == null && m.checklist == null)
          Stack(
            children: <Widget>[
              Text.rich(
                TextSpan(children: <InlineSpan>[
                  TextSpan(text: text, style: bodyStyle),
                  WidgetSpan(child: SizedBox(width: _metaWidth(m, mine), height: 14)),
                ]),
              ),
              PositionedDirectional(end: 0, bottom: 0, child: meta),
            ],
          ),
        if (m.reactions.isNotEmpty && !m.deleted) Padding(padding: const EdgeInsets.only(top: 4), child: Wrap(spacing: 4, runSpacing: 4, children: <Widget>[for (final r in m.reactions) _ReactionChip(reaction: r, fg: fg, onTap: onReact == null ? null : () => onReact!(m, r.emoji))])),
      ],
    );
  }

  double _metaWidth(Message m, bool mine) => 58 + (m.pinned && !m.deleted ? 15 : 0) + (m.edited && !m.deleted ? 44 : 0) + (mine && m.status != null ? 18 : 0);
}

class _StatusIcon extends StatelessWidget {
  const _StatusIcon({
    required this.status,
    required this.fg,
    required this.read,
  });
  final String status;
  final Color fg;
  final Color read;

  @override
  Widget build(BuildContext context) => Icon(
    status == 'sent' ? Icons.done : Icons.done_all,
    size: 15,
    color: status == 'read' ? read : fg,
    semanticLabel: tr(
      status == 'read'
          ? 'chatc.tick.read'
          : (status == 'sent' ? 'chatc.tick.sent' : 'chatc.tick.delivered'),
    ),
  );
}

/// The colour of a quoted reply inside a bubble: the accent where it reads on the bubble (3:1), else the bubble's own text colour — on a theme whose
/// own bubble IS the accent («ليل»), an accent name vanished and left an empty gap (the owner's phone, 13/12). Pure.
Color replyInk({required Color accent, required Color bubble, required Color text}) {
  double lum(Color x) => luminanceOf(x.r, x.g, x.b);
  return contrastOf(lum(accent), lum(bubble)) >= 3 ? accent : text;
}

class _ReplyBlock extends ConsumerWidget {
  const _ReplyBlock({required this.reply, required this.fg, required this.bg, this.onTap});
  final ReplyRef reply;
  final Color fg;
  final Color bg;
  final void Function(String id)? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final preview = reply.deleted ? tr('chatc.deleted') : (reply.quote ?? reply.preview ?? tr('chatc.message_fallback'));
    final ink = replyInk(accent: c.accent, bubble: bg, text: fg);
    return GestureDetector(
      onTap: onTap == null ? null : () => onTap!(reply.id),
      child: Container(
        key: const Key('reply-block'),
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsetsDirectional.only(start: 8, top: 3, bottom: 3, end: 6),
        decoration: BoxDecoration(color: ink.withValues(alpha: 0.12), border: BorderDirectional(start: BorderSide(color: ink, width: 3)), borderRadius: BorderRadius.circular(4)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: <Widget>[
          Text(reply.authorName, key: const Key('reply-author'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ink)),
          Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: fg)),
        ]),
      ),
    );
  }
}

class _ReactionChip extends StatelessWidget {
  const _ReactionChip({required this.reaction, required this.fg, this.onTap});
  final Reaction reaction;
  final Color fg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: Key('reaction-${reaction.emoji}'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: fg.withValues(alpha: reaction.mine ? 0.28 : 0.12), borderRadius: BorderRadius.circular(12)),
          child: Semantics(label: tr('chatc.reaction', <String, Object?>{'emoji': reaction.emoji, 'count': reaction.count}), excludeSemantics: true, child: Text('${reaction.emoji} ${reaction.count}', style: TextStyle(fontSize: 13, color: fg))),
        ),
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
    final look = bubbleLook(c, mine: true);
    return Padding(
      padding: EdgeInsets.only(
        top: item.firstInRun ? 10 : 2,
        left: BubbleMetrics.sideMargin,
        right: BubbleMetrics.sideMargin,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          Flexible(
            child: Container(
              key: Key('pending-${o.clientId}'),
              constraints: BoxConstraints(
                maxWidth: BubbleMetrics.maxWidth(width),
              ),
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: BubbleMetrics.padX,
                vertical: BubbleMetrics.padY,
              ),
              decoration: BoxDecoration(
                color: look.fill,
                border: Border.all(color: look.border),
                borderRadius: bubbleRadius(mine: true, lastInRun: true),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (o.files.isNotEmpty) _PendingFiles(item: o, fg: look.ink),
                  if (o.body.isNotEmpty || o.files.isEmpty)
                    Text(
                      o.body.isEmpty ? tr('outbox.attachments_only') : o.body,
                      style: TextStyle(
                        fontSize: BubbleMetrics.text,
                        color: look.ink,
                        height: BubbleMetrics.textHeight,
                      ),
                    ),
                  const SizedBox(height: 2),
                  if (!o.failed)
                    Text(
                      o.files.isNotEmpty
                          ? tr('chat.f.uploading')
                          : tr('outbox.pending'),
                      style: TextStyle(
                        fontSize: BubbleMetrics.time,
                        color: c.fgMuted,
                      ),
                    )
                  else ...<Widget>[
                    Text(
                      '${tr('outbox.failed')}: ${tr(o.reason ?? 'outbox.reason.other')}',
                      style: TextStyle(
                        fontSize: 13,
                        color: c.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Wrap(
                      spacing: 4,
                      children: <Widget>[
                        TextButton(
                          key: const Key('pending-retry'),
                          onPressed: onRetry,
                          child: Text(tr('outbox.retry')),
                        ),
                        TextButton(
                          key: const Key('pending-edit'),
                          onPressed: onEdit,
                          child: Text(tr('outbox.edit')),
                        ),
                        TextButton(
                          key: const Key('pending-delete'),
                          onPressed: onDelete,
                          child: Text(tr('outbox.delete')),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The files of a message that is still on its way: small pictures of what was picked, and one bar for what the upload has sent.
class _PendingFiles extends ConsumerWidget {
  const _PendingFiles({required this.item, required this.fg});
  final OutboxItem item;
  final Color fg;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final progress = ref.watch(uploadProgressProvider.select((m) => m[item.clientId]));
    final done = item.files.where((f) => f.uploaded).length;
    // the whole message's share: finished files count full, the one on its way by its own progress
    final share = item.files.isEmpty ? 0.0 : (done + (done < item.files.length ? (progress ?? 0) : 0)) / item.files.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: <Widget>[
      Wrap(spacing: 4, runSpacing: 4, children: <Widget>[
        for (final f in item.files)
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              key: Key('pending-file-${f.name}'),
              width: f.kind == 'IMAGE' ? 84 : null,
              height: f.kind == 'IMAGE' ? 84 : null,
              color: fg.withValues(alpha: 0.12),
              padding: f.kind == 'IMAGE' ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: f.kind == 'IMAGE'
                  ? LocalThumb(path: f.path, kind: f.kind, size: 84)
                  : Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                      LocalThumb(path: f.path, kind: f.kind, size: 28),
                      const SizedBox(width: 6),
                      ConstrainedBox(constraints: const BoxConstraints(maxWidth: 150), child: Text(f.isVoice ? tr('chat.f.voice_label') : f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: fg))),
                    ]),
            ),
          ),
      ]),
      if (!item.failed && item.files.any((f) => !f.uploaded))
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 2),
          child: SizedBox(width: 160, child: ClipRRect(borderRadius: BorderRadius.circular(2), child: LinearProgressIndicator(key: const Key('upload-progress'), value: share <= 0 ? null : share, minHeight: 3, color: c.accent2, backgroundColor: fg.withValues(alpha: 0.2)))),
        ),
    ]);
  }
}

Future<void> copyText(String text) => Clipboard.setData(ClipboardData(text: text));
