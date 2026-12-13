import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/zk_theme.dart';
import '../chat_models.dart';

/// The bar of pinned messages under the title (F1c): one message at a time, a tap shows it in the conversation and moves on to the next pinned one,
/// like Telegram. With more than one it says «i من n»; the menu at its end lets the person who may take every pin off.
class PinBar extends ConsumerWidget {
  const PinBar({super.key, required this.pins, required this.index, required this.onTap, required this.onUnpinAll});
  final List<PinnedRef> pins;

  /// Which pinned message the bar shows now (the newest first).
  final int index;
  final void Function(PinnedRef pin) onTap;
  final VoidCallback? onUnpinAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (pins.isEmpty) return const SizedBox.shrink();
    final c = ref.zk;
    final i = index % pins.length;
    final pin = pins[i];
    final preview = (pin.preview ?? '').trim().isEmpty ? tr('chatc.pinbar.empty_preview') : pin.preview!;
    final title = pins.length > 1 ? tr('chatc.pinbar.numbered', <String, Object?>{'n': pins.length - i}) : tr('chatc.pinbar.label');
    return Material(
      color: c.surface1,
      child: InkWell(
        key: const Key('pin-bar'),
        onTap: () => onTap(pin),
        child: Container(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
          padding: const EdgeInsetsDirectional.only(start: 12, end: 4, top: 6, bottom: 6),
          child: Row(children: <Widget>[
            Container(width: 3, height: 34, decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Text(title, style: TextStyle(fontSize: 13, color: c.accent, fontWeight: FontWeight.w700)),
                Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: c.fg)),
              ]),
            ),
            if (onUnpinAll != null)
              IconButton(key: const Key('pin-bar-menu'), tooltip: tr('chatc.pinbar.unpin_all'), icon: Icon(Icons.close, color: c.fgMuted), onPressed: onUnpinAll)
            else
              Icon(Icons.push_pin, size: 18, color: c.fgMuted),
          ]),
        ),
      ),
    );
  }
}
