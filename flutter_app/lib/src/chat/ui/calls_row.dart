import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../theme/glass.dart';
import '../../theme/zk_theme.dart';
import '../items.dart';
import '../../theme/sheets.dart';

/// A folded run of call lines (the site's `CallsChip`): one pill of glass with the phone and «5 مكالمات», so the conversation reads as a conversation.
/// A tap opens the list of the calls (the site's `CallsDialog`).
class CallsChip extends ConsumerWidget {
  const CallsChip({super.key, required this.item});

  final CallsItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final missed = item.lines.any((m) => m.systemKey == 'call_missed');
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Glass(
          radius: 16,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: const Key('calls-chip'),
              onTap: () => showCallsList(context, item),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                  Icon(missed ? Icons.phone_missed_rounded : Icons.call_rounded, size: 16, color: missed ? c.danger : c.accent),
                  const SizedBox(width: 6),
                  Text(trPlural('chatui.pane.calls', item.count), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fg)),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_left_rounded, size: 18, color: c.fgMuted),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The calls of a folded run, each with its sentence and its time.
Future<void> showCallsList(BuildContext context, CallsItem item) => showZkSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final c = ref.zk;
          return SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(tr('chatui.pane.calls_title'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.fg)),
              ),
              Flexible(
                child: ListView(shrinkWrap: true, key: const Key('calls-list'), children: <Widget>[
                  for (final m in item.lines)
                    ListTile(
                      dense: true,
                      leading: Icon(
                        switch (m.systemKey) {
                          'call_missed' => Icons.phone_missed_rounded,
                          'call_ended' => Icons.call_end_rounded,
                          _ => Icons.call_rounded,
                        },
                        color: m.systemKey == 'call_missed' ? c.danger : c.accent,
                      ),
                      title: Text(systemSentence(m), style: TextStyle(fontSize: 15, color: c.fg)),
                      trailing: Text(fmtTime12(m.createdAt), style: TextStyle(fontSize: 12, color: c.fgMuted)),
                    ),
                ]),
              ),
            ]),
          );
        },
      ),
    );
