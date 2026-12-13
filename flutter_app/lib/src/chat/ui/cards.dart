import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/zk_theme.dart';
import '../chat_models.dart';

/// «استطلاع» inside a bubble (F1c): the options with their share, tap to vote (a single-choice poll takes one, a multiple one any number), «سحب صوتي» to withdraw.
/// The site decides who may vote and what is shown; a closed poll, a guest, or a poll that hides its results is drawn as the site sends it.
class PollCard extends ConsumerWidget {
  const PollCard({super.key, required this.message, required this.fg, required this.onVote});
  final Message message;
  final Color fg;
  final void Function(Message m, List<String> optionIds) onVote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final poll = message.poll;
    if (poll == null) return const SizedBox.shrink();
    final mine = poll.mine;
    void tap(PollOption o) {
      if (!poll.canVote || poll.closed) return;
      if (poll.noRevote && mine.isNotEmpty) return;
      final next = poll.multiple ? (mine.contains(o.id) ? <String>[for (final x in mine) if (x != o.id) x] : <String>[...mine, o.id]) : (mine.contains(o.id) ? <String>[] : <String>[o.id]);
      onVote(message, next);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: <Widget>[
      Text(poll.closed ? tr('chatc.poll.closed') : tr(poll.multiple ? 'chatc.poll.kind.multiple' : 'chatc.poll.kind.single') + (poll.anonymous ? ' · ${tr('chatc.poll.kind.anonymous')}' : ''), style: TextStyle(fontSize: 12, color: fg.withValues(alpha: 0.7))),
      const SizedBox(height: 4),
      for (final o in poll.options)
        InkWell(
          key: Key('poll-option-${o.id}'),
          onTap: () => tap(o),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
              Row(children: <Widget>[
                Icon(poll.multiple ? (o.mine ? Icons.check_box : Icons.check_box_outline_blank) : (o.mine ? Icons.radio_button_checked : Icons.radio_button_unchecked), size: 20, color: o.mine ? c.accent : fg.withValues(alpha: 0.6)),
                const SizedBox(width: 8),
                Expanded(child: Text(o.text, style: TextStyle(fontSize: 15, color: fg))),
                if (!poll.resultsHidden) Text('${o.percent}%', style: TextStyle(fontSize: 13, color: fg.withValues(alpha: 0.8))),
              ]),
              if (!poll.resultsHidden)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 28, top: 3),
                  child: ClipRRect(borderRadius: BorderRadius.circular(3), child: LinearProgressIndicator(value: o.percent / 100, minHeight: 4, backgroundColor: fg.withValues(alpha: 0.15), color: c.accent)),
                ),
            ]),
          ),
        ),
      Text(trPlural('chatc.poll.voters', poll.voters), style: TextStyle(fontSize: 12, color: fg.withValues(alpha: 0.7))),
      if (poll.canVote && !poll.closed && !poll.noRevote && mine.isNotEmpty)
        TextButton(key: const Key('poll-withdraw'), style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 28)), onPressed: () => onVote(message, const <String>[]), child: Text(tr('chatc.poll.withdraw'))),
    ]);
  }
}

/// «قائمة مهام» inside a bubble: the items with a tick each (when the site lets this person tick) and the progress «3 من 5».
class ChecklistCard extends ConsumerWidget {
  const ChecklistCard({super.key, required this.message, required this.fg, required this.onTick});
  final Message message;
  final Color fg;
  final void Function(Message m, String itemId, bool done) onTick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final list = message.checklist;
    if (list == null) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: <Widget>[
      for (final i in list.items)
        InkWell(
          key: Key('check-item-${i.id}'),
          onTap: list.canTick ? () => onTick(message, i.id, !i.done) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: <Widget>[
              Icon(i.done ? Icons.check_box : Icons.check_box_outline_blank, size: 20, color: i.done ? c.accent : fg.withValues(alpha: 0.6)),
              const SizedBox(width: 8),
              Expanded(child: Text(i.text, style: TextStyle(fontSize: 15, color: fg, decoration: i.done ? TextDecoration.lineThrough : null))),
            ]),
          ),
        ),
      Text(tr('chatcl.progress', <String, Object?>{'done': list.done, 'total': list.total}), style: TextStyle(fontSize: 12, color: fg.withValues(alpha: 0.7))),
    ]);
  }
}
